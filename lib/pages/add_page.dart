import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_form.dart';

class AddPage extends StatelessWidget {
  const AddPage({super.key});

  Future<void> _createPengurus(
    Pengurus pengurus,
    Uint8List? imageBytes,
    bool removeExistingPhoto,
  ) async {
    final docPengurus = FirebaseFirestore.instance.collection('iwapi').doc();
    String? fotoUrl;
    if (imageBytes != null) {
      fotoUrl = await uploadPengurusPhoto(docPengurus.id, imageBytes);
    }

    final toSave = Pengurus(
      id: docPengurus.id,
      nama: pengurus.nama,
      alamat: pengurus.alamat,
      noHp: pengurus.noHp,
      jenisUsaha: pengurus.jenisUsaha,
      perizinan: pengurus.perizinan,
      fotoUrl: fotoUrl,
    );
    await docPengurus.set(toSave.toJson());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      body: PengurusFormBody(
        title: 'Tambah Anggota',
        subtitle: 'Lengkapi data pengurus, foto, dan usaha anggota IWAPI Beji.',
        submitLabel: 'Simpan Data',
        successMessage: 'Data pengurus baru berhasil ditambahkan.',
        onSubmit: _createPengurus,
      ),
    );
  }
}
