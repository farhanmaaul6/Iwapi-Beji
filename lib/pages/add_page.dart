import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_form.dart';
import 'package:iwapi_beji/components/phone_utils.dart';

class AddPage extends StatelessWidget {
  const AddPage({super.key});

  Future<void> _createPengurus(
    Pengurus pengurus,
    Uint8List? imageBytes,
    bool removeExistingPhoto, {
    required bool createAccount,
    required String email,
    required String password,
  }) async {
    final rawPhone = (pengurus.noHp ?? '').trim();
    final normalizedPhone = normalizePhoneNumber(rawPhone);
    final cleanEmail = email.trim();
    final firestore = FirebaseFirestore.instance;

    await ensureUniqueAccountCredentials(
      rawPhone: rawPhone,
      enteredEmail: cleanEmail,
    );

    final uid = await createAuthUserByAdmin(
      rawPhone: rawPhone,
      enteredEmail: cleanEmail,
      password: password,
      displayName: pengurus.nama,
    );
    final effectiveAuthEmail = cleanEmail.isNotEmpty
        ? cleanEmail
        : buildSyntheticAuthEmail(normalizedPhone);

    String? fotoUrl;
    if (imageBytes != null) {
      fotoUrl = await uploadPengurusPhoto(uid, imageBytes);
    }

    final toSave = Pengurus(
      id: uid,
      nama: pengurus.nama,
      alamat: pengurus.alamat,
      noHp: rawPhone,
      jenisUsaha: pengurus.jenisUsaha,
      perizinan: pengurus.perizinan,
      fotoUrl: fotoUrl,
    );
    await firestore.collection('iwapi').doc(uid).set(toSave.toJson());
    await firestore.collection('user_profiles').doc(uid).set({
      'uid': uid,
      'nama': pengurus.nama.trim(),
      'ranting': 'Ranting Beji',
      'email': cleanEmail,
      'emailLower': cleanEmail.toLowerCase(),
      'authEmail': effectiveAuthEmail,
      'alamat': pengurus.alamat.trim(),
      'telepon': rawPhone,
      'teleponNormalized': normalizedPhone,
      'isManualMember': false,
      'hasAuthAccount': true,
      'createdByAdmin': true,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await syncLoginLookups(
      uid: uid,
      authEmail: effectiveAuthEmail,
      rawPhone: rawPhone,
      displayEmail: cleanEmail,
      syncEmailLookup: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      body: PengurusFormBody(
        title: 'Tambah Anggota & User',
        subtitle:
            'Tambahkan data anggota sekaligus akun login dan password yang dapat dikontrol Admin.',
        submitLabel: 'Simpan Data',
        successMessage: 'Data anggota & akun user baru berhasil ditambahkan.',
        enableAccountSection: true,
        onSubmitWithAccount: _createPengurus,
      ),
    );
  }
}
