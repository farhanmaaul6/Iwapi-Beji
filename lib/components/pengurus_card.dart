import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_photo.dart';
import 'package:iwapi_beji/components/phone_utils.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared member card used by both Admin and User home pages.
class PengurusCard extends StatelessWidget {
  const PengurusCard({
    super.key,
    required this.pengurus,
    this.trailingActions,
  });

  final Pengurus pengurus;
  final Widget? trailingActions;

  @override
  Widget build(BuildContext context) {
    final phone =
        (pengurus.noHp == null || pengurus.noHp!.trim().isEmpty)
            ? '-'
            : pengurus.noHp!.trim();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PengurusAvatar(
                nama: pengurus.nama,
                fotoUrl: pengurus.fotoUrl,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pengurus.nama.isEmpty ? 'Tanpa Nama' : pengurus.nama,
                      style: GoogleFonts.poppins(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (pengurus.jenisUsaha.trim().isNotEmpty)
                          _BadgeChip(
                            icon: Icons.storefront_rounded,
                            label: pengurus.jenisUsaha,
                            color: AppTheme.primaryBlue,
                          ),
                        if (pengurus.perizinan.trim().isNotEmpty)
                          _BadgeChip(
                            icon: Icons.verified_outlined,
                            label: pengurus.perizinan,
                            color: const Color(0xFF0F766E),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (trailingActions != null) ...[
                const SizedBox(width: 8),
                trailingActions!,
              ],
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: AppTheme.borderLight),
          ),
          _PhoneActionRow(rawPhone: phone),
          const SizedBox(height: 6),
          _InfoRow(
            icon: Icons.location_on_outlined,
            text: pengurus.alamat.trim().isEmpty ? '-' : pengurus.alamat,
          ),
        ],
      ),
    );
  }
}

class PengurusAvatar extends StatelessWidget {
  const PengurusAvatar({
    super.key,
    required this.nama,
    required this.fotoUrl,
  });

  final String nama;
  final String? fotoUrl;

  String get _initial {
    final trimmed = nama.trim();
    return trimmed.isEmpty ? '?' : trimmed[0].toUpperCase();
  }

  void _showPhotoPreview(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 40,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 310),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.photo_outlined,
                        size: 18,
                        color: AppTheme.primaryBlue,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nama.isEmpty ? 'Foto Anggota' : nama,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppTheme.textSecondary,
                        ),
                        tooltip: 'Tutup',
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(17),
                        child: PengurusPhotoImage(
                          fotoUrl: url,
                          fit: BoxFit.cover,
                          fallback: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                'Gagal memuat foto.',
                                style: GoogleFonts.lato(
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = fotoUrl != null && fotoUrl!.trim().isNotEmpty;
    final fallback = Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.primaryBlue.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        _initial,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppTheme.primaryBlue,
        ),
      ),
    );

    if (!hasPhoto) return fallback;

    return GestureDetector(
      onTap: () => _showPhotoPreview(context, fotoUrl!),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 48,
          height: 48,
          child: PengurusPhotoImage(
            fotoUrl: fotoUrl,
            fit: BoxFit.cover,
            fallback: fallback,
          ),
        ),
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  const _BadgeChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhoneActionRow extends StatelessWidget {
  const _PhoneActionRow({required this.rawPhone});

  final String rawPhone;

  Future<void> _openWhatsApp(BuildContext context) async {
    final webUri = buildWhatsAppUri(rawPhone);
    final schemeUri = buildWhatsAppSchemeUri(rawPhone);
    if (webUri == null || schemeUri == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nomor WhatsApp tidak valid.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    final candidates = kIsWeb
        ? <Uri>[webUri]
        : <Uri>[schemeUri, webUri];

    try {
      bool launched = false;
      for (final uri in candidates) {
        launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (launched) break;
      }
      if (!launched) {
        launched = await launchUrl(
          webUri,
          mode: LaunchMode.platformDefault,
        );
      }
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak dapat membuka WhatsApp. Pastikan WhatsApp terpasang di perangkat.',
            ),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      }
    } on PlatformException catch (e) {
      if (!context.mounted) return;
      final message = e.code == 'channel-error'
          ? 'Plugin WhatsApp belum terpasang di build ini. Stop lalu jalankan ulang aplikasi (flutter run).'
          : 'Gagal membuka WhatsApp: ${e.message ?? e.code}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka WhatsApp: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final waUri = buildWhatsAppUri(rawPhone);
    if (waUri == null) {
      return _InfoRow(icon: Icons.phone_outlined, text: rawPhone);
    }

    const waGreen = Color(0xFF16A34A);
    return InkWell(
      onTap: () => _openWhatsApp(context),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            const Icon(Icons.phone_outlined, size: 16, color: waGreen),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                rawPhone,
                style: GoogleFonts.lato(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: waGreen,
                  decoration: TextDecoration.underline,
                  decorationColor: waGreen,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: waGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.chat_outlined, size: 12.5, color: waGreen),
                  const SizedBox(width: 4),
                  Text(
                    'Chat WA',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: waGreen,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppTheme.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.lato(
              fontSize: 14,
              color: const Color(0xFF334155),
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
