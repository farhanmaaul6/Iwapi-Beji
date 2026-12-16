import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/edit_profile_form.dart';
import 'package:iwapi_beji/components/model.dart';

class EditProfileUserPage extends StatelessWidget {
  const EditProfileUserPage({super.key, required this.profile});

  final AdminProfile profile;

  Future<void> _saveProfile(AdminProfile updated) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Sesi login tidak ditemukan.');
    }

    await FirebaseFirestore.instance
        .collection('user_profiles')
        .doc(user.uid)
        .set({
      ...updated.toJson(),
      'uid': user.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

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
      onSave: _saveProfile,
    );
  }
}
