import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';

/// Shared IWAPI information view (history, vision, mission) for Admin and User.
class IwapiInfoView extends StatelessWidget {
  const IwapiInfoView({super.key});

  static const List<String> _missions = [
    'Mendukung pengembangan potensi perempuan dalam dunia bisnis.',
    'Memberikan pemahaman dan keterampilan kepada perempuan untuk berwirausaha.',
    'Membangun jaringan kerjasama dan kolaborasi antar perempuan pengusaha.',
    'Mewujudkan kesetaraan gender dan keadilan sosial dalam dunia bisnis.',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surfaceBg,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeaderBanner(),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    icon: Icons.history_edu_rounded,
                    title: 'Sejarah Singkat',
                    child: Text(
                      'IWAPI (Ikatan Wanita Pengusaha Indonesia) didirikan pada tanggal 16 Juni 1984. Organisasi ini bertujuan untuk mendukung, mengembangkan, dan memberdayakan perempuan dalam dunia bisnis di Indonesia. IWAPI menjadi wadah bagi perempuan pengusaha Indonesia untuk saling berbagi pengetahuan, pengalaman, dan mendapatkan dukungan dalam mengembangkan bisnis mereka. Sejak berdirinya, IWAPI telah aktif mengadakan berbagai kegiatan dan program untuk memajukan perempuan di bidang bisnis.',
                      textAlign: TextAlign.justify,
                      style: GoogleFonts.lato(
                        fontSize: 15,
                        height: 1.6,
                        color: const Color(0xFF334155),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    icon: Icons.visibility_outlined,
                    title: 'Visi',
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryBlue.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.primaryBlue.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        'Menjadi organisasi yang memperkuat posisi perempuan sebagai agen perubahan ekonomi di Indonesia.',
                        style: GoogleFonts.lato(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          height: 1.5,
                          color: AppTheme.deepBlue,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    icon: Icons.flag_outlined,
                    title: 'Misi',
                    child: Column(
                      children: List.generate(_missions.length, (index) {
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: index == _missions.length - 1 ? 0 : 12,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryBlue
                                      .withValues(alpha: 0.12),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${index + 1}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.primaryBlue,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _missions[index],
                                  style: GoogleFonts.lato(
                                    fontSize: 15,
                                    height: 1.5,
                                    color: const Color(0xFF334155),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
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

  Widget _buildHeaderBanner() {
    return Container(
      padding: const EdgeInsets.all(20),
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
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Image.asset(
              'assets/images/logo_iwapi.png',
              width: 48,
              height: 48,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tentang IWAPI',
                  style: GoogleFonts.poppins(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ikatan Wanita Pengusaha Indonesia • Sejak 1984',
                  style: GoogleFonts.lato(
                    fontSize: 13.5,
                    color: Colors.white.withValues(alpha: 0.90),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: AppTheme.primaryBlue),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
