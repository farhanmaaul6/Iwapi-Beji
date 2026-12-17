import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/kas_model.dart';
import 'package:iwapi_beji/components/pengurus_photo.dart';
import 'package:iwapi_beji/components/phone_utils.dart';
import 'package:iwapi_beji/pages/Dashboard/konfirmasi_kas_page.dart';

/// User-specific dashboard showing personal kas status, payment instructions,
/// proof confirmation launcher, and payment history.
class DashboardPageUser extends StatefulWidget {
  const DashboardPageUser({super.key});

  @override
  State<DashboardPageUser> createState() => _DashboardPageUserState();
}

class _DashboardPageUserState extends State<DashboardPageUser> {
  KasPeriod? _selectedPeriode;

  KasPeriod get _activePeriode => _selectedPeriode ??= KasPeriod.current();

  void _openKonfirmasiForm({
    required User user,
    required Map<String, dynamic>? profileData,
    required KasSettings settings,
    KasPayment? existingForMonth,
    KasPeriod? overridePeriode,
  }) {
    final nama = (profileData?['nama']?.toString().trim() ?? '').isNotEmpty
        ? profileData!['nama'].toString().trim()
        : (user.displayName?.trim().isNotEmpty ?? false)
            ? user.displayName!.trim()
            : 'Anggota IWAPI';
    final telepon = profileData?['telepon']?.toString().trim() ?? '';
    final rawEmail = profileData?['email']?.toString().trim() ?? '';
    final cleanEmail =
        (rawEmail.isNotEmpty && !isSyntheticAuthEmail(rawEmail))
            ? rawEmail
            : '';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => KonfirmasiKasPage(
          uid: user.uid,
          userNama: nama,
          userTelepon: telepon,
          userEmail: cleanEmail,
          periode: overridePeriode ?? _activePeriode,
          defaultNominal: settings.nominalBulanan,
          previousPayment: existingForMonth,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return Center(
        child: Text(
          'Sesi login tidak ditemukan.',
          style: GoogleFonts.lato(color: AppTheme.textSecondary),
        ),
      );
    }

    return Container(
      color: AppTheme.surfaceBg,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: StreamBuilder<KasSettings>(
              stream: KasRepository.watchSettings(),
              builder: (context, settingsSnap) {
                final settings = settingsSnap.data ?? KasSettings.defaults;
                return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('user_profiles')
                      .doc(currentUser.uid)
                      .snapshots(),
                  builder: (context, profileSnap) {
                    final profileData = profileSnap.data?.data();
                    final displayName =
                        (profileData?['nama']?.toString().trim() ?? '')
                                .isNotEmpty
                            ? profileData!['nama'].toString().trim()
                            : (currentUser.displayName?.trim().isNotEmpty ??
                                    false)
                                ? currentUser.displayName!.trim()
                                : 'Anggota IWAPI';

                    return StreamBuilder<List<KasPayment>>(
                      stream:
                          KasRepository.watchPaymentsForUser(currentUser.uid),
                      builder: (context, paymentsSnap) {
                        final payments =
                            paymentsSnap.data ?? const <KasPayment>[];
                        final selectedKey = _activePeriode.key;
                        KasPayment? currentMonthPayment;
                        for (final p in payments) {
                          if (p.periode == selectedKey) {
                            currentMonthPayment = p;
                            break;
                          }
                        }

                        final approvedList = payments
                            .where((p) => p.status == KasStatus.approved)
                            .toList();
                        final totalPaidAmount = approvedList.fold<int>(
                          0,
                          (total, p) => total + p.nominal,
                        );
                        final pendingCount = payments
                            .where((p) => p.status == KasStatus.pending)
                            .length;
                        final currentReal = KasPeriod.current();
                        final endTrack =
                            _activePeriode.compareTo(currentReal) > 0
                                ? _activePeriode
                                : currentReal;
                        final manualUnpaidMonths = parsePeriodKeyList(
                          profileData?['manualUnpaidMonths'],
                        );
                        final excludedKasMonths = parsePeriodKeyList(
                          profileData?['excludedKasMonths'],
                        );
                        final monthlyEntries = buildMonthlyKasEntries(
                          startPeriod: settings.effectiveStartPeriod,
                          endPeriod: endTrack,
                          userPayments: payments,
                          manualUnpaidMonths: manualUnpaidMonths,
                          excludedKasMonths: excludedKasMonths,
                        );
                        final unpaidEntries = monthlyEntries
                            .where((e) => e.needsPayment)
                            .toList();

                        return SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildHeroCard(
                                user: currentUser,
                                profileData: profileData,
                                displayName: displayName,
                                settings: settings,
                                currentPayment: currentMonthPayment,
                              ),
                              if (unpaidEntries.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildReminderBannerCard(
                                  user: currentUser,
                                  profileData: profileData,
                                  settings: settings,
                                  unpaidEntries: unpaidEntries,
                                ),
                              ],
                              const SizedBox(height: 16),
                              _buildSummaryRow(
                                approvedMonths: approvedList.length,
                                totalPaidAmount: totalPaidAmount,
                                pendingCount: pendingCount,
                              ),
                              const SizedBox(height: 16),
                              _buildMultiMonthStatusCard(
                                user: currentUser,
                                profileData: profileData,
                                settings: settings,
                                monthlyEntries: monthlyEntries,
                                unpaidEntries: unpaidEntries,
                              ),
                              const SizedBox(height: 16),
                              _buildPaymentInfoCard(settings),
                              const SizedBox(height: 18),
                              Text(
                                'Riwayat Pembayaran Kas Saya',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (paymentsSnap.connectionState ==
                                      ConnectionState.waiting &&
                                  payments.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                )
                              else if (payments.isEmpty)
                                _buildEmptyHistory(
                                  onPayPressed: () => _openKonfirmasiForm(
                                    user: currentUser,
                                    profileData: profileData,
                                    settings: settings,
                                  ),
                                )
                              else
                                ...payments.map(_buildHistoryCard),
                            ],
                          ),
                        );
                      },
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

  Widget _buildReminderBannerCard({
    required User user,
    required Map<String, dynamic>? profileData,
    required KasSettings settings,
    required List<MonthlyKasEntry> unpaidEntries,
  }) {
    final sortedAsc = List<MonthlyKasEntry>.from(unpaidEntries)
      ..sort((a, b) => a.periode.compareTo(b.periode));
    final totalBill = sortedAsc.length * settings.nominalBulanan;
    final oldestEntry = sortedAsc.first;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD97706).withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Image.asset(
                  'assets/images/logo_iwapi.png',
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengingat Kas IWAPI Beji',
                      style: GoogleFonts.poppins(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF92400E),
                      ),
                    ),
                    Text(
                      '${sortedAsc.length} bulan belum lunas • Total ${formatRupiah(totalBill)}',
                      style: GoogleFonts.lato(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFDC2626),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'Jatuh Tempo',
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: sortedAsc
                .map(
                  (entry) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFCD34D)),
                    ),
                    child: Text(
                      entry.periode.label,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF92400E),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _openKonfirmasiForm(
                user: user,
                profileData: profileData,
                settings: settings,
                existingForMonth: oldestEntry.payment,
                overridePeriode: oldestEntry.periode,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.upload_file_rounded, size: 17),
              label: Text(
                'Bayar & Kirim Bukti (${oldestEntry.periode.shortLabel})',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard({
    required User user,
    required Map<String, dynamic>? profileData,
    required String displayName,
    required KasSettings settings,
    required KasPayment? currentPayment,
  }) {
    final status = currentPayment?.status ?? KasStatus.unpaid;
    final canSubmit =
        status == KasStatus.unpaid || status == KasStatus.rejected;

    String statusTitle;
    String statusSubtitle;
    switch (status) {
      case KasStatus.approved:
        statusTitle = 'Kas ${_activePeriode.label} Lunas';
        statusSubtitle =
            'Pembayaran ${formatRupiah(currentPayment?.nominal ?? settings.nominalBulanan)} sudah di-ACC Admin.';
        break;
      case KasStatus.pending:
        statusTitle = 'Menunggu Verifikasi Admin';
        statusSubtitle =
            'Bukti pembayaran ${formatRupiah(currentPayment?.nominal ?? settings.nominalBulanan)} telah dikirim.';
        break;
      case KasStatus.rejected:
        statusTitle = 'Pembayaran Perlu Diperbaiki';
        final reason = currentPayment?.catatanAdmin ?? '';
        statusSubtitle = reason.isNotEmpty
            ? 'Catatan Admin: $reason'
            : 'Bukti ditolak Admin. Silakan kirim ulang bukti pembayaran.';
        break;
      case KasStatus.unpaid:
        statusTitle = 'Belum Bayar Kas ${_activePeriode.label}';
        statusSubtitle =
            'Tagihan bulan ini ${formatRupiah(settings.nominalBulanan)}. Lakukan pembayaran lalu kirim bukti.';
        break;
    }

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 13.5,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Dashboard Anggota',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: () => setState(
                        () => _selectedPeriode = _activePeriode.shift(-1),
                      ),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 26,
                        minHeight: 28,
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 115),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _activePeriode.label,
                          maxLines: 1,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => setState(
                        () => _selectedPeriode = _activePeriode.shift(1),
                      ),
                      icon: const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 26,
                        minHeight: 28,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Halo, $displayName',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    KasStatusChip(status: status),
                    const Spacer(),
                    Text(
                      formatRupiah(
                        currentPayment?.nominal ?? settings.nominalBulanan,
                      ),
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  statusTitle,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  statusSubtitle,
                  style: GoogleFonts.lato(
                    fontSize: 13.5,
                    height: 1.4,
                    color: AppTheme.textSecondary,
                  ),
                ),
                if (canSubmit) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => _openKonfirmasiForm(
                        user: user,
                        profileData: profileData,
                        settings: settings,
                        existingForMonth: currentPayment,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.upload_file_rounded, size: 18),
                      label: Text(
                        status == KasStatus.rejected
                            ? 'Kirim Ulang Bukti Pembayaran'
                            : 'Konfirmasi & Kirim Bukti Kas',
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ] else if (currentPayment != null &&
                    currentPayment.buktiUrl.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => showKasProofDialog(
                        context,
                        title: 'Bukti Kas ${_activePeriode.label}',
                        subtitle: currentPayment.metodePembayaran,
                        buktiUrl: currentPayment.buktiUrl,
                      ),
                      icon: const Icon(Icons.receipt_long_rounded, size: 17),
                      label: Text(
                        'Lihat Bukti Terkirim',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow({
    required int approvedMonths,
    required int totalPaidAmount,
    required int pendingCount,
  }) {
    return Row(
      children: [
        Expanded(
          child: _SummaryMetricCard(
            icon: Icons.check_circle_outline_rounded,
            color: const Color(0xFF16A34A),
            label: 'Bulan Lunas',
            value: '$approvedMonths Bulan',
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryMetricCard(
            icon: Icons.savings_outlined,
            color: AppTheme.primaryBlue,
            label: 'Total Kas ACC',
            value: formatRupiah(totalPaidAmount),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _SummaryMetricCard(
            icon: Icons.hourglass_bottom_rounded,
            color: const Color(0xFFD97706),
            label: 'Verifikasi',
            value: '$pendingCount Menunggu',
          ),
        ),
      ],
    );
  }

  Widget _buildMultiMonthStatusCard({
    required User user,
    required Map<String, dynamic>? profileData,
    required KasSettings settings,
    required List<MonthlyKasEntry> monthlyEntries,
    required List<MonthlyKasEntry> unpaidEntries,
  }) {
    final hasUnpaid = unpaidEntries.isNotEmpty;
    final totalArrears = unpaidEntries.length * settings.nominalBulanan;
    final oldestUnpaid = hasUnpaid ? unpaidEntries.last : null;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration(
        borderColor: hasUnpaid
            ? const Color(0xFFDC2626).withValues(alpha: 0.28)
            : const Color(0xFF16A34A).withValues(alpha: 0.25),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (hasUnpaid
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF16A34A))
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  hasUnpaid
                      ? Icons.warning_amber_rounded
                      : Icons.verified_outlined,
                  size: 19,
                  color: hasUnpaid
                      ? const Color(0xFFDC2626)
                      : const Color(0xFF16A34A),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Status Kas Per Bulan',
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Text(
                      hasUnpaid
                          ? '${unpaidEntries.length} bulan belum bayar (${formatRupiah(totalArrears)})'
                          : 'Semua bulan tercatat sudah lunas / diproses',
                      style: GoogleFonts.lato(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: hasUnpaid
                            ? const Color(0xFFB91C1C)
                            : const Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
              if (oldestUnpaid != null)
                TextButton(
                  onPressed: () => _openKonfirmasiForm(
                    user: user,
                    profileData: profileData,
                    settings: settings,
                    existingForMonth: oldestUnpaid.payment,
                    overridePeriode: oldestUnpaid.periode,
                  ),
                  child: Text(
                    'Bayar ${oldestUnpaid.periode.shortLabel}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          if (unpaidEntries.length > 1) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                'Tunggakan belum bayar: ${unpaidEntries.reversed.map((e) => e.periode.shortLabel).join(', ')}',
                style: GoogleFonts.lato(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          ...monthlyEntries.map((entry) {
            final isSelected = entry.periode == _activePeriode;
            return InkWell(
              onTap: () => setState(() => _selectedPeriode = entry.periode),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.primaryBlue.withValues(alpha: 0.06)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.primaryBlue.withValues(alpha: 0.35)
                        : AppTheme.borderLight,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.periode.label,
                            style: GoogleFonts.poppins(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          Text(
                            formatRupiah(
                              entry.payment?.nominal ?? settings.nominalBulanan,
                            ),
                            style: GoogleFonts.lato(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    KasStatusChip(status: entry.status),
                    if (entry.needsPayment) ...[
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 32,
                        child: ElevatedButton(
                          onPressed: () => _openKonfirmasiForm(
                            user: user,
                            profileData: profileData,
                            settings: settings,
                            existingForMonth: entry.payment,
                            overridePeriode: entry.periode,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            entry.status == KasStatus.rejected
                                ? 'Ulang'
                                : 'Bayar',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPaymentInfoCard(KasSettings settings) {
    return Container(
      padding: const EdgeInsets.all(16),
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
                child: const Icon(
                  Icons.account_balance_outlined,
                  size: 19,
                  color: AppTheme.primaryBlue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Informasi Pembayaran Kas',
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Text(
                formatRupiah(settings.nominalBulanan),
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primaryBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _infoRow('Metode / Bank', settings.namaBank),
          const SizedBox(height: 6),
          _infoRow('No. Rekening', settings.nomorRekening),
          const SizedBox(height: 6),
          _infoRow('Atas Nama', settings.atasNama),
          if (settings.catatan.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Text(
                settings.catatan,
                style: GoogleFonts.lato(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: GoogleFonts.lato(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyHistory({required VoidCallback onPayPressed}) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              size: 28,
              color: AppTheme.primaryBlue,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Belum ada riwayat pembayaran kas',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Kirim bukti pembayaran kas Anda untuk diverifikasi dan di-ACC oleh Admin.',
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onPayPressed,
            icon: const Icon(Icons.upload_rounded, size: 18),
            label: Text(
              'Kirim Bukti Sekarang',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(KasPayment item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: AppTheme.cardDecoration(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.buktiUrl.isNotEmpty)
              GestureDetector(
                onTap: () => showKasProofDialog(
                  context,
                  title: 'Bukti Kas ${item.periodeLabel}',
                  subtitle: '${item.metodePembayaran} • ${item.tanggalBayar}',
                  buktiUrl: item.buktiUrl,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 54,
                    height: 54,
                    child: PengurusPhotoImage(
                      fotoUrl: item.buktiUrl,
                      fit: BoxFit.cover,
                      fallback: _proofPlaceholder(),
                    ),
                  ),
                ),
              )
            else
              _proofPlaceholder(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.periodeLabel,
                          style: GoogleFonts.poppins(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        formatRupiah(item.nominal),
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.metodePembayaran} • ${item.tanggalBayar}',
                    style: GoogleFonts.lato(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  KasStatusChip(status: item.status),
                  if (item.catatanAdmin.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Catatan Admin: ${item.catatanAdmin}',
                      style: GoogleFonts.lato(
                        fontSize: 12.5,
                        color: item.status == KasStatus.rejected
                            ? const Color(0xFFB91C1C)
                            : AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _proofPlaceholder() {
    return Container(
      width: 54,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.primaryBlue.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.receipt_long_rounded,
        color: AppTheme.primaryBlue,
        size: 24,
      ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.lato(
              fontSize: 11.5,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
