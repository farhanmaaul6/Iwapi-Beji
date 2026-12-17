import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';

/// Opens a 1:1 square interactive crop/zoom adjuster for picked profile photos
/// and returns cropped PNG bytes sized to match 1:1 avatar & preview displays.
Future<Uint8List?> showPhotoAdjustDialog(
  BuildContext context,
  Uint8List sourceBytes,
) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _PhotoAdjustDialog(sourceBytes: sourceBytes),
  );
}

class _PhotoAdjustDialog extends StatefulWidget {
  const _PhotoAdjustDialog({required this.sourceBytes});

  final Uint8List sourceBytes;

  @override
  State<_PhotoAdjustDialog> createState() => _PhotoAdjustDialogState();
}

class _PhotoAdjustDialogState extends State<_PhotoAdjustDialog> {
  static const double _viewportSize = 240;
  static const int _maxInlineBytes = 420 * 1024;

  ui.Image? _decodedImage;
  String? _loadError;
  double _zoom = 1.0;
  Offset _panOffset = Offset.zero;
  double _gestureStartZoom = 1.0;
  Offset _gestureStartOffset = Offset.zero;
  Offset _gestureFocalStart = Offset.zero;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _decodeSource();
  }

  @override
  void dispose() {
    _decodedImage?.dispose();
    super.dispose();
  }

  Future<void> _decodeSource() async {
    try {
      final completer = Completer<ui.Image>();
      ui.decodeImageFromList(widget.sourceBytes, completer.complete);
      final image = await completer.future;
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() => _decodedImage = image);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = 'Gagal membaca gambar: $e');
    }
  }

  double _baseScaleFor(ui.Image img) {
    final w = img.width.toDouble();
    final h = img.height.toDouble();
    if (w <= 0 || h <= 0) return 1.0;
    return math.max(_viewportSize / w, _viewportSize / h);
  }

  Offset _clampOffset(Offset raw, ui.Image img, double zoom) {
    final scale = _baseScaleFor(img) * zoom;
    final drawnW = img.width * scale;
    final drawnH = img.height * scale;
    final maxDx = math.max(0.0, (drawnW - _viewportSize) / 2);
    final maxDy = math.max(0.0, (drawnH - _viewportSize) / 2);
    return Offset(
      raw.dx.clamp(-maxDx, maxDx),
      raw.dy.clamp(-maxDy, maxDy),
    );
  }

  Future<Uint8List> _renderSquarePng(ui.Image img, int outputPx) async {
    final scale = _baseScaleFor(img) * _zoom;
    final drawnW = img.width * scale;
    final drawnH = img.height * scale;

    final leftInViewport = (_viewportSize - drawnW) / 2 + _panOffset.dx;
    final topInViewport = (_viewportSize - drawnH) / 2 + _panOffset.dy;

    final ratio = outputPx / _viewportSize;
    final destRect = Rect.fromLTWH(
      leftInViewport * ratio,
      topInViewport * ratio,
      drawnW * ratio,
      drawnH * ratio,
    );
    final srcRect = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawImageRect(
      img,
      srcRect,
      destRect,
      Paint()..filterQuality = FilterQuality.high,
    );
    final picture = recorder.endRecording();
    final rendered = await picture.toImage(outputPx, outputPx);
    try {
      final byteData =
          await rendered.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('Gagal mengonversi gambar hasil penyesuaian.');
      }
      return byteData.buffer.asUint8List();
    } finally {
      rendered.dispose();
      picture.dispose();
    }
  }

  Future<void> _confirmCrop() async {
    final img = _decodedImage;
    if (img == null || _isExporting) return;

    setState(() => _isExporting = true);
    try {
      Uint8List bytes = await _renderSquarePng(img, 360);
      if (bytes.lengthInBytes > _maxInlineBytes) {
        bytes = await _renderSquarePng(img, 260);
      }
      if (bytes.lengthInBytes > _maxInlineBytes) {
        bytes = await _renderSquarePng(img, 200);
      }
      if (!mounted) return;
      Navigator.of(context).pop(bytes);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isExporting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyesuaikan ukuran foto: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = _decodedImage;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryBlue.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.crop_rounded,
                      size: 18,
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sesuaikan Foto (1:1)',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Geser & perbesar foto agar pas di tampilan',
                          style: GoogleFonts.lato(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: _viewportSize,
                  height: _viewportSize,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.primaryBlue.withValues(alpha: 0.4),
                      width: 1.5,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18.5),
                    child: _loadError != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                _loadError!,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.lato(
                                  color: const Color(0xFFDC2626),
                                ),
                              ),
                            ),
                          )
                        : img == null
                            ? const Center(child: CircularProgressIndicator())
                            : GestureDetector(
                                onScaleStart: (details) {
                                  _gestureStartZoom = _zoom;
                                  _gestureStartOffset = _panOffset;
                                  _gestureFocalStart = details.focalPoint;
                                },
                                onScaleUpdate: (details) {
                                  final nextZoom = (_gestureStartZoom *
                                          details.scale)
                                      .clamp(1.0, 3.0);
                                  final delta =
                                      details.focalPoint - _gestureFocalStart;
                                  setState(() {
                                    _zoom = nextZoom;
                                    _panOffset = _clampOffset(
                                      _gestureStartOffset + delta,
                                      img,
                                      nextZoom,
                                    );
                                  });
                                },
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    CustomPaint(
                                      painter: _CropPreviewPainter(
                                        image: img,
                                        scale: _baseScaleFor(img) * _zoom,
                                        panOffset: _panOffset,
                                      ),
                                    ),
                                    IgnorePointer(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          border: Border.all(
                                            color: Colors.white
                                                .withValues(alpha: 0.45),
                                            width: 1,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (img != null) ...[
                Row(
                  children: [
                    IconButton(
                      onPressed: _isExporting
                          ? null
                          : () {
                              final nextZoom = (_zoom - 0.15).clamp(1.0, 3.0);
                              setState(() {
                                _zoom = nextZoom;
                                _panOffset =
                                    _clampOffset(_panOffset, img, nextZoom);
                              });
                            },
                      icon: const Icon(Icons.zoom_out_rounded, size: 20),
                      visualDensity: VisualDensity.compact,
                    ),
                    Expanded(
                      child: Slider(
                        value: _zoom,
                        min: 1.0,
                        max: 3.0,
                        activeColor: AppTheme.primaryBlue,
                        onChanged: _isExporting
                            ? null
                            : (value) {
                                setState(() {
                                  _zoom = value;
                                  _panOffset =
                                      _clampOffset(_panOffset, img, value);
                                });
                              },
                      ),
                    ),
                    IconButton(
                      onPressed: _isExporting
                          ? null
                          : () {
                              final nextZoom = (_zoom + 0.15).clamp(1.0, 3.0);
                              setState(() {
                                _zoom = nextZoom;
                                _panOffset =
                                    _clampOffset(_panOffset, img, nextZoom);
                              });
                            },
                      icon: const Icon(Icons.zoom_in_rounded, size: 20),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.center,
                  child: TextButton.icon(
                    onPressed: _isExporting
                        ? null
                        : () => setState(() {
                              _zoom = 1.0;
                              _panOffset = Offset.zero;
                            }),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(
                      'Reset Ukuran (${_zoom.toStringAsFixed(1)}x)',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isExporting
                          ? null
                          : () => Navigator.of(context).pop(null),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.textSecondary,
                        side: const BorderSide(color: AppTheme.borderLight),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Batal',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed:
                          (img == null || _isExporting) ? null : _confirmCrop,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _isExporting ? 'Memproses...' : 'Gunakan Foto',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropPreviewPainter extends CustomPainter {
  const _CropPreviewPainter({
    required this.image,
    required this.scale,
    required this.panOffset,
  });

  final ui.Image image;
  final double scale;
  final Offset panOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final drawnW = image.width * scale;
    final drawnH = image.height * scale;
    final left = (size.width - drawnW) / 2 + panOffset.dx;
    final top = (size.height - drawnH) / 2 + panOffset.dy;

    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dst = Rect.fromLTWH(left, top, drawnW, drawnH);
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _CropPreviewPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.scale != scale ||
        oldDelegate.panOffset != panOffset;
  }
}
