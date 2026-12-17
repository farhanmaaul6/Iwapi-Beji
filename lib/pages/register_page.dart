import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/phone_utils.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  GlobalKey<FormState>? _formKey;
  TextEditingController? _namaController;
  TextEditingController? _emailController;
  TextEditingController? _phoneController;
  TextEditingController? _alamatController;
  TextEditingController? _jenisUsahaController;
  TextEditingController? _perizinanController;
  TextEditingController? _passwordController;
  TextEditingController? _confirmPasswordController;

  bool? _obscurePassword = true;
  bool? _obscureConfirmPassword = true;
  bool? _isLoading = false;
  String? _errorMessage;

  GlobalKey<FormState> get _resolvedFormKey =>
      _formKey ??= GlobalKey<FormState>();
  TextEditingController get _resolvedNamaController =>
      _namaController ??= TextEditingController();
  TextEditingController get _resolvedEmailController =>
      _emailController ??= TextEditingController();
  TextEditingController get _resolvedPhoneController =>
      _phoneController ??= TextEditingController();
  TextEditingController get _resolvedAlamatController =>
      _alamatController ??= TextEditingController();
  TextEditingController get _resolvedJenisUsahaController =>
      _jenisUsahaController ??= TextEditingController();
  TextEditingController get _resolvedPerizinanController =>
      _perizinanController ??= TextEditingController();
  TextEditingController get _resolvedPasswordController =>
      _passwordController ??= TextEditingController();
  TextEditingController get _resolvedConfirmPasswordController =>
      _confirmPasswordController ??= TextEditingController();

  @override
  void dispose() {
    _namaController?.dispose();
    _emailController?.dispose();
    _phoneController?.dispose();
    _alamatController?.dispose();
    _jenisUsahaController?.dispose();
    _perizinanController?.dispose();
    _passwordController?.dispose();
    _confirmPasswordController?.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();
    if (!(_resolvedFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final nama = _resolvedNamaController.text.trim();
    final enteredEmail = _resolvedEmailController.text.trim();
    final rawPhone = _resolvedPhoneController.text.trim();
    final alamat = _resolvedAlamatController.text.trim();
    final jenisUsaha = _resolvedJenisUsahaController.text.trim();
    final perizinan = _resolvedPerizinanController.text.trim();
    final normalizedPhone = normalizePhoneNumber(rawPhone);
    final effectiveAuthEmail = enteredEmail.isNotEmpty
        ? enteredEmail
        : buildSyntheticAuthEmail(normalizedPhone);
    final password = _resolvedPasswordController.text;

    try {
      final existingEmailForPhone = await resolveEmailFromIdentifier(rawPhone);
      if (existingEmailForPhone != null) {
        if (!mounted) return;
        setState(() {
          _errorMessage =
              'Nomor HP sudah terdaftar. Gunakan nomor lain atau masuk ke akun Anda.';
        });
        return;
      }

      final firestore = FirebaseFirestore.instance;
      if (enteredEmail.isNotEmpty) {
        final lowerEmail = enteredEmail.toLowerCase();
        final emailDoc =
            await firestore.collection('email_lookup').doc(lowerEmail).get();
        final byEmailProfile = await firestore
            .collection('user_profiles')
            .where('emailLower', isEqualTo: lowerEmail)
            .limit(1)
            .get();
        if (emailDoc.exists || byEmailProfile.docs.isNotEmpty) {
          if (!mounted) return;
          setState(() {
            _errorMessage =
                'Email sudah terdaftar pada akun lain. Gunakan email lain atau masuk ke akun Anda.';
          });
          return;
        }
      }

      // Check if Admin already added an unlinked iwapi member with this phone;
      // enforce 1 user = 1 anggota by migrating that record onto user.uid.
      String preservedFotoUrl = '';
      String preservedJenisUsaha = '';
      String preservedPerizinan = '';
      final duplicateManualMemberIds = <String>[];
      final existingMembers = await firestore.collection('iwapi').get();
      for (final doc in existingMembers.docs) {
        final mNorm =
            normalizePhoneNumber((doc.data()['noHp'] ?? '').toString());
        if (mNorm.isNotEmpty && mNorm == normalizedPhone) {
          final linkedProfile =
              await firestore.collection('user_profiles').doc(doc.id).get();
          if (linkedProfile.exists) {
            if (!mounted) return;
            setState(() {
              _errorMessage =
                  'Nomor HP sudah terhubung ke akun anggota lain (1 user = 1 data).';
            });
            return;
          }
          preservedFotoUrl = (doc.data()['fotoUrl'] ?? '').toString().trim();
          preservedJenisUsaha =
              (doc.data()['jenisUsaha'] ?? '').toString().trim();
          preservedPerizinan =
              (doc.data()['perizinan'] ?? '').toString().trim();
          duplicateManualMemberIds.add(doc.id);
        }
      }

      final credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: effectiveAuthEmail,
        password: password,
      );

      final user = credential.user;
      if (user == null) {
        if (!mounted) return;
        setState(() {
          _errorMessage = 'Gagal membuat akun. Silakan coba lagi.';
        });
        return;
      }

      try {
        await user.updateDisplayName(nama);
      } catch (_) {}

      await firestore.collection('user_profiles').doc(user.uid).set({
        'uid': user.uid,
        'nama': nama,
        'ranting': 'Ranting Beji',
        'email': enteredEmail,
        'emailLower': enteredEmail.toLowerCase(),
        'authEmail': effectiveAuthEmail,
        'alamat': alamat,
        'telepon': rawPhone,
        'teleponNormalized': normalizedPhone,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      final member = Pengurus(
        id: user.uid,
        nama: nama,
        alamat: alamat,
        noHp: rawPhone,
        jenisUsaha: jenisUsaha.isNotEmpty
            ? jenisUsaha
            : (preservedJenisUsaha.isNotEmpty
                ? preservedJenisUsaha
                : 'Anggota IWAPI'),
        perizinan: perizinan.isNotEmpty
            ? perizinan
            : (preservedPerizinan.isNotEmpty ? preservedPerizinan : '-'),
        fotoUrl: preservedFotoUrl,
      );
      await firestore
          .collection('iwapi')
          .doc(user.uid)
          .set(member.toJson(), SetOptions(merge: true));

      for (final oldDocId in duplicateManualMemberIds) {
        if (oldDocId != user.uid) {
          await firestore.collection('iwapi').doc(oldDocId).delete();
        }
      }

      await syncLoginLookups(
        uid: user.uid,
        authEmail: effectiveAuthEmail,
        rawPhone: rawPhone,
        displayEmail: enteredEmail,
        syncEmailLookup: true,
      );

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        '/Navbarpageuser',
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _mapAuthError(e.code);
      });
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Gagal menyimpan data ke Firestore (${e.code}): ${e.message ?? ""}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan saat mendaftar. Silakan coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _mapAuthError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan gunakan email lain atau masuk.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan minimal 6 karakter.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan Anda.';
      default:
        return 'Gagal mendaftar ($code). Periksa kembali data Anda.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = _isLoading ?? false;
    final obscurePassword = _obscurePassword ?? true;
    final obscureConfirm = _obscureConfirmPassword ?? true;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFF0F6FF),
              Colors.white,
              Color(0xFFF8FAFC),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -70,
              right: -50,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              bottom: -80,
              left: -60,
              child: Container(
                width: 230,
                height: 230,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.primaryBlue.withValues(alpha: 0.06),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppTheme.borderLight),
                              ),
                              child: IconButton(
                                onPressed: isLoading
                                    ? null
                                    : () => Navigator.of(context).pop(),
                                icon: const Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 18,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Buat Akun Baru',
                                    style: GoogleFonts.poppins(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    'Daftar dengan nomor HP & data usaha',
                                    style: GoogleFonts.lato(
                                      fontSize: 14,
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
                          padding: const EdgeInsets.all(24),
                          decoration: AppTheme.cardDecoration(),
                          child: Form(
                            key: _resolvedFormKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_errorMessage != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEF2F2),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: const Color(0xFFFECACA),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.error_outline_rounded,
                                          color: Color(0xFFDC2626),
                                          size: 20,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            _errorMessage!,
                                            style: GoogleFonts.lato(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFFB91C1C),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                ],
                                _buildLabel('Nama Lengkap'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _resolvedNamaController,
                                  textInputAction: TextInputAction.next,
                                  enabled: !isLoading,
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'Contoh: Siti Rahmawati',
                                    prefixIcon: Icons.person_outline_rounded,
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Nama lengkap wajib diisi'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                _buildLabel('Nomor HP / WhatsApp'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _resolvedPhoneController,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [
                                    AutofillHints.telephoneNumber,
                                  ],
                                  enabled: !isLoading,
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'Contoh: 081234567890',
                                    prefixIcon: Icons.phone_outlined,
                                  ),
                                  validator: (value) {
                                    final text = value?.trim() ?? '';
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
                                _buildLabel('Email (Opsional)'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _resolvedEmailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.email],
                                  enabled: !isLoading,
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'nama@email.com (opsional)',
                                    prefixIcon: Icons.mail_outline_rounded,
                                  ),
                                  validator: (value) {
                                    final text = value?.trim() ?? '';
                                    if (text.isEmpty) return null;
                                    if (!text.contains('@') ||
                                        !text.contains('.')) {
                                      return 'Format email tidak valid';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                _buildLabel('Alamat'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _resolvedAlamatController,
                                  textInputAction: TextInputAction.next,
                                  maxLines: 2,
                                  enabled: !isLoading,
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'Contoh: Jl. Nusantara, Beji',
                                    prefixIcon: Icons.location_on_outlined,
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Alamat wajib diisi'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                _buildLabel('Jenis Usaha'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _resolvedJenisUsahaController,
                                  textInputAction: TextInputAction.next,
                                  enabled: !isLoading,
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'Contoh: Kuliner / Fashion',
                                    prefixIcon: Icons.storefront_outlined,
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Jenis usaha wajib diisi'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                _buildLabel('Perizinan Usaha'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _resolvedPerizinanController,
                                  textInputAction: TextInputAction.next,
                                  enabled: !isLoading,
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'Contoh: NIB / PIRT / Belum Ada',
                                    prefixIcon: Icons.verified_user_outlined,
                                  ),
                                  validator: (v) =>
                                      (v == null || v.trim().isEmpty)
                                          ? 'Perizinan wajib diisi'
                                          : null,
                                ),
                                const SizedBox(height: 16),
                                _buildLabel('Password'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller: _resolvedPasswordController,
                                  obscureText: obscurePassword,
                                  textInputAction: TextInputAction.next,
                                  enabled: !isLoading,
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'Minimal 6 karakter',
                                    prefixIcon: Icons.lock_outline_rounded,
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() => _obscurePassword =
                                            !obscurePassword);
                                      },
                                      icon: Icon(
                                        obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: AppTheme.textSecondary,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Password wajib diisi';
                                    }
                                    if (value.length < 6) {
                                      return 'Password minimal 6 karakter';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                _buildLabel('Konfirmasi Password'),
                                const SizedBox(height: 8),
                                TextFormField(
                                  controller:
                                      _resolvedConfirmPasswordController,
                                  obscureText: obscureConfirm,
                                  textInputAction: TextInputAction.done,
                                  enabled: !isLoading,
                                  onFieldSubmitted: (_) => _handleRegister(),
                                  decoration: AppTheme.inputDecoration(
                                    hintText: 'Ulangi password',
                                    prefixIcon: Icons.lock_reset_rounded,
                                    suffixIcon: IconButton(
                                      onPressed: () {
                                        setState(() => _obscureConfirmPassword =
                                            !obscureConfirm);
                                      },
                                      icon: Icon(
                                        obscureConfirm
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: AppTheme.textSecondary,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Konfirmasi password wajib diisi';
                                    }
                                    if (value !=
                                        _resolvedPasswordController.text) {
                                      return 'Password tidak cocok';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  height: 52,
                                  child: ElevatedButton(
                                    onPressed:
                                        isLoading ? null : _handleRegister,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.primaryBlue,
                                      foregroundColor: Colors.white,
                                      disabledBackgroundColor: AppTheme
                                          .primaryBlue
                                          .withValues(alpha: 0.6),
                                      disabledForegroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: isLoading
                                        ? Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2.2,
                                                  valueColor:
                                                      AlwaysStoppedAnimation<
                                                          Color>(Colors.white),
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Text(
                                                'Mendaftar...',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          )
                                        : Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Text(
                                                'Daftar Sekarang',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              const Icon(
                                                Icons.person_add_alt_1_rounded,
                                                size: 20,
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Sudah punya akun?',
                              style: GoogleFonts.lato(
                                fontSize: 14.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            TextButton(
                              onPressed: isLoading
                                  ? null
                                  : () => Navigator.of(context).pop(),
                              style: TextButton.styleFrom(
                                foregroundColor: AppTheme.primaryBlue,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                              ),
                              child: Text(
                                'Masuk',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF334155),
      ),
    );
  }
}
