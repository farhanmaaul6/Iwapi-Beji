import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/edit_profile_form.dart';
import 'package:iwapi_beji/components/model.dart';

class EditProfileAdminPage extends StatelessWidget {
  const EditProfileAdminPage({super.key, required this.profile});

  final AdminProfile profile;

  Future<void> _saveProfile(AdminProfile updated) async {
    await FirebaseFirestore.instance
        .collection('admin_profile')
        .doc('iwapi_beji')
        .set({
      ...updated.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    try {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(updated.nama);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return EditProfileFormPage(
      pageTitle: 'Edit Profil Admin',
      namaLabel: 'Nama Organisasi / Admin',
      namaHint: 'Contoh: IWAPI',
      rantingLabel: 'Ranting / Jabatan',
      emailLabel: 'Email Kontak Sekretariat',
      alamatLabel: 'Alamat Sekretariat',
      successMessage: 'Data profil admin berhasil diperbarui.',
      profile: profile,
      onSave: _saveProfile,
    );
  }
}
