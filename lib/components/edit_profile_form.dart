import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';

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
    required this.onSave,
  });

  final String pageTitle;
  final String namaLabel;
  final String namaHint;
  final String rantingLabel;
  final String emailLabel;
  final String alamatLabel;
  final String successMessage;
  final AdminProfile profile;
  final Future<void> Function(AdminProfile updated) onSave;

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

  @override
  void initState() {
    super.initState();
    _namaController = TextEditingController(text: widget.profile.nama);
    _rantingController = TextEditingController(text: widget.profile.ranting);
    _emailController = TextEditingController(text: widget.profile.email);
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

      await widget.onSave(updated);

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
                        hint: 'Contoh: nama@email.com',
                        icon: Icons.email_outlined,
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        action: TextInputAction.next,
                        validator: (v) {
                          final text = v?.trim() ?? '';
                          if (text.isEmpty) return 'Email wajib diisi';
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
