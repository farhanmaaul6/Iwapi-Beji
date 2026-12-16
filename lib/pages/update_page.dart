import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_form.dart';

class UpdatePage extends StatelessWidget {
  const UpdatePage({super.key, required this.pengurus});

  final Pengurus pengurus;

  Future<void> _updatePengurus(
    Pengurus updated,
    Uint8List? imageBytes,
    bool removeExistingPhoto,
  ) async {
    final docPengurus =
        FirebaseFirestore.instance.collection('iwapi').doc(updated.id);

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
