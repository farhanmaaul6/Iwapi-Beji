import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/model.dart';
import 'package:iwapi_beji/components/pengurus_photo.dart';
import 'package:iwapi_beji/components/phone_utils.dart';
import 'package:iwapi_beji/pages/Profile/edit_profile_user_page.dart';
import 'package:iwapi_beji/pages/Tentang_Page/tentang_pageUser.dart';

class ProfilePageUser extends StatefulWidget {
  const ProfilePageUser({super.key});

  @override
  State<ProfilePageUser> createState() => _ProfilePageUserState();
}

class _ProfilePageUserState extends State<ProfilePageUser> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _profileStream(String? uid) {
    if (uid == null || uid.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('user_profiles')
        .doc(uid)
        .snapshots();
  }

  void _openEditProfile(AdminProfile profile, String? fotoUrl) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EditProfileUserPage(
          profile: profile,
          initialFotoUrl: fotoUrl,
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: Color(0xFFFEE2E2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.logout_rounded,
              color: Color(0xFFDC2626),
              size: 26,
            ),
          ),
          title: Text(
            'Keluar dari Akun?',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Anda perlu masuk kembali untuk mengakses aplikasi IWAPI Beji.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              fontSize: 15,
              color: AppTheme.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Keluar',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true) return;
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/loginpage',
      (route) => false,
    );
  }

  AdminProfile _resolveUserProfile(
    Map<String, dynamic>? data,
    User? user,
  ) {
    final rawAuthEmail = user?.email?.trim() ?? '';
    final authEmail = (rawAuthEmail.isNotEmpty &&
            !isSyntheticAuthEmail(rawAuthEmail))
        ? rawAuthEmail
        : '-';
    final displayName = user?.displayName?.trim() ?? '';
    final defaultName = displayName.isNotEmpty ? displayName : 'Anggota IWAPI';

    if (data == null) {
      return AdminProfile(
        nama: defaultName,
        ranting: 'Ranting Beji',
        email: authEmail,
        alamat: 'Beji, Kota Depok, Jawa Barat',
        telepon: '087880624699',
      );
    }

    final parsed = AdminProfile.fromJson(data, fallbackEmail: authEmail);
    final resolvedEmail = isSyntheticAuthEmail(parsed.email) ? '-' : parsed.email;
    final rawNama = data['nama']?.toString().trim() ?? '';
    return AdminProfile(
      nama: rawNama.isNotEmpty ? rawNama : defaultName,
      ranting: parsed.ranting,
      email: resolvedEmail,
      alamat: parsed.alamat,
      telepon: parsed.telepon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final stream = _profileStream(currentUser?.uid);

    return Container(
      color: AppTheme.surfaceBg,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snapshot) {
                final data = snapshot.data?.data();
                final profile = _resolveUserProfile(data, currentUser);
                final fotoUrl = data?['fotoUrl']?.toString().trim() ?? '';

                return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: (currentUser == null || currentUser.uid.isEmpty)
                      ? null
                      : FirebaseFirestore.instance
                          .collection('iwapi')
                          .doc(currentUser.uid)
                          .snapshots(),
                  builder: (context, memberSnap) {
                    final memberFoto =
                        memberSnap.data?.data()?['fotoUrl']?.toString().trim() ??
                            '';
                    final effectiveFoto =
                        fotoUrl.isNotEmpty ? fotoUrl : memberFoto;

                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildProfileHeader(profile, effectiveFoto),
                          const SizedBox(height: 16),
                          _buildInfoCard(profile),
                          const SizedBox(height: 16),
                          _buildMenuCard(profile, effectiveFoto),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(AdminProfile profile, String fotoUrl) {
    const defaultAvatar = CircleAvatar(
      radius: 46,
      backgroundColor: Colors.white,
      backgroundImage: AssetImage('assets/images/logo_iwapi.png'),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primaryBlue, AppTheme.deepBlue],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryBlue.withValues(alpha: 0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Align(
            alignment: Alignment.topRight,
            child: Material(
              color: Colors.white.withValues(alpha: 0.20),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: () => _openEditProfile(profile, fotoUrl),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.edit_outlined,
                        color: Colors.white,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Edit Profil',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipOval(
              child: SizedBox(
                width: 92,
                height: 92,
                child: fotoUrl.trim().isNotEmpty
                    ? PengurusPhotoImage(
                        fotoUrl: fotoUrl,
                        fit: BoxFit.cover,
                        fallback: defaultAvatar,
                      )
                    : defaultAvatar,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            profile.nama,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Anggota • ${profile.ranting}',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(AdminProfile profile) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Informasi Akun',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _buildInfoTile(
            icon: Icons.email_outlined,
            label: 'Email',
            value: profile.email,
          ),
          const Divider(height: 22, color: AppTheme.borderLight),
          _buildInfoTile(
            icon: Icons.location_on_outlined,
            label: 'Alamat',
            value: profile.alamat,
          ),
          const Divider(height: 22, color: AppTheme.borderLight),
          _buildInfoTile(
            icon: Icons.phone_outlined,
            label: 'Telepon',
            value: profile.telepon,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoTile({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppTheme.primaryBlue.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 19, color: AppTheme.primaryBlue),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.lato(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMenuCard(AdminProfile profile, String fotoUrl) {
    return Container(
      decoration: AppTheme.cardDecoration(),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 6,
            ),
            leading: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.manage_accounts_outlined,
                color: AppTheme.primaryBlue,
                size: 20,
              ),
            ),
            title: Text(
              'Edit Profil',
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            subtitle: Text(
              'Perbarui foto, nama, ranting, email, alamat, dan telepon',
              style: GoogleFonts.lato(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.textSecondary,
            ),
            onTap: () => _openEditProfile(profile, fotoUrl),
          ),
          const Divider(
            height: 1,
            indent: 18,
            endIndent: 18,
            color: AppTheme.borderLight,
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 6,
            ),
            leading: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppTheme.primaryBlue.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.info_outline_rounded,
                color: AppTheme.primaryBlue,
                size: 20,
              ),
            ),
            title: Text(
              'Tentang Aplikasi',
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            subtitle: Text(
              'Informasi aplikasi & pengembang',
              style: GoogleFonts.lato(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: AppTheme.textSecondary,
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const TentangPageUser(),
                ),
              );
            },
          ),
          const Divider(
            height: 1,
            indent: 18,
            endIndent: 18,
            color: AppTheme.borderLight,
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 6,
            ),
            leading: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Color(0xFFDC2626),
                size: 20,
              ),
            ),
            title: Text(
              'Keluar',
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFDC2626),
              ),
            ),
            subtitle: Text(
              'Akhiri sesi akun saat ini',
              style: GoogleFonts.lato(
                fontSize: 12.5,
                color: AppTheme.textSecondary,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFFDC2626),
            ),
            onTap: _confirmLogout,
          ),
        ],
      ),
    );
  }
}
