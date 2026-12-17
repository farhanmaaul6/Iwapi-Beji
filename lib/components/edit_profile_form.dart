import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_photo.dart';
import 'package:iwapi_beji/components/photo_adjust_dialog.dart';

/// Shared profile edit form body used by both Admin and User profile editors.
class EditProfileFormPage extends StatefulWidget {
  const EditProfileFormPage({
    super.key,
    required this.pageTitle,
    required this.namaLabel,
    required this.namaHint,
    required this.rantingLabel,
    required this.emailLabel,
    required this.alamatLabel,
    required this.successMessage,
    required this.profile,
    this.onSave,
    this.onSaveWithPhoto,
    this.initialFotoUrl,
    this.enablePhotoEdit = false,
  });

  final String pageTitle;
  final String namaLabel;
  final String namaHint;
  final String rantingLabel;
  final String emailLabel;
  final String alamatLabel;
  final String successMessage;
  final AdminProfile profile;
  final String? initialFotoUrl;
  final bool enablePhotoEdit;
  final Future<void> Function(AdminProfile updated)? onSave;
  final Future<void> Function(
    AdminProfile updated,
    Uint8List? newPhotoBytes,
    bool removeExistingPhoto,
  )? onSaveWithPhoto;

  @override
  State<EditProfileFormPage> createState() => _EditProfileFormPageState();
}

class _EditProfileFormPageState extends State<EditProfileFormPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _rantingController;
  late final TextEditingController _emailController;
  late final TextEditingController _alamatController;
  late final TextEditingController _teleponController;

  bool _isSaving = false;
  Uint8List? _selectedPhotoBytes;
  bool _removeExistingPhoto = false;

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(text: widget.profile.nama);
    _rantingController = TextEditingController(text: widget.profile.ranting);
    _emailController = TextEditingController(
      text: widget.profile.email.trim() == '-' ? '' : widget.profile.email,
    );
    _alamatController = TextEditingController(text: widget.profile.alamat);
    _teleponController = TextEditingController(text: widget.profile.telepon);
  }

  @override
  void dispose() {
    _namaController.dispose();
    _rantingController.dispose();
    _emailController.dispose();
    _alamatController.dispose();
    _teleponController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      final updated = AdminProfile(
        nama: _namaController.text.trim(),
        ranting: _rantingController.text.trim(),
        email: _emailController.text.trim(),
        alamat: _alamatController.text.trim(),
        telepon: _teleponController.text.trim(),
      );

      if (widget.onSaveWithPhoto != null) {
        await widget.onSaveWithPhoto!(
          updated,
          _selectedPhotoBytes,
          _removeExistingPhoto,
        );
      } else if (widget.onSave != null) {
        await widget.onSave!(updated);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.successMessage),
          backgroundColor: const Color(0xFF16A34A),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui profil: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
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
      final adjusted = await showPhotoAdjustDialog(context, rawBytes);
      if (adjusted == null || !mounted) return;
      setState(() {
        _selectedPhotoBytes = adjusted;
        _removeExistingPhoto = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memilih foto profil: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  void _showPhotoPicker() {
    if (_isSaving) return;
    if (kIsWeb) {
      _pickPhoto(ImageSource.gallery);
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
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickPhoto(ImageSource.gallery);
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
                    _pickPhoto(ImageSource.camera);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPhotoEditorSection() {
    final existingUrl = _removeExistingPhoto ? null : widget.initialFotoUrl;
    final hasPhoto = _selectedPhotoBytes != null ||
        (existingUrl != null && existingUrl.trim().isNotEmpty);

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
            onTap: _showPhotoPicker,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                width: 76,
                height: 76,
                color: AppTheme.primaryBlue.withValues(alpha: 0.10),
                child: _selectedPhotoBytes != null
                    ? Image.memory(_selectedPhotoBytes!, fit: BoxFit.cover)
                    : (existingUrl != null && existingUrl.trim().isNotEmpty)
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
                  'Foto Profil (1:1)',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasPhoto
                      ? 'Ukuran & posisi disesuaikan ke bingkai 1:1'
                      : 'Pilih foto & sesuaikan ukurannya',
                  style: GoogleFonts.lato(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _isSaving ? null : _showPhotoPicker,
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
                      icon: const Icon(Icons.crop_rounded, size: 15),
                      label: Text(
                        hasPhoto ? 'Ganti & Atur' : 'Pilih Foto',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (hasPhoto)
                      TextButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => setState(() {
                                  _selectedPhotoBytes = null;
                                  _removeExistingPhoto = true;
                                }),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: const Icon(Icons.delete_outline_rounded, size: 15),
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
          widget.pageTitle,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary,
          ),
        ),
        leading: IconButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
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
                      if (widget.enablePhotoEdit) ...[
                        _buildPhotoEditorSection(),
                        const SizedBox(height: 18),
                      ],
                      _buildField(
                        label: widget.namaLabel,
                        hint: widget.namaHint,
                        icon: Icons.badge_outlined,
                        controller: _namaController,
                        action: TextInputAction.next,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Nama wajib diisi'
                                : null,
                      ),
                      const SizedBox(height: 16),
                      _buildField(
                        label: widget.rantingLabel,
                        hint: 'Contoh: Ranting Beji',
                        icon: Icons.account_tree_outlined,
                        controller: _rantingController,
                        action: TextInputAction.next,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Ranting wajib diisi'
                                : null,
                      ),
                      const SizedBox(height: 16),
                      _buildField(
                        label: widget.emailLabel,
                        hint: 'Contoh: nama@email.com (opsional)',
                        icon: Icons.email_outlined,
                        controller: _emailController,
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
                      const SizedBox(height: 16),
                      _buildField(
                        label: widget.alamatLabel,
                        hint: 'Contoh: Beji, Kota Depok, Jawa Barat',
                        icon: Icons.location_on_outlined,
                        controller: _alamatController,
                        maxLines: 2,
                        action: TextInputAction.next,
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Alamat wajib diisi'
                                : null,
                      ),
                      const SizedBox(height: 16),
                      _buildField(
                        label: 'Nomor Telepon',
                        hint: 'Contoh: 087880624699',
                        icon: Icons.phone_outlined,
                        controller: _teleponController,
                        keyboardType: TextInputType.phone,
                        action: TextInputAction.done,
                        onSubmitted: (_) => _handleSave(),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty)
                                ? 'Nomor telepon wajib diisi'
                                : null,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isSaving ? null : _handleSave,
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
                          child: _isSaving
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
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
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.save_rounded, size: 20),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Simpan Profil',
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
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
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
          enabled: !_isSaving,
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
}
