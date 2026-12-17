import 'package:flutter/services.dart';
import 'package:iwapi_beji/components/kas_model.dart';
import 'package:iwapi_beji/components/pengurus_pdf_saver_stub.dart'
    if (dart.library.html) 'package:iwapi_beji/components/pengurus_pdf_saver_web.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Row DTO passed to [exportKasMonitoringPdf] for monthly kas reporting.
class KasPdfRow {
  const KasPdfRow({
    required this.nama,
    required this.telepon,
    required this.statusLabel,
    required this.nominalLabel,
    required this.metodeTanggal,
    required this.tunggakanLabel,
  });

  final String nama;
  final String telepon;
  final String statusLabel;
  final String nominalLabel;
  final String metodeTanggal;
  final String tunggakanLabel;
}

/// Generates a formatted PDF monitoring report for kas IWAPI Beji and triggers download/share.
Future<void> exportKasMonitoringPdf({
  required KasPeriod periode,
  required KasSettings settings,
  required int totalUsers,
  required int paidCount,
  required int pendingCount,
  required int unpaidCount,
  required int collectedPeriod,
  required KasPeriodAdjustment adjustment,
  required List<KasPdfRow> rows,
}) async {
  pw.MemoryImage? logoImage;
  try {
    final logoBytes = await rootBundle.load('assets/images/logo_iwapi.png');
    logoImage = pw.MemoryImage(logoBytes.buffer.asUint8List());
  } catch (_) {
    logoImage = null;
  }

  final now = DateTime.now();
  final formattedDate =
      '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

  final doc = pw.Document();
  const primaryPdfColor = PdfColor.fromInt(0xFF1E88E5);
  const deepPdfColor = PdfColor.fromInt(0xFF1565C0);
  const lightBlueBg = PdfColor.fromInt(0xFFF0F6FF);
  const borderColor = PdfColor.fromInt(0xFFCBD5E1);

  final tableData = List<List<String>>.generate(rows.length, (i) {
    final r = rows[i];
    return [
      '${i + 1}',
      r.nama,
      r.telepon.isEmpty ? '-' : r.telepon,
      r.statusLabel,
      r.nominalLabel,
      r.metodeTanggal,
      r.tunggakanLabel,
    ];
  });

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(26),
      header: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 12),
        padding: const pw.EdgeInsets.all(14),
        decoration: pw.BoxDecoration(
          color: primaryPdfColor,
          borderRadius: pw.BorderRadius.circular(10),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (logoImage != null) ...[
              pw.Container(
                width: 38,
                height: 38,
                padding: const pw.EdgeInsets.all(4),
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
                    'LAPORAN MONITORING UANG KAS IWAPI RANTING BEJI',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Periode: ${periode.label} • Iuran Bulanan: ${formatRupiah(settings.nominalBulanan)}',
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'Kas Masuk: ${formatRupiah(collectedPeriod)}',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Dicetak: $formattedDate',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 8.5,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Rekening: ${settings.namaBank} • ${settings.nomorRekening} (a.n. ${settings.atasNama})',
              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
            ),
            pw.Text(
              'Halaman ${context.pageNumber} dari ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 12),
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: pw.BoxDecoration(
            color: lightBlueBg,
            borderRadius: pw.BorderRadius.circular(8),
            border: pw.Border.all(color: borderColor, width: 0.6),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _summaryChip('Total User', '$totalUsers User'),
              _summaryChip('Sudah Bayar (ACC)', '$paidCount User'),
              _summaryChip('Menunggu Verifikasi', '$pendingCount User'),
              _summaryChip('Belum Bayar', '$unpaidCount User'),
              _summaryChip(
                'Total Kas Masuk',
                adjustment.nominalKoreksi == 0
                    ? formatRupiah(collectedPeriod)
                    : '${formatRupiah(collectedPeriod)} (Koreksi ${adjustment.nominalKoreksi > 0 ? '+' : ''}${formatRupiah(adjustment.nominalKoreksi)})',
              ),
            ],
          ),
        ),
        if (rows.isEmpty)
          pw.Container(
            padding: const pw.EdgeInsets.all(20),
            alignment: pw.Alignment.center,
            child: pw.Text(
              'Belum ada data user kas pada periode ${periode.label}.',
              style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
            ),
          )
        else
          pw.TableHelper.fromTextArray(
            headers: const [
              'No',
              'Nama User',
              'No. HP',
              'Status',
              'Nominal',
              'Metode & Tgl Bayar',
              'Tunggakan Multi-Bulan',
            ],
            data: tableData,
            headerDecoration: const pw.BoxDecoration(color: deepPdfColor),
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            headerAlignment: pw.Alignment.centerLeft,
            cellStyle: const pw.TextStyle(
              fontSize: 8.5,
              color: PdfColor.fromInt(0xFF0F172A),
            ),
            oddRowDecoration: const pw.BoxDecoration(color: lightBlueBg),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 6,
            ),
            border: pw.TableBorder.all(color: borderColor, width: 0.6),
            columnWidths: {
              0: const pw.FixedColumnWidth(26),
              1: const pw.FlexColumnWidth(1.8),
              2: const pw.FlexColumnWidth(1.3),
              3: const pw.FlexColumnWidth(1.3),
              4: const pw.FlexColumnWidth(1.1),
              5: const pw.FlexColumnWidth(1.8),
              6: const pw.FlexColumnWidth(1.8),
            },
            cellAlignments: {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.centerLeft,
              3: pw.Alignment.centerLeft,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerLeft,
              6: pw.Alignment.centerLeft,
            },
          ),
      ],
    ),
  );

  final bytes = await doc.save();
  await saveOrSharePdf(bytes, 'laporan_kas_iwapi_${periode.key}.pdf');
}

pw.Widget _summaryChip(String label, String value) {
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(
        label,
        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
      ),
      pw.SizedBox(height: 2),
      pw.Text(
        value,
        style: pw.TextStyle(
          fontSize: 9.5,
          fontWeight: pw.FontWeight.bold,
          color: const PdfColor.fromInt(0xFF0F172A),
        ),
      ),
    ],
  );
}
