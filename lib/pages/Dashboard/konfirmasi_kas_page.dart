import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/kas_model.dart';

/// Form page where a member submits kas payment details and proof image to Admin.
class KonfirmasiKasPage extends StatefulWidget {
  const KonfirmasiKasPage({
    super.key,
    required this.uid,
    required this.userNama,
    required this.userTelepon,
    required this.userEmail,
    required this.periode,
    required this.defaultNominal,
    this.previousPayment,
  });

  final String uid;
  final String userNama;
  final String userTelepon;
  final String userEmail;
  final KasPeriod periode;
  final int defaultNominal;
  final KasPayment? previousPayment;

  @override
  State<KonfirmasiKasPage> createState() => _KonfirmasiKasPageState();
}

class _KonfirmasiKasPageState extends State<KonfirmasiKasPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _nominalController;
  late final TextEditingController _tanggalController;
  late final TextEditingController _catatanController;

  late KasPeriod _selectedPeriode;
  late String _metodePembayaran;
  Uint8List? _proofBytes;
  bool _isSubmitting = false;

  static const List<String> _metodeOptions = <String>[
    'Transfer Bank',
    'QRIS / E-Wallet',
    'Tunai ke Pengurus',
  ];

  @override
  void initState() {
    super.initState();
    _selectedPeriode = widget.periode;
    final prev = widget.previousPayment;
    _namaController = TextEditingController(
      text: (prev?.userNama.isNotEmpty ?? false)
          ? prev!.userNama
          : widget.userNama,
    );
    _nominalController = TextEditingController(
      text: (prev != null && prev.nominal > 0)
          ? prev.nominal.toString()
          : widget.defaultNominal.toString(),
    );
    final now = DateTime.now();
    final todayText =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    _tanggalController = TextEditingController(text: todayText);
    _catatanController = TextEditingController(text: prev?.catatanUser ?? '');
    _metodePembayaran =
        (prev != null && _metodeOptions.contains(prev.metodePembayaran))
            ? prev.metodePembayaran
            : _metodeOptions.first;
  }

  @override
  void dispose() {
    _namaController.dispose();
    _nominalController.dispose();
    _tanggalController.dispose();
    _catatanController.dispose();
    super.dispose();
  }

  Future<void> _pickTanggalBayar() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year - 1, 1, 1),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _tanggalController.text =
          '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
    });
  }

  Future<void> _pickProofImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 72,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _proofBytes = bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih bukti pembayaran: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  void _showProofPickerSheet() {
    if (kIsWeb) {
      _pickProofImage(ImageSource.gallery);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: AppTheme.primaryBlue,
                  ),
                  title: Text(
                    'Pilih dari Galeri',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickProofImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.photo_camera_outlined,
                    color: AppTheme.primaryBlue,
                  ),
                  title: Text(
                    'Ambil Foto Bukti',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
                  ),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _pickProofImage(ImageSource.camera);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleSubmit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_proofBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harap unggah foto bukti pembayaran terlebih dahulu.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    final nominal = int.tryParse(
          _nominalController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    if (nominal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nominal pembayaran harus lebih dari 0.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await KasRepository.submitPaymentProof(
        uid: widget.uid,
        userNama: _namaController.text.trim(),
        userTelepon: widget.userTelepon,
        userEmail: widget.userEmail,
        periode: _selectedPeriode,
        nominal: nominal,
        metodePembayaran: _metodePembayaran,
        tanggalBayar: _tanggalController.text.trim(),
        catatanUser: _catatanController.text.trim(),
        proofBytes: _proofBytes!,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bukti pembayaran kas berhasil dikirim. Menunggu verifikasi Admin.',
          ),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim konfirmasi: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceBg,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: AppTheme.surfaceBg,
        foregroundColor: AppTheme.textPrimary,
        centerTitle: true,
        title: Text(
          'Konfirmasi Pembayaran Kas',
          style: GoogleFonts.poppins(
            fontSize: 17.5,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        leading: IconButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: AppTheme.cardDecoration(),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLabel('Periode Pembayaran Kas'),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_month_rounded,
                              size: 20,
                              color: AppTheme.primaryBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _selectedPeriode.label,
                                style: GoogleFonts.poppins(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => setState(
                                        () => _selectedPeriode =
                                            _selectedPeriode.shift(-1),
                                      ),
                              icon: const Icon(Icons.chevron_left_rounded),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => setState(
                                        () => _selectedPeriode =
                                            _selectedPeriode.shift(1),
                                      ),
                              icon: const Icon(Icons.chevron_right_rounded),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildLabel('Nama Anggota / Pengirim'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _namaController,
                        enabled: !_isSubmitting,
                        textInputAction: TextInputAction.next,
                        decoration: AppTheme.inputDecoration(
                          hintText: 'Nama lengkap Anda',
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Nama wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      _buildLabel('Nominal Pembayaran (Rp)'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _nominalController,
                        enabled: !_isSubmitting,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: AppTheme.inputDecoration(
                          hintText: 'Contoh: 25000',
                          prefixIcon: Icons.payments_outlined,
                        ),
                        validator: (v) {
                          final n = int.tryParse(
                                (v ?? '').replaceAll(RegExp(r'[^0-9]'), ''),
                              ) ??
                              0;
                          if (n <= 0) return 'Masukkan nominal yang valid';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildLabel('Metode Pembayaran'),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: _metodePembayaran,
                        decoration: AppTheme.inputDecoration(
                          hintText: 'Pilih metode pembayaran',
                          prefixIcon: Icons.account_balance_wallet_outlined,
                        ),
                        items: _metodeOptions
                            .map(
                              (m) => DropdownMenuItem<String>(
                                value: m,
                                child: Text(
                                  m,
                                  style: GoogleFonts.lato(fontSize: 15),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: _isSubmitting
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _metodePembayaran = val);
                                }
                              },
                      ),
                      const SizedBox(height: 16),
                      _buildLabel('Tanggal Pembayaran'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _tanggalController,
                        readOnly: true,
                        onTap: _isSubmitting ? null : _pickTanggalBayar,
                        decoration: AppTheme.inputDecoration(
                          hintText: 'DD/MM/YYYY',
                          prefixIcon: Icons.event_available_outlined,
                          suffixIcon: IconButton(
                            onPressed: _isSubmitting ? null : _pickTanggalBayar,
                            icon: const Icon(
                              Icons.edit_calendar_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Tanggal bayar wajib dipilih'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      _buildLabel('Bukti Pembayaran (Wajib)'),
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: _isSubmitting ? null : _showProofPickerSheet,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _proofBytes != null
                                  ? AppTheme.primaryBlue
                                  : AppTheme.borderLight,
                            ),
                          ),
                          child: _proofBytes != null
                              ? Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: SizedBox(
                                        width: double.infinity,
                                        height: 190,
                                        child: Image.memory(
                                          _proofBytes!,
                                          fit: BoxFit.contain,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.refresh_rounded,
                                          size: 16,
                                          color: AppTheme.primaryBlue,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Ketuk untuk ganti foto bukti',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.primaryBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                )
                              : Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 20,
                                  ),
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryBlue
                                              .withValues(alpha: 0.12),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.add_photo_alternate_outlined,
                                          color: AppTheme.primaryBlue,
                                          size: 28,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'Unggah Bukti Transfer / Kwitansi',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Format JPG/PNG dari galeri atau kamera',
                                        style: GoogleFonts.lato(
                                          fontSize: 12.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildLabel('Catatan Tambahan (Opsional)'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _catatanController,
                        enabled: !_isSubmitting,
                        maxLines: 2,
                        textInputAction: TextInputAction.done,
                        decoration: AppTheme.inputDecoration(
                          hintText: 'Contoh: Transfer dari rekening a.n. Siti',
                          prefixIcon: Icons.notes_rounded,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _isSubmitting ? null : _handleSubmit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.send_rounded, size: 19),
                          label: Text(
                            _isSubmitting
                                ? 'Mengirim Bukti...'
                                : 'Kirim Konfirmasi ke Admin',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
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
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppTheme.textPrimary,
      ),
    );
  }
}
