import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/edit_profile_form.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_form.dart';
import 'package:iwapi_beji/components/phone_utils.dart';

class EditProfileUserPage extends StatelessWidget {
  const EditProfileUserPage({
    super.key,
    required this.profile,
    this.initialFotoUrl,
  });

  final AdminProfile profile;
  final String? initialFotoUrl;

  Future<void> _saveProfile(
    AdminProfile updated,
    Uint8List? newPhotoBytes,
    bool removeExistingPhoto,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sesi login tidak ditemukan.');
    }

    final normalizedPhone = normalizePhoneNumber(updated.telepon);
    final rawEmail = updated.email.trim();
    final cleanEmail = rawEmail == '-' ? '' : rawEmail;
    final cleanEmailLower = cleanEmail.toLowerCase();
    final firestore = FirebaseFirestore.instance;
    final authEmail = user.email?.trim() ?? '';
    final effectiveAuthEmail =
        authEmail.isNotEmpty ? authEmail : cleanEmail;

    // Enforce 1 user = 1 anggota phone uniqueness while allowing the user's own
    // unchanged phone and consolidating any stale/unlinked duplicate member doc.
    final reclaimableMembers = await findReclaimableDuplicateMembers(
      uid: user.uid,
      newPhone: updated.telepon,
      previousPhone: profile.telepon,
    );

    // Validate & replace phone/email lookup indices before updating profile.
    await syncLoginLookups(
      uid: user.uid,
      authEmail: effectiveAuthEmail,
      rawPhone: updated.telepon,
      displayEmail: cleanEmail,
      previousPhone: profile.telepon,
      previousEmail: profile.email,
      syncEmailLookup: true,
      reclaimFromUid:
          reclaimableMembers.isNotEmpty ? reclaimableMembers.first.id : null,
      allowUnchangedOwnPhone: true,
    );

    String? resolvedFotoUrl = removeExistingPhoto ? '' : initialFotoUrl;
    if (newPhotoBytes != null) {
      resolvedFotoUrl = await uploadPengurusPhoto(user.uid, newPhotoBytes);
    } else if (removeExistingPhoto &&
        initialFotoUrl != null &&
        initialFotoUrl!.trim().isNotEmpty) {
      try {
        await FirebaseStorage.instance.refFromURL(initialFotoUrl!).delete();
      } catch (_) {}
    }

    await firestore.collection('user_profiles').doc(user.uid).set({
      ...updated.toJson(),
      'email': cleanEmail,
      'emailLower': cleanEmailLower,
      'authEmail': effectiveAuthEmail,
      'uid': user.uid,
      'teleponNormalized': normalizedPhone,
      if (resolvedFotoUrl != null) 'fotoUrl': resolvedFotoUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    final memberRef = firestore.collection('iwapi').doc(user.uid);
    final memberDoc = await memberRef.get();
    if (memberDoc.exists) {
      await memberRef.update({
        'nama': updated.nama,
        'alamat': updated.alamat,
        'noHp': updated.telepon,
        if (resolvedFotoUrl != null) 'fotoUrl': resolvedFotoUrl,
      });
    } else if (reclaimableMembers.isNotEmpty) {
      final legacyData =
          Map<String, dynamic>.from(reclaimableMembers.first.data());
      legacyData['id'] = user.uid;
      legacyData['nama'] = updated.nama;
      legacyData['alamat'] = updated.alamat;
      legacyData['noHp'] = updated.telepon;
      if (resolvedFotoUrl != null) {
        legacyData['fotoUrl'] = resolvedFotoUrl;
      }
      await memberRef.set(legacyData, SetOptions(merge: true));
    }

    for (final duplicateDoc in reclaimableMembers) {
      if (duplicateDoc.id != user.uid) {
        await duplicateDoc.reference.delete();
      }
    }

    // Trigger Firebase Auth email verification update when user enters a different email.
    if (cleanEmail.isNotEmpty &&
        !isSyntheticAuthEmail(cleanEmail) &&
        cleanEmailLower != authEmail.toLowerCase()) {
      try {
        await user.verifyBeforeUpdateEmail(cleanEmail);
      } catch (_) {}
    }

    try {
      await user.updateDisplayName(updated.nama);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return EditProfileFormPage(
      pageTitle: 'Edit Profil',
      namaLabel: 'Nama Lengkap',
      namaHint: 'Contoh: Siti Rahmawati',
      rantingLabel: 'Ranting / Keterangan',
      emailLabel: 'Email Kontak',
      alamatLabel: 'Alamat',
      successMessage: 'Data profil Anda berhasil diperbarui.',
      profile: profile,
      initialFotoUrl: initialFotoUrl,
      enablePhotoEdit: true,
      onSaveWithPhoto: _saveProfile,
    );
  }
}
