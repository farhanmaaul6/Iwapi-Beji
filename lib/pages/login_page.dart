import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/auth_redirect.dart';
import 'package:iwapi_beji/components/phone_utils.dart';
import 'package:iwapi_beji/pages/register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const Color _primaryBlue = AppTheme.primaryBlue;

  GlobalKey<FormState>? _formKey;
  TextEditingController? _emailController;
  TextEditingController? _passwordController;

  bool? _obscurePassword = true;
  bool? _isLoading = false;
  String? _errorMessage;

  GlobalKey<FormState> get _resolvedFormKey =>
      _formKey ??= GlobalKey<FormState>();
  TextEditingController get _resolvedEmailController =>
      _emailController ??= TextEditingController();
  TextEditingController get _resolvedPasswordController =>
      _passwordController ??= TextEditingController();

  @override
  void dispose() {
    _emailController?.dispose();
    _passwordController?.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (!(_resolvedFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final identifier = _resolvedEmailController.text.trim();
      final candidates = await resolveAuthEmailCandidates(identifier);
      if (candidates.isEmpty) {
        if (!mounted) return;
        setState(() {
          _errorMessage =
              'Nomor HP belum terdaftar. Silakan daftar terlebih dahulu atau login dengan email.';
        });
        return;
      }

      UserCredential? credential;
      FirebaseAuthException? lastAuthError;
      for (final candidateEmail in candidates) {
        try {
          credential =
              await FirebaseAuth.instance.signInWithEmailAndPassword(
            email: candidateEmail,
            password: _resolvedPasswordController.text,
          );
          break;
        } on FirebaseAuthException catch (e) {
          lastAuthError = e;
          final canRetryNext = e.code == 'user-not-found' ||
              e.code == 'invalid-credential' ||
              e.code == 'wrong-password';
          if (!canRetryNext) rethrow;
        }
      }

      if (credential == null) {
        throw lastAuthError ??
            FirebaseAuthException(code: 'invalid-credential');
      }

      final signedInUser = credential.user;
      if (signedInUser != null && signedInUser.email != adminEmail) {
        final rejection = await validateIdentifierAgainstUserProfile(
          uid: signedInUser.uid,
          authEmail: signedInUser.email ?? '',
          identifier: identifier,
        );
        if (rejection != null) {
          await FirebaseAuth.instance.signOut();
          if (!mounted) return;
          setState(() {
            _errorMessage = rejection;
          });
          return;
        }
      }
      if (!mounted) return;

      final destination = homePageForUser(signedInUser);
      if (destination == null) {
        setState(() {
          _errorMessage = 'Gagal memuat data akun. Silakan coba lagi.';
        });
        return;
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => destination),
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
            'Gagal mengakses data akun (${e.code}). Periksa koneksi atau Firestore Rules.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan saat masuk. Silakan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final phoneFormKey = GlobalKey<FormState>();
    final passFormKey = GlobalKey<FormState>();
    final initialText = _resolvedEmailController.text.trim();
    final phoneController = TextEditingController(
      text: initialText.contains('@') ? '' : initialText,
    );
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();

    PhoneResetTarget? matchedTarget;
    bool isProcessing = false;
    bool obscureNew = true;
    bool obscureConfirm = true;
    String? dialogError;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> checkPhone() async {
              if (!(phoneFormKey.currentState?.validate() ?? false)) return;
              setDialogState(() {
                isProcessing = true;
                dialogError = null;
              });

              try {
                final found =
                    await lookupAccountForPhoneReset(phoneController.text.trim());
                if (found == null) {
                  setDialogState(() {
                    dialogError =
                        'Nomor HP belum terdaftar. Pastikan nomor sesuai data anggota.';
                    isProcessing = false;
                  });
                  return;
                }
                if (found.isAdmin) {
                  await FirebaseAuth.instance.sendPasswordResetEmail(
                    email: adminEmail,
                  );
                  if (!dialogContext.mounted) return;
                  Navigator.of(dialogContext).pop();
                  if (!mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Akun Admin: link reset password dikirim ke email $adminEmail.',
                      ),
                      backgroundColor: Color(0xFF16A34A),
                    ),
                  );
                  return;
                }

                setDialogState(() {
                  matchedTarget = found;
                  isProcessing = false;
                });
              } on FirebaseAuthException catch (e) {
                setDialogState(() {
                  dialogError = _mapResetError(e.code);
                  isProcessing = false;
                });
              } catch (e) {
                setDialogState(() {
                  dialogError = 'Gagal memeriksa nomor HP: $e';
                  isProcessing = false;
                });
              }
            }

            Future<void> saveNewPassword() async {
              final target = matchedTarget;
              if (target == null) return;
              if (!(passFormKey.currentState?.validate() ?? false)) return;

              setDialogState(() {
                isProcessing = true;
                dialogError = null;
              });

              try {
                await resetPasswordByPhoneDirect(
                  target: target,
                  newPassword: newPassController.text,
                );
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                _resolvedEmailController.text = target.telepon;
                _resolvedPasswordController.clear();
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Password berhasil diperbarui! Silakan login dengan No HP dan password baru Anda.',
                    ),
                    backgroundColor: Color(0xFF16A34A),
                  ),
                );
              } on FirebaseAuthException catch (e) {
                setDialogState(() {
                  dialogError = _mapResetError(e.code);
                  isProcessing = false;
                });
              } catch (e) {
                setDialogState(() {
                  dialogError = 'Gagal mengganti password: $e';
                  isProcessing = false;
                });
              }
            }

            final target = matchedTarget;
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                target == null ? 'Reset Password' : 'Buat Password Baru',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (dialogError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Text(
                          dialogError!,
                          style: GoogleFonts.lato(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (target == null)
                      Form(
                        key: phoneFormKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Masukkan nomor HP yang terdaftar untuk langsung mengganti password baru.',
                              style: GoogleFonts.lato(
                                fontSize: 14,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: phoneController,
                              enabled: !isProcessing,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => checkPhone(),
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
                          ],
                        ),
                      )
                    else
                      Form(
                        key: passFormKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFBBF7D0),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 18,
                                    color: Color(0xFF16A34A),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${target.nama} • ${target.telepon}',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF15803D),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: newPassController,
                              enabled: !isProcessing,
                              obscureText: obscureNew,
                              textInputAction: TextInputAction.next,
                              decoration: AppTheme.inputDecoration(
                                labelText: 'Password Baru',
                                hintText: 'Minimal 6 karakter',
                                prefixIcon: Icons.lock_outline_rounded,
                                suffixIcon: IconButton(
                                  onPressed: () => setDialogState(
                                    () => obscureNew = !obscureNew,
                                  ),
                                  icon: Icon(
                                    obscureNew
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 19,
                                  ),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Password baru wajib diisi';
                                }
                                if (v.length < 6) {
                                  return 'Password minimal 6 karakter';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: confirmPassController,
                              enabled: !isProcessing,
                              obscureText: obscureConfirm,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => saveNewPassword(),
                              decoration: AppTheme.inputDecoration(
                                labelText: 'Konfirmasi Password Baru',
                                hintText: 'Ulangi password baru',
                                prefixIcon: Icons.lock_reset_rounded,
                                suffixIcon: IconButton(
                                  onPressed: () => setDialogState(
                                    () => obscureConfirm = !obscureConfirm,
                                  ),
                                  icon: Icon(
                                    obscureConfirm
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 19,
                                  ),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Konfirmasi password wajib diisi';
                                }
                                if (v != newPassController.text) {
                                  return 'Password tidak sama';
                                }
                                return null;
                              },
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                if (target != null)
                  TextButton(
                    onPressed: isProcessing
                        ? null
                        : () => setDialogState(() {
                              matchedTarget = null;
                              dialogError = null;
                              newPassController.clear();
                              confirmPassController.clear();
                            }),
                    child: Text(
                      'Ganti No HP',
                      style: GoogleFonts.poppins(
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: isProcessing
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: isProcessing
                      ? null
                      : (target == null ? checkPhone : saveNewPassword),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isProcessing
                        ? 'Memproses...'
                        : (target == null ? 'Lanjut' : 'Simpan Password'),
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    phoneController.dispose();
    newPassController.dispose();
    confirmPassController.dispose();
  }

  String _mapAuthError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email/nomor HP atau password salah.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan masuk. Coba lagi beberapa saat.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah. Periksa jaringan Anda.';
      default:
        return 'Gagal masuk ($code). Periksa kembali data Anda.';
    }
  }

  String _mapResetError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-not-found':
        return 'Email tidak terdaftar.';
      case 'network-request-failed':
        return 'Koneksi internet bermasalah.';
      default:
        return 'Gagal mengirim reset password ($code).';
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  color: _primaryBlue.withValues(alpha: 0.08),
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
                  color: _primaryBlue.withValues(alpha: 0.06),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 20,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildHeader(),
                        const SizedBox(height: 28),
                        _buildLoginCard(),
                        const SizedBox(height: 20),
                        _buildSignUpRow(),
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

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(
              color: _primaryBlue.withValues(alpha: 0.15),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: _primaryBlue.withValues(alpha: 0.14),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Image.asset(
            'assets/images/logo_iwapi.png',
            width: 88,
            height: 88,
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Selamat Datang',
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Masuk dengan email atau nomor HP Anda',
          textAlign: TextAlign.center,
          style: GoogleFonts.lato(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCard() {
    final isLoading = _isLoading ?? false;
    final obscurePassword = _obscurePassword ?? true;

    return Container(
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
                  border: Border.all(color: const Color(0xFFFECACA)),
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
            _buildFieldLabel('Email atau Nomor HP'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _resolvedEmailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.username],
              enabled: !isLoading,
              decoration: AppTheme.inputDecoration(
                hintText: 'nama@email.com atau 081234567890',
                prefixIcon: Icons.person_outline_rounded,
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Email atau nomor HP wajib diisi';
                if (text.contains('@')) {
                  if (!text.contains('.')) return 'Format email tidak valid';
                } else if (!isValidPhoneNumber(text)) {
                  return 'Format email atau nomor HP tidak valid';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            _buildFieldLabel('Password'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _resolvedPasswordController,
              obscureText: obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.password],
              enabled: !isLoading,
              onFieldSubmitted: (_) => _handleLogin(),
              decoration: AppTheme.inputDecoration(
                hintText: 'Masukkan password',
                prefixIcon: Icons.lock_outline_rounded,
                suffixIcon: IconButton(
                  onPressed: () {
                    setState(() => _obscurePassword = !obscurePassword);
                  },
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: const Color(0xFF64748B),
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
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: isLoading ? null : _showForgotPasswordDialog,
                style: TextButton.styleFrom(
                  foregroundColor: _primaryBlue,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                ),
                child: Text(
                  'Lupa Password?',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: isLoading ? null : _handleLogin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primaryBlue,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: _primaryBlue.withValues(alpha: 0.6),
                  disabledForegroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: isLoading
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Memproses...',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Masuk',
                            style: GoogleFonts.poppins(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.login_rounded, size: 20),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: GoogleFonts.poppins(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF334155),
      ),
    );
  }

  Widget _buildSignUpRow() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Belum punya akun?',
          style: GoogleFonts.lato(
            fontSize: 14.5,
            color: const Color(0xFF64748B),
          ),
        ),
        TextButton(
          onPressed: (_isLoading ?? false)
              ? null
              : () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const RegisterPage(),
                    ),
                  );
                },
          style: TextButton.styleFrom(
            foregroundColor: _primaryBlue,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          ),
          child: Text(
            'Daftar Sekarang',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
