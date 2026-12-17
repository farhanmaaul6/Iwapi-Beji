import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/kas_model.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_directory_view.dart';
import 'package:iwapi_beji/pages/update_page.dart';

class HomePageAdmin extends StatefulWidget {
  const HomePageAdmin({super.key});

  @override
  State<HomePageAdmin> createState() => _HomePageAdminState();
}

class _HomePageAdminState extends State<HomePageAdmin> {
  Future<void> _deletePengurus(Pengurus pengurus) async {
    try {
      await FirebaseFirestore.instance
          .collection('iwapi')
          .doc(pengurus.id)
          .delete();
      await KasRepository.deleteMemberLinkedUserData(pengurus.id);
      if (pengurus.fotoUrl != null && pengurus.fotoUrl!.isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(pengurus.fotoUrl!).delete();
        } catch (_) {}
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${pengurus.nama} berhasil dihapus.'),
          backgroundColor: const Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menghapus data: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _showDeleteConfirmationDialog(Pengurus pengurus) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFFEE2E2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.delete_outline_rounded,
              color: Color(0xFFDC2626),
              size: 26,
            ),
          ),
          title: Text(
            'Hapus Anggota?',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Data "${pengurus.nama}" akan dihapus permanen dari daftar anggota.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              fontSize: 15,
              color: AppTheme.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _deletePengurus(pengurus);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Hapus',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showUpdateConfirmationDialog(Pengurus pengurus) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.edit_outlined,
              color: AppTheme.primaryBlue,
              size: 26,
            ),
          ),
          title: Text(
            'Perbarui Anggota?',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Lanjut mengubah data "${pengurus.nama}"?',
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              fontSize: 15,
              color: AppTheme.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => UpdatePage(pengurus: pengurus),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Perbarui',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PengurusDirectoryView(
      badgeIcon: Icons.admin_panel_settings_rounded,
      badgeLabel: 'Admin Panel',
      subtitle: 'Kelola data pengurus, jenis usaha, dan perizinan anggota',
      emptyMessage: 'Tambahkan anggota baru melalui menu Tambah di bawah.',
      trailingActionsBuilder: (pengurus) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ActionIconButton(
              icon: Icons.edit_outlined,
              color: AppTheme.primaryBlue,
              tooltip: 'Edit',
              onTap: () => _showUpdateConfirmationDialog(pengurus),
            ),
            const SizedBox(width: 6),
            _ActionIconButton(
              icon: Icons.delete_outline_rounded,
              color: const Color(0xFFDC2626),
              tooltip: 'Hapus',
              onTap: () => _showDeleteConfirmationDialog(pengurus),
            ),
          ],
        );
      },
    );
  }
}

class _ActionIconButton extends StatelessWidget {
  const _ActionIconButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 19, color: color),
        ),
      ),
    );
  }
}
