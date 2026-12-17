import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_form.dart';
import 'package:iwapi_beji/components/phone_utils.dart';

class UpdatePage extends StatelessWidget {
  const UpdatePage({super.key, required this.pengurus});

  final Pengurus pengurus;

  Future<void> _updatePengurus(
    Pengurus updated,
    Uint8List? imageBytes,
    bool removeExistingPhoto,
  ) async {
    final reclaimableDuplicates = await findReclaimableDuplicateMembers(
      uid: updated.id,
      newPhone: updated.noHp ?? '',
      previousPhone: pengurus.noHp ?? '',
    );
    final firestore = FirebaseFirestore.instance;
    final docPengurus = firestore.collection('iwapi').doc(updated.id);

    String? fotoUrl = removeExistingPhoto ? '' : updated.fotoUrl;
    if (imageBytes != null) {
      fotoUrl = await uploadPengurusPhoto(updated.id, imageBytes);
    } else if (removeExistingPhoto &&
        updated.fotoUrl != null &&
        updated.fotoUrl!.isNotEmpty) {
      try {
        await FirebaseStorage.instance.refFromURL(updated.fotoUrl!).delete();
      } catch (_) {}
    }

    await docPengurus.update({
      'nama': updated.nama,
      'alamat': updated.alamat,
      'noHp': updated.noHp,
      'jenisUsaha': updated.jenisUsaha,
      'perizinan': updated.perizinan,
      'fotoUrl': fotoUrl ?? '',
    });

    for (final duplicateDoc in reclaimableDuplicates) {
      if (duplicateDoc.id != updated.id) {
        await duplicateDoc.reference.delete();
      }
    }

    // Keep linked user_profiles & phone_lookup in sync if this member has an account.
    final profileRef = firestore.collection('user_profiles').doc(updated.id);
    final profileSnap = await profileRef.get();
    if (profileSnap.exists) {
      final pData = profileSnap.data() ?? <String, dynamic>{};
      final rawPhone = (updated.noHp ?? '').trim();
      final authEmail = (pData['authEmail'] ?? pData['email'] ?? '')
          .toString()
          .trim();
      await profileRef.set({
        'nama': updated.nama,
        'alamat': updated.alamat,
        'telepon': rawPhone,
        'teleponNormalized': normalizePhoneNumber(rawPhone),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (authEmail.isNotEmpty) {
        await syncLoginLookups(
          uid: updated.id,
          authEmail: authEmail,
          rawPhone: rawPhone,
          previousPhone: (pData['telepon'] ?? '').toString(),
          syncEmailLookup: false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      body: PengurusFormBody(
        title: 'Ubah Data Anggota',
        subtitle: 'Perbarui foto, informasi pengurus, atau legalitas usaha.',
        submitLabel: 'Simpan Perubahan',
        successMessage: 'Data pengurus berhasil diperbarui.',
        initialPengurus: pengurus,
        showBackButton: true,
        onSubmit: _updatePengurus,
      ),
    );
  }
}
