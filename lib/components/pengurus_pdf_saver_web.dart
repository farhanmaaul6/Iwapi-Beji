import 'dart:typed_data';
import 'dart:ui';

import 'package:printing/printing_web.dart';

Future<void> saveOrSharePdf(Uint8List bytes, String filename) {
  return PrintingPlugin().sharePdf(
    bytes,
    filename,
    Rect.zero,
    null,
    null,
    null,
  );
}
