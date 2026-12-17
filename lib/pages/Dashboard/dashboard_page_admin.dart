import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/kas_model.dart';
import 'package:iwapi_beji/components/kas_pdf.dart';
import 'package:iwapi_beji/components/kas_reminder_sheet.dart';
import 'package:iwapi_beji/components/pengurus_photo.dart';
import 'package:iwapi_beji/components/phone_utils.dart';
import 'package:url_launcher/url_launcher.dart';

enum _AdminKasFilter { pending, paid, unpaid, all }

/// Admin-specific dashboard for monitoring total members, monthly kas collection,
/// user paid/unpaid breakdown, and verifying/ACC-ing submitted payment proofs.
class DashboardPageAdmin extends StatefulWidget {
  const DashboardPageAdmin({super.key});

  @override
  State<DashboardPageAdmin> createState() => _DashboardPageAdminState();
}

class _DashboardPageAdminState extends State<DashboardPageAdmin> {
  KasPeriod? _selectedPeriode;
  _AdminKasFilter? _filter;
  TextEditingController? _searchController;
  String? _searchQuery;
  bool? _isExportingPdf = false;

  KasPeriod get _activePeriode => _selectedPeriode ??= KasPeriod.current();
  _AdminKasFilter get _activeFilter => _filter ??= _AdminKasFilter.pending;
  TextEditingController get _resolvedSearchController =>
      _searchController ??= TextEditingController();
  String get _resolvedQuery => _searchQuery ??= '';
  bool get _resolvedExportingPdf => _isExportingPdf ?? false;

  @override
  void dispose() {
    _searchController?.dispose();
    super.dispose();
  }

  Future<void> _showEditKasSettingsDialog(KasSettings current) async {
    final formKey = GlobalKey<FormState>();
    final nominalCtrl =
        TextEditingController(text: current.nominalBulanan.toString());
    final bankCtrl = TextEditingController(text: current.namaBank);
    final rekCtrl = TextEditingController(text: current.nomorRekening);
    final atasNamaCtrl = TextEditingController(text: current.atasNama);
    final catatanCtrl = TextEditingController(text: current.catatan);
    var startPeriod = current.effectiveStartPeriod;
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Atur Info & Nominal Kas',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nominalCtrl,
                        enabled: !isSaving,
                        keyboardType: TextInputType.number,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Nominal Kas / Bulan (Rp)',
                          hintText: '25000',
                          prefixIcon: Icons.payments_outlined,
                        ),
                        validator: (v) {
                          final n = int.tryParse(
                                (v ?? '').replaceAll(RegExp(r'[^0-9]'), ''),
                              ) ??
                              0;
                          if (n <= 0) return 'Nominal harus > 0';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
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
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Mulai Tagihan Kas',
                                    style: GoogleFonts.lato(
                                      fontSize: 11.5,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                  Text(
                                    startPeriod.label,
                                    style: GoogleFonts.poppins(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: isSaving
                                  ? null
                                  : () => setDialogState(
                                        () => startPeriod =
                                            startPeriod.shift(-1),
                                      ),
                              icon: const Icon(Icons.chevron_left_rounded),
                              visualDensity: VisualDensity.compact,
                            ),
                            IconButton(
                              onPressed: isSaving
                                  ? null
                                  : () => setDialogState(
                                        () => startPeriod =
                                            startPeriod.shift(1),
                                      ),
                              icon: const Icon(Icons.chevron_right_rounded),
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankCtrl,
                        enabled: !isSaving,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Bank / E-Wallet',
                          hintText: 'Contoh: BCA / Mandiri / DANA',
                          prefixIcon: Icons.account_balance_outlined,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: rekCtrl,
                        enabled: !isSaving,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Nomor Rekening / Tujuan',
                          hintText: 'Contoh: 1234567890',
                          prefixIcon: Icons.credit_card_rounded,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: atasNamaCtrl,
                        enabled: !isSaving,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Atas Nama',
                          hintText: 'Contoh: Bendahara IWAPI Beji',
                          prefixIcon: Icons.person_outline_rounded,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: catatanCtrl,
                        enabled: !isSaving,
                        maxLines: 2,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Catatan untuk Anggota',
                          hintText: 'Instruksi singkat pembayaran kas',
                          prefixIcon: Icons.notes_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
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
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          try {
                            final nominal = int.parse(
                              nominalCtrl.text.replaceAll(
                                RegExp(r'[^0-9]'),
                                '',
                              ),
                            );
                            await KasRepository.saveSettings(
                              KasSettings(
                                nominalBulanan: nominal,
                                namaBank: bankCtrl.text.trim(),
                                nomorRekening: rekCtrl.text.trim(),
                                atasNama: atasNamaCtrl.text.trim(),
                                catatan: catatanCtrl.text.trim(),
                                periodeMulai: startPeriod.key,
                              ),
                            );
                            if (!dialogContext.mounted) return;
                            Navigator.of(dialogContext).pop();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Pengaturan kas berhasil diperbarui.',
                                ),
                                backgroundColor: Color(0xFF16A34A),
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal menyimpan: $e'),
                                backgroundColor: const Color(0xFFDC2626),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isSaving ? 'Menyimpan...' : 'Simpan',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    nominalCtrl.dispose();
    bankCtrl.dispose();
    rekCtrl.dispose();
    atasNamaCtrl.dispose();
    catatanCtrl.dispose();
  }

  Future<void> _handleVerifyPayment(
    KasPayment payment, {
    required bool approve,
  }) async {
    String catatanAdmin = '';
    if (!approve) {
      final reasonCtrl = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Tolak Bukti Pembayaran?',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Berikan alasan penolakan agar ${payment.userNama} dapat mengirim ulang bukti yang sesuai.',
                  style: GoogleFonts.lato(
                    fontSize: 13.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  maxLines: 2,
                  decoration: AppTheme.inputDecoration(
                    hintText: 'Contoh: Foto bukti buram / nominal belum sesuai',
                    prefixIcon: Icons.comment_outlined,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(
                  'Batal',
                  style: GoogleFonts.poppins(color: AppTheme.textSecondary),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Tolak Bukti',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );
        },
      );
      catatanAdmin = reasonCtrl.text.trim();
      reasonCtrl.dispose();
      if (confirmed != true) return;
    }

    try {
      final adminEmail = FirebaseAuth.instance.currentUser?.email ?? 'Admin';
      await KasRepository.verifyPayment(
        paymentId: payment.id,
        approve: approve,
        adminIdentifier: adminEmail,
        catatanAdmin: approve && catatanAdmin.isEmpty
            ? 'Pembayaran diverifikasi & diterima Admin'
            : catatanAdmin,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'Kas ${payment.userNama} (${payment.periodeLabel}) berhasil di-ACC.'
                : 'Bukti kas ${payment.userNama} ditolak.',
          ),
          backgroundColor: approve
              ? const Color(0xFF16A34A)
              : const Color(0xFFD97706),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memverifikasi pembayaran: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _showEditKasMasukDialog({
    required int userCollected,
    required KasPeriodAdjustment currentAdjustment,
  }) async {
    final formKey = GlobalKey<FormState>();
    final totalSaatIni = userCollected + currentAdjustment.nominalKoreksi;
    final totalTargetCtrl = TextEditingController(
      text: (totalSaatIni < 0 ? 0 : totalSaatIni).toString(),
    );
    final catatanCtrl = TextEditingController(text: currentAdjustment.catatan);
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Edit Kas Masuk (${_activePeriode.label})',
                style: GoogleFonts.poppins(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Text(
                          'Kas dari pembayaran user (ACC): ${formatRupiah(userCollected)}',
                          style: GoogleFonts.lato(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: totalTargetCtrl,
                        enabled: !isSaving,
                        keyboardType: TextInputType.number,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Total Kas Masuk Periode Ini (Rp)',
                          hintText: 'Contoh: 150000',
                          prefixIcon: Icons.savings_outlined,
                        ),
                        validator: (v) {
                          final raw =
                              (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                          if (raw.isEmpty || int.tryParse(raw) == null) {
                            return 'Masukkan angka yang valid';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: catatanCtrl,
                        enabled: !isSaving,
                        maxLines: 2,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Catatan Penyesuaian (Opsional)',
                          hintText: 'Contoh: Saldo kas tambahan / koreksi',
                          prefixIcon: Icons.notes_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(color: AppTheme.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          try {
                            final targetTotal = int.parse(
                              totalTargetCtrl.text.replaceAll(
                                RegExp(r'[^0-9]'),
                                '',
                              ),
                            );
                            final koreksi = targetTotal - userCollected;
                            final adminEmail =
                                FirebaseAuth.instance.currentUser?.email ??
                                    'Admin';
                            await KasRepository.savePeriodAdjustment(
                              periodeKey: _activePeriode.key,
                              nominalKoreksi: koreksi,
                              catatan: catatanCtrl.text.trim(),
                              adminIdentifier: adminEmail,
                            );
                            if (!dialogContext.mounted) return;
                            Navigator.of(dialogContext).pop();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Kas masuk ${_activePeriode.label} diperbarui menjadi ${formatRupiah(targetTotal)}.',
                                ),
                                backgroundColor: const Color(0xFF16A34A),
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal mengubah kas masuk: $e'),
                                backgroundColor: const Color(0xFFDC2626),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isSaving ? 'Menyimpan...' : 'Simpan Kas',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    totalTargetCtrl.dispose();
    catatanCtrl.dispose();
  }

  Future<void> _showEditPaymentDialog(KasPayment payment) async {
    final formKey = GlobalKey<FormState>();
    final nominalCtrl = TextEditingController(text: payment.nominal.toString());
    final metodeCtrl = TextEditingController(text: payment.metodePembayaran);
    final tanggalCtrl = TextEditingController(text: payment.tanggalBayar);
    final catatanCtrl = TextEditingController(text: payment.catatanAdmin);
    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Edit Kas • ${payment.userNama}',
                style: GoogleFonts.poppins(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nominalCtrl,
                        enabled: !isSaving,
                        keyboardType: TextInputType.number,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Nominal Kas Masuk (Rp)',
                          hintText: '25000',
                          prefixIcon: Icons.payments_outlined,
                        ),
                        validator: (v) {
                          final n = int.tryParse(
                                (v ?? '').replaceAll(RegExp(r'[^0-9]'), ''),
                              ) ??
                              0;
                          if (n <= 0) return 'Nominal harus > 0';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: metodeCtrl,
                        enabled: !isSaving,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Metode Pembayaran',
                          hintText: 'Transfer Bank / Tunai',
                          prefixIcon: Icons.account_balance_wallet_outlined,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: tanggalCtrl,
                        enabled: !isSaving,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Tanggal Bayar',
                          hintText: 'DD/MM/YYYY',
                          prefixIcon: Icons.event_available_outlined,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: catatanCtrl,
                        enabled: !isSaving,
                        maxLines: 2,
                        decoration: AppTheme.inputDecoration(
                          labelText: 'Catatan Admin',
                          hintText: 'Catatan verifikasi',
                          prefixIcon: Icons.notes_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(color: AppTheme.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          try {
                            final nominal = int.parse(
                              nominalCtrl.text.replaceAll(
                                RegExp(r'[^0-9]'),
                                '',
                              ),
                            );
                            final adminEmail =
                                FirebaseAuth.instance.currentUser?.email ??
                                    'Admin';
                            await KasRepository.updatePaymentEntry(
                              paymentId: payment.id,
                              nominal: nominal,
                              metodePembayaran: metodeCtrl.text,
                              tanggalBayar: tanggalCtrl.text,
                              catatanAdmin: catatanCtrl.text,
                              adminIdentifier: adminEmail,
                            );
                            if (!dialogContext.mounted) return;
                            Navigator.of(dialogContext).pop();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Data kas ${payment.userNama} berhasil diperbarui.',
                                ),
                                backgroundColor: const Color(0xFF16A34A),
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal mengedit kas: $e'),
                                backgroundColor: const Color(0xFFDC2626),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isSaving ? 'Menyimpan...' : 'Simpan',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    nominalCtrl.dispose();
    metodeCtrl.dispose();
    tanggalCtrl.dispose();
    catatanCtrl.dispose();
  }

  Future<void> _handleMarkUnpaid(AppUserAccount user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Tandai Belum Bayar?',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Status kas ${_activePeriode.label} untuk "${user.nama}" akan dikembalikan menjadi Belum Bayar.',
            style: GoogleFonts.lato(
              fontSize: 14,
              color: AppTheme.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(color: AppTheme.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Tandai Belum Bayar',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;

    try {
      await KasRepository.markUnpaid(uid: user.uid, periode: _activePeriode);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${user.nama} ditandai Belum Bayar untuk ${_activePeriode.label}.',
          ),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengubah status: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _showResetKasDialog() async {
    bool isResetting = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> runReset(KasPeriod? onlyPeriode) async {
              setDialogState(() => isResetting = true);
              try {
                final count =
                    await KasRepository.resetKasData(onlyPeriode: onlyPeriode);
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      onlyPeriode != null
                          ? 'Data kas ${onlyPeriode.label} direset ($count catatan). Status user kembali Belum Bayar.'
                          : 'Seluruh data kas semua periode direset ($count catatan). Semua user kembali Belum Bayar.',
                    ),
                    backgroundColor: const Color(0xFF16A34A),
                  ),
                );
              } catch (e) {
                setDialogState(() => isResetting = false);
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text('Gagal mereset data kas: $e'),
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                );
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Reset Data Kas & Status User',
                style: GoogleFonts.poppins(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: Text(
                'Reset akan mengosongkan daftar Sudah Bayar dan mengembalikan status pembayaran Semua User ke Belum Bayar.',
                style: GoogleFonts.lato(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isResetting
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(color: AppTheme.textSecondary),
                  ),
                ),
                OutlinedButton(
                  onPressed:
                      isResetting ? null : () => runReset(_activePeriode),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFD97706),
                    side: const BorderSide(color: Color(0xFFFCD34D)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Reset ${_activePeriode.shortLabel}',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: isResetting ? null : () => runReset(null),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    isResetting ? 'Mereset...' : 'Reset Semua',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _handleMarkPaidManually(
    AppUserAccount user,
    KasSettings settings,
  ) async {
    final nominalCtrl =
        TextEditingController(text: settings.nominalBulanan.toString());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: Text(
            'Tandai Sudah Bayar?',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Catat kas ${_activePeriode.label} atas nama "${user.nama}" sebagai Sudah Bayar / Lunas (ACC).',
                style: GoogleFonts.lato(
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nominalCtrl,
                keyboardType: TextInputType.number,
                decoration: AppTheme.inputDecoration(
                  labelText: 'Nominal Dibayar (Rp)',
                  hintText: '25000',
                  prefixIcon: Icons.payments_outlined,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Batal',
                style: GoogleFonts.poppins(color: AppTheme.textSecondary),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF16A34A),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Tandai Sudah Bayar',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
    final parsedNominal = int.tryParse(
          nominalCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        settings.nominalBulanan;
    nominalCtrl.dispose();
    if (confirmed != true) return;

    try {
      final adminEmail = FirebaseAuth.instance.currentUser?.email ?? 'Admin';
      await KasRepository.markPaidManually(
        user: user,
        periode: _activePeriode,
        nominal: parsedNominal > 0 ? parsedNominal : settings.nominalBulanan,
        adminIdentifier: adminEmail,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${user.nama} ditandai Sudah Bayar untuk ${_activePeriode.label}.',
          ),
          backgroundColor: const Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mencatat pembayaran: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _launchWhatsAppMessage(String rawPhone, String text) async {
    final webUri = buildWhatsAppUri(rawPhone, text: text);
    final schemeUri = buildWhatsAppSchemeUri(rawPhone, text: text);
    if (webUri == null || schemeUri == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nomor WhatsApp anggota tidak valid.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }
    try {
      final candidates = kIsWeb ? <Uri>[webUri] : <Uri>[schemeUri, webUri];
      bool launched = false;
      for (final uri in candidates) {
        launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (launched) break;
      }
      if (!launched) {
        await launchUrl(webUri, mode: LaunchMode.platformDefault);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuka WhatsApp: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _openWhatsAppReminder(
    _AdminUserKasRow row,
    KasSettings settings,
  ) async {
    final user = row.user;
    if (!isValidPhoneNumber(user.telepon)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nomor WhatsApp anggota tidak valid.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    await showKasReminderModal(
      context: context,
      user: user,
      activePeriode: _activePeriode,
      unpaidPeriods: row.unpaidPeriods,
      settings: settings,
      onSendWhatsApp: (formattedMessage) =>
          _launchWhatsAppMessage(user.telepon, formattedMessage),
    );
  }

  Future<void> _handleExportKasPdf({
    required KasSettings settings,
    required int totalUsers,
    required int paidCount,
    required int pendingCount,
    required int unpaidCount,
    required int collectedPeriod,
    required KasPeriodAdjustment adjustment,
    required List<_AdminUserKasRow> allEntries,
  }) async {
    if (_resolvedExportingPdf) return;
    setState(() => _isExportingPdf = true);
    try {
      final rows = allEntries.map((row) {
        final payment = row.payment;
        final nominalText = payment != null
            ? formatRupiah(payment.nominal)
            : formatRupiah(settings.nominalBulanan);
        final metodeTgl = payment != null
            ? '${payment.metodePembayaran} (${payment.tanggalBayar})'
            : '-';
        final tunggakanText = row.unpaidPeriods.isEmpty
            ? 'Tidak ada'
            : row.unpaidPeriods.reversed.map((p) => p.shortLabel).join(', ');
        return KasPdfRow(
          nama: row.user.nama,
          telepon: row.user.telepon,
          statusLabel: row.status.label,
          nominalLabel: nominalText,
          metodeTanggal: metodeTgl,
          tunggakanLabel: tunggakanText,
        );
      }).toList();

      await exportKasMonitoringPdf(
        periode: _activePeriode,
        settings: settings,
        totalUsers: totalUsers,
        paidCount: paidCount,
        pendingCount: pendingCount,
        unpaidCount: unpaidCount,
        collectedPeriod: collectedPeriod,
        adjustment: adjustment,
        rows: rows,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor PDF kas: $e'),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  Future<void> _showManageUserKasMonthsDialog(
    _AdminUserKasRow row,
    KasSettings settings,
  ) async {
    final user = row.user;
    int selectedYear = _activePeriode.year;
    final paymentByKey = <String, KasPayment>{
      for (final p in row.allUserPayments)
        if (p.periode.isNotEmpty) p.periode: p,
    };

    // Track per-month desired state: 'unpaid', 'paid', or 'excluded'.
    final desiredStates = <String, String>{};
    final trackedStart = settings.effectiveStartPeriod;
    final currentReal = KasPeriod.current();

    String initialStateForKey(String key) {
      if (desiredStates.containsKey(key)) return desiredStates[key]!;
      final p = paymentByKey[key];
      if (p != null && (p.status == KasStatus.approved || p.status == KasStatus.pending)) {
        return 'paid';
      }
      if (user.manualUnpaidMonths.contains(key)) return 'unpaid';
      if (user.excludedKasMonths.contains(key)) return 'excluded';
      final period = KasPeriod.fromKey(key);
      final inDefaultRange = period.compareTo(trackedStart) >= 0 &&
          period.compareTo(currentReal) <= 0;
      return inDefaultRange ? 'unpaid' : 'excluded';
    }

    for (final k in user.manualUnpaidMonths) {
      desiredStates[k] = 'unpaid';
    }
    for (final k in user.excludedKasMonths) {
      desiredStates[k] = 'excluded';
    }
    for (final entry in paymentByKey.entries) {
      if (entry.value.status == KasStatus.approved ||
          entry.value.status == KasStatus.pending) {
        desiredStates[entry.key] = 'paid';
      } else {
        desiredStates.putIfAbsent(entry.key, () => 'unpaid');
      }
    }

    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Atur Bulan Kas • ${user.nama}',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Pilih bulan mana saja yang Belum Bayar, Sudah Bayar, atau Tidak Ditagih.',
                    style: GoogleFonts.lato(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () => setDialogState(() => selectedYear--),
                            icon: const Icon(Icons.chevron_left_rounded),
                            visualDensity: VisualDensity.compact,
                          ),
                          Text(
                            'Tahun $selectedYear',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          IconButton(
                            onPressed: isSaving
                                ? null
                                : () => setDialogState(() => selectedYear++),
                            icon: const Icon(Icons.chevron_right_rounded),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 330),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: 12,
                        itemBuilder: (context, index) {
                          final month = index + 1;
                          final period =
                              KasPeriod(year: selectedYear, month: month);
                          final key = period.key;
                          final currentState = initialStateForKey(key);
                          final payment = paymentByKey[key];
                          final isPendingProof =
                              payment?.status == KasStatus.pending;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.borderLight),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        period.label,
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (isPendingProof)
                                      Text(
                                        'Menunggu ACC',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFD97706),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _MonthModeChip(
                                      label: 'Belum Bayar',
                                      selected: currentState == 'unpaid',
                                      color: const Color(0xFFDC2626),
                                      onTap: isSaving
                                          ? null
                                          : () => setDialogState(
                                                () => desiredStates[key] =
                                                    'unpaid',
                                              ),
                                    ),
                                    _MonthModeChip(
                                      label: 'Sudah Bayar',
                                      selected: currentState == 'paid',
                                      color: const Color(0xFF16A34A),
                                      onTap: isSaving
                                          ? null
                                          : () => setDialogState(
                                                () =>
                                                    desiredStates[key] = 'paid',
                                              ),
                                    ),
                                    _MonthModeChip(
                                      label: 'Tidak Ditagih',
                                      selected: currentState == 'excluded',
                                      color: const Color(0xFF64748B),
                                      onTap: isSaving
                                          ? null
                                          : () => setDialogState(
                                                () => desiredStates[key] =
                                                    'excluded',
                                              ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(color: AppTheme.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          setDialogState(() => isSaving = true);
                          try {
                            final manualUnpaid = <String>[];
                            final excluded = <String>[];
                            final markPaid = <String>[];
                            final removePayments = <String>[];

                            for (final entry in desiredStates.entries) {
                              final key = entry.key;
                              final state = entry.value;
                              final existing = paymentByKey[key];
                              if (state == 'unpaid') {
                                manualUnpaid.add(key);
                                if (existing != null) {
                                  removePayments.add(key);
                                }
                              } else if (state == 'excluded') {
                                excluded.add(key);
                                if (existing != null) {
                                  removePayments.add(key);
                                }
                              } else if (state == 'paid') {
                                if (existing == null ||
                                    (existing.status != KasStatus.approved &&
                                        existing.status != KasStatus.pending)) {
                                  markPaid.add(key);
                                }
                              }
                            }

                            final adminEmail =
                                FirebaseAuth.instance.currentUser?.email ??
                                    'Admin';
                            await KasRepository.saveUserMonthlyKasStates(
                              user: user,
                              manualUnpaidMonths: manualUnpaid,
                              excludedKasMonths: excluded,
                              markPaidMonths: markPaid,
                              removePaymentMonths: removePayments,
                              nominalBulanan: settings.nominalBulanan,
                              adminIdentifier: adminEmail,
                            );

                            if (!dialogContext.mounted) return;
                            Navigator.of(dialogContext).pop();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Status bulan kas ${user.nama} berhasil diperbarui.',
                                ),
                                backgroundColor: const Color(0xFF16A34A),
                              ),
                            );
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text('Gagal menyimpan bulan kas: $e'),
                                backgroundColor: const Color(0xFFDC2626),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isSaving ? 'Menyimpan...' : 'Simpan',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showManageAccountPasswordDialog(AppUserAccount user) async {
    final formKey = GlobalKey<FormState>();
    final emailCtrl = TextEditingController(
      text: isSyntheticAuthEmail(user.email) ? '' : user.email,
    );
    final newPassCtrl = TextEditingController();
    bool obscureNew = true;
    bool isSaving = false;
    final hasPersonalEmail =
        user.email.trim().isNotEmpty && !isSyntheticAuthEmail(user.email);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> handleSubmit() async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              if (!user.hasAuthAccount && !isValidPhoneNumber(user.telepon)) {
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Anggota harus punya Nomor HP valid terlebih dahulu (ubah di Beranda).',
                    ),
                    backgroundColor: Color(0xFFDC2626),
                  ),
                );
                return;
              }

              setDialogState(() => isSaving = true);
              try {
                final firestore = FirebaseFirestore.instance;
                if (!user.hasAuthAccount) {
                  final cleanEmail = emailCtrl.text.trim();
                  final normPhone = normalizePhoneNumber(user.telepon);
                  await ensureUniqueAccountCredentials(
                    rawPhone: user.telepon,
                    enteredEmail: cleanEmail,
                    excludeDocId: user.uid,
                  );

                  final newUid = await createAuthUserByAdmin(
                    rawPhone: user.telepon,
                    enteredEmail: cleanEmail,
                    password: newPassCtrl.text,
                    displayName: user.nama,
                  );
                  final effectiveAuthEmail = cleanEmail.isNotEmpty
                      ? cleanEmail
                      : buildSyntheticAuthEmail(normPhone);

                  // Migrate existing iwapi, user_profiles, & kas_payments docs to newUid.
                  final oldMemberSnap =
                      await firestore.collection('iwapi').doc(user.uid).get();
                  if (oldMemberSnap.exists) {
                    final memberData =
                        Map<String, dynamic>.from(oldMemberSnap.data() ?? {});
                    memberData['id'] = newUid;
                    await firestore
                        .collection('iwapi')
                        .doc(newUid)
                        .set(memberData, SetOptions(merge: true));
                  }

                  final oldProfileSnap = await firestore
                      .collection('user_profiles')
                      .doc(user.uid)
                      .get();
                  final profileData =
                      Map<String, dynamic>.from(oldProfileSnap.data() ?? {});
                  profileData['uid'] = newUid;
                  profileData['nama'] = user.nama;
                  profileData['alamat'] = user.alamat;
                  profileData['telepon'] = user.telepon;
                  profileData['teleponNormalized'] = normPhone;
                  profileData['email'] = cleanEmail;
                  profileData['emailLower'] = cleanEmail.toLowerCase();
                  profileData['authEmail'] = effectiveAuthEmail;
                  profileData['isManualMember'] = false;
                  profileData['hasAuthAccount'] = true;
                  profileData['createdByAdmin'] = true;
                  profileData['updatedAt'] = FieldValue.serverTimestamp();
                  profileData.putIfAbsent(
                    'createdAt',
                    () => FieldValue.serverTimestamp(),
                  );
                  await firestore
                      .collection('user_profiles')
                      .doc(newUid)
                      .set(profileData, SetOptions(merge: true));

                  if (newUid != user.uid) {
                    final oldPayments = await firestore
                        .collection('kas_payments')
                        .where('uid', isEqualTo: user.uid)
                        .get();
                    for (final pDoc in oldPayments.docs) {
                      final pData = Map<String, dynamic>.from(pDoc.data());
                      final periode = (pData['periode'] ?? '').toString().trim();
                      if (periode.isNotEmpty) {
                        final newDocId = '${periode}_$newUid';
                        pData['id'] = newDocId;
                        pData['uid'] = newUid;
                        pData['userEmail'] = cleanEmail;
                        await firestore
                            .collection('kas_payments')
                            .doc(newDocId)
                            .set(pData, SetOptions(merge: true));
                      }
                      await pDoc.reference.delete();
                    }
                    await firestore
                        .collection('user_profiles')
                        .doc(user.uid)
                        .delete();
                    await firestore.collection('iwapi').doc(user.uid).delete();
                  }

                  await syncLoginLookups(
                    uid: newUid,
                    authEmail: effectiveAuthEmail,
                    rawPhone: user.telepon,
                    displayEmail: cleanEmail,
                    syncEmailLookup: true,
                  );

                  if (!dialogContext.mounted) return;
                  Navigator.of(dialogContext).pop();
                  if (!mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Akun & password ${user.nama} berhasil dibuat. Bisa langsung login.',
                      ),
                      backgroundColor: const Color(0xFF16A34A),
                    ),
                  );
                } else {
                  await resetUserPasswordDirectlyByAdmin(
                    oldUid: user.uid,
                    nama: user.nama,
                    rawPhone: user.telepon,
                    displayEmail: user.email,
                    newPassword: newPassCtrl.text,
                  );
                  if (!dialogContext.mounted) return;
                  Navigator.of(dialogContext).pop();
                  if (!mounted) return;
                  ScaffoldMessenger.of(this.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Password baru ${user.nama} berhasil disimpan.',
                      ),
                      backgroundColor: const Color(0xFF16A34A),
                    ),
                  );
                }
              } on FirebaseAuthException catch (e) {
                setDialogState(() => isSaving = false);
                if (!mounted) return;
                String msg = 'Gagal memperbarui akun (${e.code}).';
                if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
                  msg = 'Password saat ini salah.';
                } else if (e.code == 'email-already-in-use') {
                  msg = 'Email/Nomor HP sudah terdaftar di Firebase Auth.';
                } else if (e.code == 'weak-password') {
                  msg = 'Password minimal 6 karakter.';
                }
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(msg),
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                );
              } catch (e) {
                setDialogState(() => isSaving = false);
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text('Gagal memproses akun: $e'),
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                );
              }
            }

            Future<void> sendResetEmail() async {
              setDialogState(() => isSaving = true);
              try {
                await FirebaseAuth.instance.sendPasswordResetEmail(
                  email: user.authEmail.trim(),
                );
                if (!dialogContext.mounted) return;
                Navigator.of(dialogContext).pop();
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Link reset password dikirim ke ${user.authEmail}.',
                    ),
                    backgroundColor: const Color(0xFF16A34A),
                  ),
                );
              } catch (e) {
                setDialogState(() => isSaving = false);
                if (!mounted) return;
                ScaffoldMessenger.of(this.context).showSnackBar(
                  SnackBar(
                    content: Text('Gagal mengirim email reset: $e'),
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                );
              }
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                user.hasAuthAccount
                    ? 'Kontrol Password • ${user.nama}'
                    : 'Buat Akun Login • ${user.nama}',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.borderLight),
                        ),
                        child: Text(
                          user.hasAuthAccount
                              ? 'Login: ${user.telepon.isNotEmpty ? user.telepon : user.authEmail}'
                                  '${hasPersonalEmail ? ' • ${user.email}' : ''}'
                              : 'Anggota ini belum punya akun login. Buat password agar bisa login dengan No HP (${user.telepon}).',
                          style: GoogleFonts.lato(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (!user.hasAuthAccount) ...[
                        TextFormField(
                          controller: emailCtrl,
                          enabled: !isSaving,
                          keyboardType: TextInputType.emailAddress,
                          decoration: AppTheme.inputDecoration(
                            labelText: 'Email (Opsional)',
                            hintText: 'nama@email.com (opsional)',
                            prefixIcon: Icons.mail_outline_rounded,
                          ),
                          validator: (v) {
                            final t = v?.trim() ?? '';
                            if (t.isEmpty) return null;
                            if (!t.contains('@') || !t.contains('.')) {
                              return 'Format email tidak valid';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: newPassCtrl,
                        enabled: !isSaving,
                        obscureText: obscureNew,
                        decoration: AppTheme.inputDecoration(
                          labelText: user.hasAuthAccount
                              ? 'Password Baru'
                              : 'Password Akun Baru',
                          hintText: 'Minimal 6 karakter',
                          prefixIcon: Icons.lock_outline_rounded,
                          suffixIcon: IconButton(
                            onPressed: () =>
                                setDialogState(() => obscureNew = !obscureNew),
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
                      if (user.hasAuthAccount && hasPersonalEmail) ...[
                        const SizedBox(height: 10),
                        TextButton.icon(
                          onPressed: isSaving ? null : sendResetEmail,
                          icon: const Icon(Icons.mark_email_read_outlined,
                              size: 17),
                          label: Text(
                            'Kirim Link Reset ke Email User',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: Text(
                    'Batal',
                    style: GoogleFonts.poppins(color: AppTheme.textSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSaving ? null : handleSubmit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    isSaving
                        ? 'Menyimpan...'
                        : (user.hasAuthAccount
                            ? 'Ubah Password'
                            : 'Buat Akun'),
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    emailCtrl.dispose();
    newPassCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.surfaceBg,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: StreamBuilder<KasSettings>(
              stream: KasRepository.watchSettings(),
              builder: (context, settingsSnap) {
                final settings = settingsSnap.data ?? KasSettings.defaults;
                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream:
                      FirebaseFirestore.instance.collection('iwapi').snapshots(),
                  builder: (context, membersSnap) {
                    final memberDocs = membersSnap.data?.docs ??
                        const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                    final totalAnggota = memberDocs.length;
                    return StreamBuilder<List<AppUserAccount>>(
                      stream: KasRepository.watchRegisteredUsers(),
                      builder: (context, usersSnap) {
                        final rawUsers =
                            usersSnap.data ?? const <AppUserAccount>[];
                        final reconciled = reconcileUsersWithMembers(
                          memberDocs: memberDocs,
                          registeredUsers: rawUsers,
                        );
                        final users = reconciled.validUsers;
                        final orphanUsers = reconciled.orphanUsers;
                        final validUids = users.map((u) => u.uid).toSet();
                        return StreamBuilder<KasPeriodAdjustment>(
                          stream: KasRepository.watchPeriodAdjustment(
                            _activePeriode.key,
                          ),
                          builder: (context, adjSnap) {
                            final adjustment = adjSnap.data ??
                                KasPeriodAdjustment.empty(_activePeriode.key);
                            return StreamBuilder<List<KasPayment>>(
                              stream: KasRepository.watchAllPayments(),
                              builder: (context, paymentsSnap) {
                                final allPayments =
                                    paymentsSnap.data ?? const <KasPayment>[];
                                final selectedKey = _activePeriode.key;
                                final currentReal = KasPeriod.current();
                                final endTrack =
                                    _activePeriode.compareTo(currentReal) > 0
                                        ? _activePeriode
                                        : currentReal;

                                final paymentByUidForPeriod =
                                    <String, KasPayment>{};
                                final paymentsByUidAll =
                                    <String, List<KasPayment>>{};
                                for (final p in allPayments) {
                                  if (!validUids.contains(p.uid)) continue;
                                  paymentsByUidAll
                                      .putIfAbsent(p.uid, () => <KasPayment>[])
                                      .add(p);
                                  if (p.periode == selectedKey) {
                                    paymentByUidForPeriod[p.uid] = p;
                                  }
                                }

                                final pendingAll = allPayments
                                    .where(
                                      (p) =>
                                          p.status == KasStatus.pending &&
                                          validUids.contains(p.uid),
                                    )
                                    .toList();

                                final paidEntries = <_AdminUserKasRow>[];
                                final unpaidEntries = <_AdminUserKasRow>[];
                                final allEntries = <_AdminUserKasRow>[];

                                for (final user in users) {
                                  final payment =
                                      paymentByUidForPeriod[user.uid];
                                  final status =
                                      payment?.status ?? KasStatus.unpaid;
                                  final userPayments =
                                      paymentsByUidAll[user.uid] ??
                                          const <KasPayment>[];
                                  final userMonthly = buildMonthlyKasEntries(
                                    startPeriod: settings.effectiveStartPeriod,
                                    endPeriod: endTrack,
                                    userPayments: userPayments,
                                    manualUnpaidMonths: user.manualUnpaidMonths,
                                    excludedKasMonths: user.excludedKasMonths,
                                  );
                                  final unpaidPeriods = userMonthly
                                      .where((e) => e.needsPayment)
                                      .map((e) => e.periode)
                                      .toList();
                                  final row = _AdminUserKasRow(
                                    user: user,
                                    payment: payment,
                                    status: status,
                                    unpaidPeriods: unpaidPeriods,
                                    allUserPayments: userPayments,
                                  );
                                  allEntries.add(row);
                                  if (status == KasStatus.approved) {
                                    paidEntries.add(row);
                                  } else if (status != KasStatus.pending) {
                                    unpaidEntries.add(row);
                                  }
                                }

                                final userCollected = paidEntries.fold<int>(
                                  0,
                                  (sum, r) => sum + (r.payment?.nominal ?? 0),
                                );
                                final collectedPeriod =
                                    userCollected + adjustment.nominalKoreksi;

                                return SingleChildScrollView(
                                  physics: const BouncingScrollPhysics(),
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 12, 16, 24),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _buildAdminHeader(
                                        settings: settings,
                                        userCollected: userCollected,
                                        collectedPeriod: collectedPeriod,
                                        adjustment: adjustment,
                                        totalUsers: users.length,
                                        paidCount: paidEntries.length,
                                        pendingCount: pendingAll.length,
                                        unpaidCount: unpaidEntries.length,
                                        allEntries: allEntries,
                                      ),
                                      if (orphanUsers.isNotEmpty) ...[
                                        const SizedBox(height: 14),
                                        _buildOrphanCleanupBanner(orphanUsers),
                                      ],
                                      const SizedBox(height: 16),
                                      _buildKpiGrid(
                                        totalAnggota: totalAnggota,
                                        totalUsers: users.length,
                                        collectedPeriod: collectedPeriod,
                                        paidCount: paidEntries.length,
                                        pendingCount: pendingAll.length,
                                        unpaidCount: unpaidEntries.length,
                                        adjustment: adjustment,
                                      ),
                                      const SizedBox(height: 16),
                                      _buildFilterChips(
                                        pendingCount: pendingAll.length,
                                        paidCount: paidEntries.length,
                                        unpaidCount: unpaidEntries.length,
                                        allCount: allEntries.length,
                                      ),
                                      const SizedBox(height: 12),
                                      _buildSearchField(),
                                      const SizedBox(height: 14),
                                      _buildActiveSection(
                                        settings: settings,
                                        pendingAll: pendingAll,
                                        paidEntries: paidEntries,
                                        unpaidEntries: unpaidEntries,
                                        allEntries: allEntries,
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          },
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

  Widget _buildOrphanCleanupBanner(List<AppUserAccount> orphanUsers) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.sync_problem_rounded,
                color: Color(0xFFD97706),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${orphanUsers.length} akun lama/yatim tidak punya data anggota',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Sesuai aturan 1 user = 1 data anggota, akun yatim otomatis disaring dari daftar. Bersihkan dari database agar Firestore tetap rapi.',
            style: GoogleFonts.lato(
              fontSize: 12.5,
              color: const Color(0xFF92400E),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: () async {
                try {
                  final count =
                      await KasRepository.cleanupOrphanUserProfiles(orphanUsers);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '$count akun yatim/duplikat berhasil dibersihkan.',
                      ),
                      backgroundColor: const Color(0xFF16A34A),
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Gagal membersihkan data: $e'),
                      backgroundColor: const Color(0xFFDC2626),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.cleaning_services_rounded, size: 16),
              label: Text(
                'Bersihkan (${orphanUsers.length})',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminHeader({
    required KasSettings settings,
    required int userCollected,
    required int collectedPeriod,
    required KasPeriodAdjustment adjustment,
    required int totalUsers,
    required int paidCount,
    required int pendingCount,
    required int unpaidCount,
    required List<_AdminUserKasRow> allEntries,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.deepBlue, AppTheme.primaryBlue],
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
                        Icons.admin_panel_settings_rounded,
                        size: 13.5,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'Dashboard Admin',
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
                  color: Colors.white.withValues(alpha: 0.18),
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
            'Monitoring Kas & Verifikasi',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pantau status bayar user, verifikasi bukti transfer, dan kelola kas masuk.',
            style: GoogleFonts.lato(
              fontSize: 13.5,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Iuran: ${formatRupiah(settings.nominalBulanan)} / bln • Mulai tagih: ${settings.effectiveStartPeriod.shortLabel}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ElevatedButton.icon(
                onPressed: () => _showEditKasSettingsDialog(settings),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.deepBlue,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.tune_rounded, size: 16),
                label: Text(
                  'Atur Kas',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => _showEditKasMasukDialog(
                  userCollected: userCollected,
                  currentAdjustment: adjustment,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white.withValues(alpha: 0.20),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                icon: const Icon(Icons.edit_note_rounded, size: 17),
                label: Text(
                  'Edit Kas Masuk',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _resolvedExportingPdf
                    ? null
                    : () => _handleExportKasPdf(
                          settings: settings,
                          totalUsers: totalUsers,
                          paidCount: paidCount,
                          pendingCount: pendingCount,
                          unpaidCount: unpaidCount,
                          collectedPeriod: collectedPeriod,
                          adjustment: adjustment,
                          allEntries: allEntries,
                        ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFFB91C1C),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _resolvedExportingPdf
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined, size: 16),
                label: Text(
                  _resolvedExportingPdf ? 'Membuat PDF...' : 'Export PDF',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showResetKasDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      const Color(0xFFDC2626).withValues(alpha: 0.85),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 16),
                label: Text(
                  'Reset Kas',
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
    );
  }

  Widget _buildKpiGrid({
    required int totalAnggota,
    required int totalUsers,
    required int collectedPeriod,
    required int paidCount,
    required int pendingCount,
    required int unpaidCount,
    required KasPeriodAdjustment adjustment,
  }) {
    final kasSubtitle = adjustment.nominalKoreksi == 0
        ? '${_activePeriode.shortLabel} • $paidCount ACC'
        : '${_activePeriode.shortLabel} (${adjustment.nominalKoreksi > 0 ? '+' : ''}${formatRupiah(adjustment.nominalKoreksi)})';
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.45,
      children: [
        _AdminKpiCard(
          icon: Icons.groups_rounded,
          color: AppTheme.primaryBlue,
          title: 'Anggota & Akun',
          value: '$totalAnggota Data',
          subtitle: '$totalUsers user terdaftar',
        ),
        _AdminKpiCard(
          icon: Icons.savings_rounded,
          color: const Color(0xFF16A34A),
          title: 'Kas Masuk',
          value: formatRupiah(collectedPeriod),
          subtitle: kasSubtitle,
        ),
        _AdminKpiCard(
          icon: Icons.pending_actions_rounded,
          color: const Color(0xFFD97706),
          title: 'Perlu Verifikasi',
          value: '$pendingCount Bukti',
          subtitle: 'Menunggu ACC Admin',
        ),
        _AdminKpiCard(
          icon: Icons.person_off_outlined,
          color: const Color(0xFFDC2626),
          title: 'Belum Bayar Kas',
          value: '$unpaidCount User',
          subtitle: 'Periode ${_activePeriode.label}',
        ),
      ],
    );
  }

  Widget _buildFilterChips({
    required int pendingCount,
    required int paidCount,
    required int unpaidCount,
    required int allCount,
  }) {
    final items = <_FilterOption>[
      _FilterOption(
        filter: _AdminKasFilter.pending,
        label: 'Perlu ACC',
        count: pendingCount,
        color: const Color(0xFFD97706),
      ),
      _FilterOption(
        filter: _AdminKasFilter.paid,
        label: 'Sudah Bayar',
        count: paidCount,
        color: const Color(0xFF16A34A),
      ),
      _FilterOption(
        filter: _AdminKasFilter.unpaid,
        label: 'Belum Bayar',
        count: unpaidCount,
        color: const Color(0xFFDC2626),
      ),
      _FilterOption(
        filter: _AdminKasFilter.all,
        label: 'Semua User',
        count: allCount,
        color: AppTheme.primaryBlue,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: items.map((item) {
          final isSelected = _activeFilter == item.filter;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: isSelected,
              onSelected: (_) => setState(() => _filter = item.filter),
              label: Text('${item.label} (${item.count})'),
              labelStyle: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : AppTheme.textPrimary,
              ),
              selectedColor: item.color,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: isSelected ? item.color : AppTheme.borderLight,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSearchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: TextField(
        controller: _resolvedSearchController,
        onChanged: (value) => setState(() => _searchQuery = value.trim().toLowerCase()),
        style: GoogleFonts.lato(fontSize: 14.5),
        decoration: InputDecoration(
          hintText: 'Cari nama, nomor HP, atau email user...',
          hintStyle: GoogleFonts.lato(
            color: const Color(0xFF94A3B8),
            fontSize: 14,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppTheme.textSecondary,
          ),
          suffixIcon: _resolvedQuery.isEmpty
              ? null
              : IconButton(
                  onPressed: () {
                    _resolvedSearchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveSection({
    required KasSettings settings,
    required List<KasPayment> pendingAll,
    required List<_AdminUserKasRow> paidEntries,
    required List<_AdminUserKasRow> unpaidEntries,
    required List<_AdminUserKasRow> allEntries,
  }) {
    final q = _resolvedQuery;

    if (_activeFilter == _AdminKasFilter.pending) {
      final filtered = pendingAll.where((p) {
        if (q.isEmpty) return true;
        return p.userNama.toLowerCase().contains(q) ||
            p.userTelepon.toLowerCase().contains(q) ||
            p.userEmail.toLowerCase().contains(q) ||
            p.periodeLabel.toLowerCase().contains(q);
      }).toList();

      if (filtered.isEmpty) {
        return _buildEmptyBox(
          icon: Icons.verified_outlined,
          title: 'Tidak ada antrean verifikasi',
          subtitle:
              'Semua bukti pembayaran kas yang masuk telah diverifikasi.',
        );
      }

      return Column(
        children: filtered.map(_buildPendingCard).toList(),
      );
    }

    final List<_AdminUserKasRow> source;
    switch (_activeFilter) {
      case _AdminKasFilter.paid:
        source = paidEntries;
        break;
      case _AdminKasFilter.unpaid:
        source = unpaidEntries;
        break;
      case _AdminKasFilter.all:
        source = allEntries;
        break;
      case _AdminKasFilter.pending:
        source = const <_AdminUserKasRow>[];
        break;
    }

    final filtered = source.where((row) {
      if (q.isEmpty) return true;
      return row.user.nama.toLowerCase().contains(q) ||
          row.user.telepon.toLowerCase().contains(q) ||
          row.user.email.toLowerCase().contains(q);
    }).toList();

    if (filtered.isEmpty) {
      return _buildEmptyBox(
        icon: Icons.inbox_outlined,
        title: 'Data tidak ditemukan',
        subtitle:
            'Belum ada user pada kategori ini untuk periode ${_activePeriode.label}.',
      );
    }

    return Column(
      children: filtered
          .map((row) => _buildUserKasRowCard(row, settings))
          .toList(),
    );
  }

  Widget _buildPendingCard(KasPayment payment) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: AppTheme.cardDecoration(
          borderColor: const Color(0xFFD97706).withValues(alpha: 0.35),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: payment.buktiUrl.isEmpty
                      ? null
                      : () => showKasProofDialog(
                            context,
                            title: 'Bukti Kas • ${payment.userNama}',
                            subtitle:
                                '${payment.periodeLabel} • ${formatRupiah(payment.nominal)}',
                            buktiUrl: payment.buktiUrl,
                          ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: PengurusPhotoImage(
                        fotoUrl: payment.buktiUrl,
                        fit: BoxFit.cover,
                        fallback: Container(
                          color: const Color(0xFFFEF3C7),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              payment.userNama,
                              style: GoogleFonts.poppins(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            formatRupiah(payment.nominal),
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${payment.periodeLabel} • ${payment.metodePembayaran}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFB45309),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tgl Bayar: ${payment.tanggalBayar}'
                        '${payment.userTelepon.isNotEmpty ? ' • ${payment.userTelepon}' : ''}',
                        style: GoogleFonts.lato(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      if (payment.catatanUser.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Catatan: "${payment.catatanUser}"',
                          style: GoogleFonts.lato(
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (payment.buktiUrl.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => showKasProofDialog(
                      context,
                      title: 'Bukti Kas • ${payment.userNama}',
                      subtitle:
                          '${payment.periodeLabel} • ${formatRupiah(payment.nominal)}',
                      buktiUrl: payment.buktiUrl,
                    ),
                    icon: const Icon(Icons.zoom_in_rounded, size: 18),
                    label: Text(
                      'Lihat Bukti',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const Spacer(),
                OutlinedButton(
                  onPressed: () =>
                      _handleVerifyPayment(payment, approve: false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  child: Text(
                    'Tolak',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () =>
                      _handleVerifyPayment(payment, approve: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF16A34A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: Text(
                    'ACC',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildUserCommonActionButtons(
    _AdminUserKasRow row,
    KasSettings settings,
  ) {
    final user = row.user;
    return [
      OutlinedButton.icon(
        onPressed: () => _showManageUserKasMonthsDialog(row, settings),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.deepBlue,
          side: const BorderSide(color: AppTheme.borderLight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: const Icon(Icons.calendar_month_outlined, size: 15),
        label: Text(
          'Atur Bulan',
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      OutlinedButton.icon(
        onPressed: () => _showManageAccountPasswordDialog(user),
        style: OutlinedButton.styleFrom(
          foregroundColor: user.hasAuthAccount
              ? const Color(0xFF475569)
              : const Color(0xFFD97706),
          side: BorderSide(
            color: user.hasAuthAccount
                ? AppTheme.borderLight
                : const Color(0xFFFCD34D),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        icon: const Icon(Icons.vpn_key_outlined, size: 15),
        label: Text(
          user.hasAuthAccount ? 'Password' : 'Buat Password',
          style: GoogleFonts.poppins(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ];
  }

  Widget _buildUserKasRowCard(_AdminUserKasRow row, KasSettings settings) {
    final user = row.user;
    final payment = row.payment;
    final status = row.status;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: AppTheme.cardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 21,
                  backgroundColor: status.color.withValues(alpha: 0.14),
                  child: Text(
                    user.nama.isNotEmpty ? user.nama[0].toUpperCase() : '?',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      color: status.color,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.nama,
                        style: GoogleFonts.poppins(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        [
                          if (user.telepon.isNotEmpty) user.telepon,
                          if (user.email.isNotEmpty &&
                              !isSyntheticAuthEmail(user.email))
                            user.email,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.lato(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                KasStatusChip(status: status),
              ],
            ),
            if (row.unpaidPeriods.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  row.unpaidPeriods.length == 1
                      ? 'Belum bayar: ${row.unpaidPeriods.first.shortLabel}'
                      : 'Tunggakan ${row.unpaidPeriods.length} bln: ${row.unpaidPeriods.reversed.map((p) => p.shortLabel).join(', ')}',
                  style: GoogleFonts.lato(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFB91C1C),
                  ),
                ),
              ),
            ],
            if (payment != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${formatRupiah(payment.nominal)} • ${payment.metodePembayaran} (${payment.tanggalBayar})',
                      style: GoogleFonts.lato(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  if (payment.buktiUrl.isNotEmpty)
                    TextButton(
                      onPressed: () => showKasProofDialog(
                        context,
                        title: 'Bukti Kas • ${user.nama}',
                        subtitle:
                            '${payment.periodeLabel} • ${formatRupiah(payment.nominal)}',
                        buktiUrl: payment.buktiUrl,
                      ),
                      child: Text(
                        'Lihat Bukti',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (status == KasStatus.approved && payment != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  ..._buildUserCommonActionButtons(row, settings),
                  OutlinedButton.icon(
                    onPressed: () => _handleMarkUnpaid(user),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.undo_rounded, size: 15),
                    label: Text(
                      'Tandai Belum Bayar',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _showEditPaymentDialog(payment),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: Text(
                      'Edit Kas',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (status == KasStatus.pending && payment != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  ..._buildUserCommonActionButtons(row, settings),
                  OutlinedButton(
                    onPressed: () =>
                        _handleVerifyPayment(payment, approve: false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFCA5A5)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'Tolak',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () =>
                        _handleVerifyPayment(payment, approve: true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: Text(
                      'ACC',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (status == KasStatus.unpaid ||
                status == KasStatus.rejected) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  ..._buildUserCommonActionButtons(row, settings),
                  if (isValidPhoneNumber(user.telepon))
                    OutlinedButton.icon(
                      onPressed: () => _openWhatsAppReminder(row, settings),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF15803D),
                        side: const BorderSide(color: Color(0xFF86EFAC)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.chat_outlined, size: 16),
                      label: Text(
                        'Reminder WA',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: () => _handleMarkPaidManually(user, settings),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.verified_outlined, size: 16),
                    label: Text(
                      'Tandai Sudah Bayar',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyBox({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: AppTheme.primaryBlue),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.lato(
              fontSize: 13,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminUserKasRow {
  const _AdminUserKasRow({
    required this.user,
    required this.payment,
    required this.status,
    required this.unpaidPeriods,
    required this.allUserPayments,
  });

  final AppUserAccount user;
  final KasPayment? payment;
  final KasStatus status;
  final List<KasPeriod> unpaidPeriods;
  final List<KasPayment> allUserPayments;
}

class _AdminKpiCard extends StatelessWidget {
  const _AdminKpiCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: AppTheme.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.lato(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
            ),
          ),
          Text(
            subtitle,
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

class _FilterOption {
  const _FilterOption({
    required this.filter,
    required this.label,
    required this.count,
    required this.color,
  });

  final _AdminKasFilter filter;
  final String label;
  final int count;
  final Color color;
}

class _MonthModeChip extends StatelessWidget {
  const _MonthModeChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? color : AppTheme.borderLight,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textSecondary,
          ),
        ),
      ),
    );
  }
}
