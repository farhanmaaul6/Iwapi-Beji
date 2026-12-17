import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_photo.dart';
import 'package:iwapi_beji/components/phone_utils.dart';
import 'package:iwapi_beji/components/photo_adjust_dialog.dart';

/// Uploads compressed member photo bytes to Firebase Storage, or falls back to
/// an inline data URI in Firestore if Storage is unavailable/unauthorized.
Future<String> uploadPengurusPhoto(String docId, Uint8List imageBytes) {
  return uploadImageBytesWithFallback(
    storagePath: 'anggota_foto/$docId.jpg',
    imageBytes: imageBytes,
  );
}

/// Reusable form page body shared between adding and updating a [Pengurus].
class PengurusFormBody extends StatefulWidget {
  const PengurusFormBody({
    super.key,
    required this.title,
    required this.subtitle,
    required this.submitLabel,
    required this.successMessage,
    this.onSubmit,
    this.onSubmitWithAccount,
    this.enableAccountSection = false,
    this.initialPengurus,
    this.showBackButton = false,
  });

  final String title;
  final String subtitle;
  final String submitLabel;
  final String successMessage;
  final Pengurus? initialPengurus;
  final bool showBackButton;
  final bool enableAccountSection;
  final Future<void> Function(
    Pengurus pengurus,
    Uint8List? imageBytes,
    bool removeExistingPhoto,
  )? onSubmit;
  final Future<void> Function(
    Pengurus pengurus,
    Uint8List? imageBytes,
    bool removeExistingPhoto, {
    required bool createAccount,
    required String email,
    required String password,
  })? onSubmitWithAccount;

  @override
  State<PengurusFormBody> createState() => _PengurusFormBodyState();
}

class _PengurusFormBodyState extends State<PengurusFormBody> {
  GlobalKey<FormState>? _formKey;
  TextEditingController? _namaController;
  TextEditingController? _alamatController;
  TextEditingController? _noHpController;
  TextEditingController? _jenisUsahaController;
  TextEditingController? _perizinanController;
  TextEditingController? _emailController;
  TextEditingController? _passwordController;

  Uint8List? _selectedImageBytes;
  bool? _removeExistingPhoto = false;
  bool? _isSubmitting = false;
  bool? _obscurePassword = true;

  GlobalKey<FormState> get _resolvedFormKey =>
      _formKey ??= GlobalKey<FormState>();

  TextEditingController get _resolvedNamaController =>
      _namaController ??=
          TextEditingController(text: widget.initialPengurus?.nama ?? '');

  TextEditingController get _resolvedAlamatController =>
      _alamatController ??=
          TextEditingController(text: widget.initialPengurus?.alamat ?? '');

  TextEditingController get _resolvedNoHpController =>
      _noHpController ??=
          TextEditingController(text: widget.initialPengurus?.noHp ?? '');

  TextEditingController get _resolvedJenisUsahaController =>
      _jenisUsahaController ??= TextEditingController(
        text: widget.initialPengurus?.jenisUsaha ?? '',
      );

  TextEditingController get _resolvedPerizinanController =>
      _perizinanController ??= TextEditingController(
        text: widget.initialPengurus?.perizinan ?? '',
      );

  TextEditingController get _resolvedEmailController =>
      _emailController ??= TextEditingController();

  TextEditingController get _resolvedPasswordController =>
      _passwordController ??= TextEditingController();

  @override
  void initState() {
    super.initState();
    _resolvedNamaController;
    _resolvedAlamatController;
    _resolvedNoHpController;
    _resolvedJenisUsahaController;
    _resolvedPerizinanController;
    if (widget.enableAccountSection) {
      _resolvedEmailController;
      _resolvedPasswordController;
    }
  }

  @override
  void dispose() {
    _namaController?.dispose();
    _alamatController?.dispose();
    _noHpController?.dispose();
    _jenisUsahaController?.dispose();
    _perizinanController?.dispose();
    _emailController?.dispose();
    _passwordController?.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;
      final rawBytes = await picked.readAsBytes();
      if (!mounted) return;
      final adjustedBytes = await showPhotoAdjustDialog(context, rawBytes);
      if (adjustedBytes == null || !mounted) return;
      setState(() {
        _selectedImageBytes = adjustedBytes;
        _removeExistingPhoto = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih foto: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _showPhotoSourcePicker() async {
    if (_isSubmitting ?? false) return;
    if (kIsWeb) {
      await _pickImage(ImageSource.gallery);
      return;
    }

    await showModalBottomSheet<void>(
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
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickImage(ImageSource.gallery);
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: AppTheme.primaryBlue,
                  ),
                  title: Text(
                    'Ambil dari Kamera',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickImage(ImageSource.camera);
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
    if (!(_resolvedFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    try {
      final pengurus = Pengurus(
        id: widget.initialPengurus?.id ?? '',
        nama: _resolvedNamaController.text.trim(),
        alamat: _resolvedAlamatController.text.trim(),
        noHp: _resolvedNoHpController.text.trim(),
        jenisUsaha: _resolvedJenisUsahaController.text.trim(),
        perizinan: _resolvedPerizinanController.text.trim(),
        fotoUrl: widget.initialPengurus?.fotoUrl,
      );

      if (widget.onSubmitWithAccount != null) {
        await widget.onSubmitWithAccount!(
          pengurus,
          _selectedImageBytes,
          _removeExistingPhoto ?? false,
          createAccount: widget.enableAccountSection,
          email: _resolvedEmailController.text.trim(),
          password: _resolvedPasswordController.text,
        );
      } else if (widget.onSubmit != null) {
        await widget.onSubmit!(
          pengurus,
          _selectedImageBytes,
          _removeExistingPhoto ?? false,
        );
      }
      if (!mounted) return;
      await _showSuccessDialog();
    } on FirebaseException catch (e) {
      if (!mounted) return;
      final message = e.plugin == 'firebase_storage'
          ? 'Gagal upload foto ke Firebase Storage (${e.code}). Pastikan Storage aktif & Storage Rules mengizinkan upload.'
          : 'Gagal menyimpan data (${e.code}): ${e.message ?? ""}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan data: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _showSuccessDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFDCFCE7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Color(0xFF16A34A),
              size: 28,
            ),
          ),
          title: Text(
            'Berhasil',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
          content: Text(
            widget.successMessage,
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              fontSize: 15,
              color: AppTheme.textSecondary,
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pushNamedAndRemoveUntil(
                    '/Navbarpageadmin',
                    (route) => false,
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Kembali ke Beranda',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting = _isSubmitting ?? false;

    return Container(
      color: AppTheme.surfaceBg,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (widget.showBackButton) ...[
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.borderLight),
                          ),
                          child: IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 18,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.title,
                              style: GoogleFonts.poppins(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.subtitle,
                              style: GoogleFonts.lato(
                                fontSize: 14.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: AppTheme.cardDecoration(),
                    child: Form(
                      key: _resolvedFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildPhotoSection(isSubmitting),
                          const SizedBox(height: 20),
                          _buildField(
                            label: 'Nama Lengkap',
                            hint: 'Contoh: Siti Rahmawati',
                            icon: Icons.person_outline_rounded,
                            controller: _resolvedNamaController,
                            isSubmitting: isSubmitting,
                            action: TextInputAction.next,
                            validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Nama wajib diisi'
                                    : null,
                          ),
                          const SizedBox(height: 16),
                          _buildField(
                            label: 'Alamat',
                            hint: 'Contoh: Jl. Nusantara No. 12, Beji',
                            icon: Icons.location_on_outlined,
                            controller: _resolvedAlamatController,
                            isSubmitting: isSubmitting,
                            maxLines: 2,
                            action: TextInputAction.next,
                            validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Alamat wajib diisi'
                                    : null,
                          ),
                          const SizedBox(height: 16),
                          _buildField(
                            label: 'Nomor HP / WhatsApp',
                            hint: 'Contoh: 081234567890',
                            icon: Icons.phone_outlined,
                            controller: _resolvedNoHpController,
                            isSubmitting: isSubmitting,
                            keyboardType: TextInputType.phone,
                            action: TextInputAction.next,
                            validator: (v) {
                              final text = v?.trim() ?? '';
                              if (text.isEmpty) {
                                return 'Nomor HP wajib diisi';
                              }
                              if (!isValidPhoneNumber(text)) {
                                return 'Format nomor HP tidak valid';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          _buildField(
                            label: 'Jenis Usaha',
                            hint: 'Contoh: Kuliner / Fashion / Kerajinan',
                            icon: Icons.storefront_outlined,
                            controller: _resolvedJenisUsahaController,
                            isSubmitting: isSubmitting,
                            action: TextInputAction.next,
                            validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Jenis usaha wajib diisi'
                                    : null,
                          ),
                          const SizedBox(height: 16),
                          _buildField(
                            label: 'Perizinan Usaha',
                            hint: 'Contoh: NIB / PIRT / Halal / Belum Ada',
                            icon: Icons.verified_user_outlined,
                            controller: _resolvedPerizinanController,
                            isSubmitting: isSubmitting,
                            action: widget.enableAccountSection
                                ? TextInputAction.next
                                : TextInputAction.done,
                            onSubmitted: widget.enableAccountSection
                                ? null
                                : (_) => _handleSubmit(),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? 'Perizinan wajib diisi'
                                    : null,
                          ),
                          if (widget.enableAccountSection) ...[
                            const SizedBox(height: 18),
                            _buildAccountSection(isSubmitting),
                          ],
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: isSubmitting ? null : _handleSubmit,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryBlue,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor:
                                    AppTheme.primaryBlue.withValues(alpha: 0.6),
                                disabledForegroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: isSubmitting
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                    Colors.white),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          'Menyimpan...',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Icon(Icons.save_rounded,
                                            size: 20),
                                        const SizedBox(width: 8),
                                        Text(
                                          widget.submitLabel,
                                          style: GoogleFonts.poppins(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection(bool isSubmitting) {
    final removePhoto = _removeExistingPhoto ?? false;
    final existingUrl =
        removePhoto ? null : widget.initialPengurus?.fotoUrl;
    final hasPhoto =
        _selectedImageBytes != null ||
        (existingUrl != null && existingUrl.isNotEmpty);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _showPhotoSourcePicker,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: 72,
                height: 72,
                color: AppTheme.primaryBlue.withValues(alpha: 0.10),
                child: _selectedImageBytes != null
                    ? Image.memory(
                        _selectedImageBytes!,
                        fit: BoxFit.cover,
                      )
                    : (existingUrl != null && existingUrl.isNotEmpty)
                        ? PengurusPhotoImage(
                            fotoUrl: existingUrl,
                            fit: BoxFit.cover,
                            fallback: const Icon(
                              Icons.person_outline_rounded,
                              size: 32,
                              color: AppTheme.primaryBlue,
                            ),
                          )
                        : const Icon(
                            Icons.add_a_photo_outlined,
                            size: 28,
                            color: AppTheme.primaryBlue,
                          ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Foto Anggota',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasPhoto
                      ? 'Foto siap ditampilkan di halaman Home'
                      : 'Opsional • JPG/PNG maksimal 512px',
                  style: GoogleFonts.lato(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: isSubmitting ? null : _showPhotoSourcePicker,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryBlue,
                        side: BorderSide(
                          color: AppTheme.primaryBlue.withValues(alpha: 0.35),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.upload_rounded, size: 16),
                      label: Text(
                        hasPhoto ? 'Ganti Foto' : 'Pilih Foto',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (hasPhoto)
                      TextButton.icon(
                        onPressed: isSubmitting
                            ? null
                            : () {
                                setState(() {
                                  _selectedImageBytes = null;
                                  _removeExistingPhoto = true;
                                });
                              },
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 16),
                        label: Text(
                          'Hapus',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    required bool isSubmitting,
    required TextInputAction action,
    String? Function(String?)? validator,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    void Function(String)? onSubmitted,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF334155),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          enabled: !isSubmitting,
          keyboardType: keyboardType,
          textInputAction: action,
          maxLines: maxLines,
          onFieldSubmitted: onSubmitted,
          decoration: AppTheme.inputDecoration(
            hintText: hint,
            prefixIcon: icon,
          ),
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildAccountSection(bool isSubmitting) {
    final obscure = _obscurePassword ?? true;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.vpn_key_outlined,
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
                      'Akun Login & Password User',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      'Otomatis mendaftarkan user agar bisa login dengan No HP/Email',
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
          const SizedBox(height: 14),
          _buildField(
            label: 'Email Akun (Opsional)',
            hint: 'nama@email.com (opsional)',
            icon: Icons.mail_outline_rounded,
            controller: _resolvedEmailController,
            isSubmitting: isSubmitting,
            keyboardType: TextInputType.emailAddress,
            action: TextInputAction.next,
            validator: (v) {
              final text = v?.trim() ?? '';
              if (text.isEmpty) return null;
              if (!text.contains('@') || !text.contains('.')) {
                return 'Format email tidak valid';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Password Akun User',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _resolvedPasswordController,
            enabled: !isSubmitting,
            obscureText: obscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _handleSubmit(),
            decoration: AppTheme.inputDecoration(
              hintText: 'Minimal 6 karakter',
              prefixIcon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscurePassword = !obscure),
                icon: Icon(
                  obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
            validator: (v) {
              final text = v ?? '';
              if (text.isEmpty) return 'Password akun wajib diisi';
              if (text.length < 6) return 'Password minimal 6 karakter';
              return null;
            },
          ),
        ],
      ),
    );
  }
}
