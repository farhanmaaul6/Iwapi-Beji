import 'package:flutter/services.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_pdf_saver_stub.dart'
    if (dart.library.html) 'package:iwapi_beji/components/pengurus_pdf_saver_web.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Generates a formatted PDF report of [pengurusList] and triggers download/share.
Future<void> exportPengurusPdf(
  List<Pengurus> pengurusList, {
  String? filterQuery,
  bool sortAscending = true,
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

  final tableData = List<List<String>>.generate(pengurusList.length, (i) {
    final item = pengurusList[i];
    final phone =
        (item.noHp == null || item.noHp!.trim().isEmpty) ? '-' : item.noHp!.trim();
    return [
      '${i + 1}',
      item.nama.trim().isEmpty ? '-' : item.nama.trim(),
      phone,
      item.alamat.trim().isEmpty ? '-' : item.alamat.trim(),
      item.jenisUsaha.trim().isEmpty ? '-' : item.jenisUsaha.trim(),
      item.perizinan.trim().isEmpty ? '-' : item.perizinan.trim(),
    ];
  });

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      header: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 14),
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
                width: 40,
                height: 40,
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
                    'DATA ANGGOTA IWAPI RANTING BEJI',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Ikatan Wanita Pengusaha Indonesia • Diurutkan ${sortAscending ? "A-Z" : "Z-A"}'
                    '${(filterQuery != null && filterQuery.trim().isNotEmpty) ? " • Filter: \"${filterQuery.trim()}\"" : ""}',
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
                  'Total: ${pengurusList.length} Anggota',
                  style: pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 10.5,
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
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 10),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'IWAPI Ranting Beji',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey600,
              ),
            ),
            pw.Text(
              'Halaman ${context.pageNumber} dari ${context.pagesCount}',
              style: const pw.TextStyle(
                fontSize: 8.5,
                color: PdfColors.grey600,
              ),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.TableHelper.fromTextArray(
          headers: const [
            'No',
            'Nama Lengkap',
            'No. HP',
            'Alamat',
            'Jenis Usaha',
            'Perizinan',
          ],
          data: tableData,
          headerDecoration: const pw.BoxDecoration(color: deepPdfColor),
          headerStyle: pw.TextStyle(
            color: PdfColors.white,
            fontWeight: pw.FontWeight.bold,
            fontSize: 9.5,
          ),
          headerAlignment: pw.Alignment.centerLeft,
          cellStyle: const pw.TextStyle(
            fontSize: 9,
            color: PdfColor.fromInt(0xFF0F172A),
          ),
          oddRowDecoration: const pw.BoxDecoration(color: lightBlueBg),
          cellPadding: const pw.EdgeInsets.symmetric(
            horizontal: 7,
            vertical: 6,
          ),
          border: pw.TableBorder.all(color: borderColor, width: 0.6),
          columnWidths: {
            0: const pw.FixedColumnWidth(28),
            1: const pw.FlexColumnWidth(2.1),
            2: const pw.FlexColumnWidth(1.4),
            3: const pw.FlexColumnWidth(2.6),
            4: const pw.FlexColumnWidth(1.7),
            5: const pw.FlexColumnWidth(1.5),
          },
          cellAlignments: {
            0: pw.Alignment.center,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.centerLeft,
            3: pw.Alignment.centerLeft,
            4: pw.Alignment.centerLeft,
            5: pw.Alignment.centerLeft,
          },
        ),
      ],
    ),
  );

  final bytes = await doc.save();
  await saveOrSharePdf(bytes, 'data_anggota_iwapi_beji.pdf');
}
