import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/kas_model.dart';
import 'package:iwapi_beji/components/pengurus_pdf_saver_stub.dart'
    if (dart.library.html) 'package:iwapi_beji/components/pengurus_pdf_saver_web.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Generates a branded 1-page PDF reminder card featuring the IWAPI logo and
/// opens the native share sheet / download dialog so Admin can share it directly.
Future<void> exportKasReminderCardPdf({
  required AppUserAccount user,
  required KasPeriod activePeriode,
  required List<KasPeriod> unpaidPeriods,
  required KasSettings settings,
}) async {
  pw.MemoryImage? logoImage;
  try {
    final logoBytes = await rootBundle.load('assets/images/logo_iwapi.png');
    logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());
  } catch (_) {
    logoImage = null;
  }

  final targetPeriods =
      unpaidPeriods.isNotEmpty ? unpaidPeriods : <KasPeriod>[activePeriode];
  final sortedAsc = List<KasPeriod>.from(targetPeriods)
    ..sort((a, b) => a.compareTo(b));
  final totalNominal = sortedAsc.length * settings.nominalBulanan;

  final now = DateTime.now();
  final printedAt =
      '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

  final doc = pw.Document();
  const primaryBlue = PdfColor.fromInt(0xFF1E88E5);
  const deepBlue = PdfColor.fromInt(0xFF1565C0);
  const softBlue = PdfColor.fromInt(0xFFF0F6FF);
  const softAmber = PdfColor.fromInt(0xFFFFFBEB);
  const amberBorder = PdfColor.fromInt(0xFFFDE68A);
  const borderColor = PdfColor.fromInt(0xFFCBD5E1);
  const textDark = PdfColor.fromInt(0xFF0F172A);
  const textMuted = PdfColor.fromInt(0xFF475569);

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(22),
      build: (context) => pw.Container(
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          borderRadius: pw.BorderRadius.circular(14),
          border: pw.Border.all(color: borderColor, width: 1),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: const pw.BoxDecoration(
                color: primaryBlue,
                borderRadius: pw.BorderRadius.only(
                  topLeft: pw.Radius.circular(13),
                  topRight: pw.Radius.circular(13),
                ),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  if (logoImage != null) ...[
                    pw.Container(
                      width: 46,
                      height: 46,
                      padding: const pw.EdgeInsets.all(5),
                      decoration: const pw.BoxDecoration(
                        color: PdfColors.white,
                        shape: pw.BoxShape.circle,
                      ),
                      child: pw.Image(logoImage),
                    ),
                    pw.SizedBox(width: 12),
                  ],
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'PENGINGAT UANG KAS',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 13.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'IWAPI Ranting Beji • Kota Depok',
                          style: const pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 9.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(16),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Text(
                    'Yth. Ibu / Saudari,',
                    style: const pw.TextStyle(fontSize: 9.5, color: textMuted),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    user.nama,
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: textDark,
                    ),
                  ),
                  if (user.telepon.trim().isNotEmpty)
                    pw.Text(
                      'No. HP / WA: ${user.telepon}',
                      style:
                          const pw.TextStyle(fontSize: 9.5, color: textMuted),
                    ),
                  pw.SizedBox(height: 14),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: softAmber,
                      borderRadius: pw.BorderRadius.circular(10),
                      border: pw.Border.all(color: amberBorder),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'TOTAL TAGIHAN KAS (${sortedAsc.length} BULAN)',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: const PdfColor.fromInt(0xFFB45309),
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          formatRupiah(totalNominal),
                          style: pw.TextStyle(
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                        pw.SizedBox(height: 6),
                        pw.Text(
                          'Periode: ${sortedAsc.map((p) => p.label).join(', ')}',
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: textDark,
                          ),
                        ),
                        pw.Text(
                          'Iuran bulanan: ${formatRupiah(settings.nominalBulanan)} / bulan',
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 12),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(12),
                    decoration: pw.BoxDecoration(
                      color: softBlue,
                      borderRadius: pw.BorderRadius.circular(10),
                      border: pw.Border.all(
                        color: const PdfColor.fromInt(0xFFBFDBFE),
                      ),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'TUJUAN PEMBAYARAN',
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: deepBlue,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        pw.Text(
                          'Metode / Bank: ${settings.namaBank}',
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: textDark,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'No. Rekening: ${settings.nomorRekening}',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: textDark,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Atas Nama: ${settings.atasNama}',
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: textDark,
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 14),
                  pw.Text(
                    'Setelah melakukan pembayaran, mohon kirim foto bukti transfer melalui menu Dashboard pada aplikasi IWAPI Ranting Beji agar dapat diverifikasi Admin.',
                    style: const pw.TextStyle(fontSize: 9, color: textMuted),
                  ),
                  pw.SizedBox(height: 12),
                  pw.Divider(color: borderColor, thickness: 0.6),
                  pw.SizedBox(height: 6),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'IWAPI Ranting Beji',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: deepBlue,
                        ),
                      ),
                      pw.Text(
                        'Tanggal: $printedAt',
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  final safeName = user.nama
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
  final fileSlug = safeName.isEmpty ? 'anggota' : safeName;
  final bytes = await doc.save();
  await saveOrSharePdf(
    bytes,
    'pengingat_kas_${fileSlug}_${activePeriode.key}.pdf',
  );
}

/// Shows an attractive reminder preview sheet with the IWAPI logo, formatted
/// WhatsApp message preview, and quick send/share/copy actions.
Future<void> showKasReminderModal({
  required BuildContext context,
  required AppUserAccount user,
  required KasPeriod activePeriode,
  required List<KasPeriod> unpaidPeriods,
  required KasSettings settings,
  required Future<void> Function(String formattedMessage) onSendWhatsApp,
}) async {
  final targetPeriods =
      unpaidPeriods.isNotEmpty ? unpaidPeriods : <KasPeriod>[activePeriode];
  final sortedAsc = List<KasPeriod>.from(targetPeriods)
    ..sort((a, b) => a.compareTo(b));
  final totalNominal = sortedAsc.length * settings.nominalBulanan;
  final message = buildKasReminderMessage(
    user: user,
    activePeriode: activePeriode,
    unpaidPeriods: unpaidPeriods,
    settings: settings,
  );

  bool isSharingCard = false;
  bool isSendingWa = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (modalContext, setSheetState) {
          return SafeArea(
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(modalContext).size.height * 0.9,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFFF8FAFC),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFCBD5E1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Branded Reminder Poster Card with IWAPI Logo
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppTheme.borderLight),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 16,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: const BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        AppTheme.primaryBlue,
                                        AppTheme.deepBlue,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(19),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 48,
                                        height: 48,
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.12),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                        child: Image.asset(
                                          'assets/images/logo_iwapi.png',
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'PENGINGAT UANG KAS',
                                              style: GoogleFonts.poppins(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.white,
                                                letterSpacing: 0.3,
                                              ),
                                            ),
                                            Text(
                                              'IWAPI Ranting Beji',
                                              style: GoogleFonts.lato(
                                                fontSize: 12,
                                                color: Colors.white
                                                    .withValues(alpha: 0.9),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white
                                              .withValues(alpha: 0.2),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: Text(
                                          '${sortedAsc.length} Bulan',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  'Kepada Anggota',
                                                  style: GoogleFonts.lato(
                                                    fontSize: 11.5,
                                                    color:
                                                        AppTheme.textSecondary,
                                                  ),
                                                ),
                                                Text(
                                                  user.nama,
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.textPrimary,
                                                  ),
                                                ),
                                                if (user.telepon
                                                    .trim()
                                                    .isNotEmpty)
                                                  Text(
                                                    user.telepon,
                                                    style: GoogleFonts.lato(
                                                      fontSize: 12.5,
                                                      color: AppTheme
                                                          .textSecondary,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                color: const Color(0xFFFDE68A),
                                              ),
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.end,
                                              children: [
                                                Text(
                                                  'Total Tagihan',
                                                  style: GoogleFonts.lato(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        const Color(0xFFB45309),
                                                  ),
                                                ),
                                                Text(
                                                  formatRupiah(totalNominal),
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: sortedAsc
                                            .map(
                                              (p) => Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFFFEF2F2),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color:
                                                        const Color(0xFFFECACA),
                                                  ),
                                                ),
                                                child: Text(
                                                  p.label,
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFFB91C1C),
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                      const SizedBox(height: 12),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(11),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF0F6FF),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color(0xFFBFDBFE),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Info Transfer Kas',
                                              style: GoogleFonts.poppins(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.deepBlue,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              '${settings.namaBank} • ${settings.nomorRekening}\na.n. ${settings.atasNama}',
                                              style: GoogleFonts.lato(
                                                fontSize: 12.5,
                                                color: AppTheme.textPrimary,
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // WhatsApp Bubble Message Preview
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Pratinjau Pesan WhatsApp',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: message),
                                  );
                                  if (!modalContext.mounted) return;
                                  ScaffoldMessenger.of(modalContext)
                                      .showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Pesan pengingat berhasil disalin.',
                                      ),
                                      backgroundColor: Color(0xFF16A34A),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.copy_rounded, size: 15),
                                label: Text(
                                  'Salin Teks',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE7F8ED),
                              borderRadius: const BorderRadius.only(
                                topRight: Radius.circular(16),
                                bottomLeft: Radius.circular(16),
                                bottomRight: Radius.circular(16),
                              ),
                              border:
                                  Border.all(color: const Color(0xFFBBF7D0)),
                            ),
                            child: SelectableText(
                              message,
                              style: GoogleFonts.lato(
                                fontSize: 12.5,
                                height: 1.45,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Actions
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: (isSharingCard || isSendingWa)
                                      ? null
                                      : () async {
                                          setSheetState(
                                            () => isSharingCard = true,
                                          );
                                          try {
                                            await exportKasReminderCardPdf(
                                              user: user,
                                              activePeriode: activePeriode,
                                              unpaidPeriods: unpaidPeriods,
                                              settings: settings,
                                            );
                                          } catch (e) {
                                            if (modalContext.mounted) {
                                              ScaffoldMessenger.of(modalContext)
                                                  .showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Gagal membuat kartu: $e',
                                                  ),
                                                  backgroundColor:
                                                      const Color(0xFFDC2626),
                                                ),
                                              );
                                            }
                                          } finally {
                                            if (modalContext.mounted) {
                                              setSheetState(
                                                () => isSharingCard = false,
                                              );
                                            }
                                          }
                                        },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.primaryBlue,
                                    side: const BorderSide(
                                      color: AppTheme.primaryBlue,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: isSharingCard
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.share_outlined,
                                          size: 18,
                                        ),
                                  label: Text(
                                    'Kartu Berlogo',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  onPressed: (isSharingCard || isSendingWa)
                                      ? null
                                      : () async {
                                          setSheetState(
                                            () => isSendingWa = true,
                                          );
                                          try {
                                            await onSendWhatsApp(message);
                                            if (sheetContext.mounted) {
                                              Navigator.pop(sheetContext);
                                            }
                                          } finally {
                                            if (modalContext.mounted) {
                                              setSheetState(
                                                () => isSendingWa = false,
                                              );
                                            }
                                          }
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF16A34A),
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: isSendingWa
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.chat_rounded,
                                          size: 18,
                                        ),
                                  label: Text(
                                    'Kirim Chat WA',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
