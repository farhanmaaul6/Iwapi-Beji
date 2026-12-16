import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/pengurus_directory_view.dart';

class HomePageUser extends StatelessWidget {
  const HomePageUser({super.key});

  @override
  Widget build(BuildContext context) {
    return const PengurusDirectoryView(
      badgeIcon: Icons.groups_rounded,
      badgeLabel: 'Direktori Anggota',
      subtitle: 'Lihat daftar pengurus, jenis usaha, dan perizinan anggota',
      emptyMessage: 'Daftar anggota IWAPI akan tampil di sini.',
    );
  }
}
