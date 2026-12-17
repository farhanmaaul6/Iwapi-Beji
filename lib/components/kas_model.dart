import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iwapi_beji/components/app_theme.dart';
import 'package:iwapi_beji/components/auth_redirect.dart';
import 'package:iwapi_beji/components/pengurus_photo.dart';

/// Status of a monthly kas (cash dues) payment.
enum KasStatus {
  unpaid,
  pending,
  approved,
  rejected;

  static KasStatus fromRaw(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'pending':
        return KasStatus.pending;
      case 'approved':
        return KasStatus.approved;
      case 'rejected':
        return KasStatus.rejected;
      default:
        return KasStatus.unpaid;
    }
  }

  String get firestoreValue {
    switch (this) {
      case KasStatus.pending:
        return 'pending';
      case KasStatus.approved:
        return 'approved';
      case KasStatus.rejected:
        return 'rejected';
      case KasStatus.unpaid:
        return 'unpaid';
    }
  }

  String get label {
    switch (this) {
      case KasStatus.approved:
        return 'Lunas (ACC)';
      case KasStatus.pending:
        return 'Menunggu Verifikasi';
      case KasStatus.rejected:
        return 'Ditolak';
      case KasStatus.unpaid:
        return 'Belum Bayar';
    }
  }

  Color get color {
    switch (this) {
      case KasStatus.approved:
        return const Color(0xFF16A34A);
      case KasStatus.pending:
        return const Color(0xFFD97706);
      case KasStatus.rejected:
        return const Color(0xFFDC2626);
      case KasStatus.unpaid:
        return const Color(0xFF64748B);
    }
  }

  IconData get icon {
    switch (this) {
      case KasStatus.approved:
        return Icons.verified_rounded;
      case KasStatus.pending:
        return Icons.hourglass_top_rounded;
      case KasStatus.rejected:
        return Icons.cancel_outlined;
      case KasStatus.unpaid:
        return Icons.schedule_rounded;
    }
  }
}

/// Represents a `YYYY-MM` kas billing period.
class KasPeriod {
  const KasPeriod({required this.year, required this.month});

  final int year;
  final int month;

  static KasPeriod current() {
    final now = DateTime.now();
    return KasPeriod(year: now.year, month: now.month);
  }

  static KasPeriod fromKey(String key) {
    final parts = key.split('-');
    if (parts.length == 2) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (y != null && m != null && m >= 1 && m <= 12) {
        return KasPeriod(year: y, month: m);
      }
    }
    return KasPeriod.current();
  }

  String get key => '$year-${month.toString().padLeft(2, '0')}';

  String get label => '${_monthNames[month - 1]} $year';

  String get shortLabel => '${_shortMonthNames[month - 1]} $year';

  KasPeriod shift(int deltaMonths) {
    final target = DateTime(year, month + deltaMonths, 1);
    return KasPeriod(year: target.year, month: target.month);
  }

  int compareTo(KasPeriod other) {
    if (year != other.year) return year.compareTo(other.year);
    return month.compareTo(other.month);
  }

  /// Default start month for multi-month kas tracking (3 months window).
  static KasPeriod defaultTrackingStart() => KasPeriod.current().shift(-2);

  /// Generates periods from [start] to [end] inclusive (newest first), capped at 24 months.
  static List<KasPeriod> rangeDescending(KasPeriod start, KasPeriod end) {
    if (start.compareTo(end) > 0) return <KasPeriod>[end];
    final result = <KasPeriod>[];
    var cursor = end;
    while (cursor.compareTo(start) >= 0 && result.length < 24) {
      result.add(cursor);
      cursor = cursor.shift(-1);
    }
    return result;
  }

  static const List<String> _monthNames = <String>[
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _shortMonthNames = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  @override
  bool operator ==(Object other) =>
      other is KasPeriod && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}

/// Formats integer amounts in Indonesian Rupiah style, e.g. `Rp 25.000`.
String formatRupiah(int amount) {
  final isNegative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    buffer.write(digits[i]);
    if (remaining > 1 && remaining % 3 == 1) {
      buffer.write('.');
    }
  }
  return '${isNegative ? '-' : ''}Rp ${buffer.toString()}';
}

/// Global kas configuration managed by Admin (`kas_settings/default`).
class KasSettings {
  const KasSettings({
    required this.nominalBulanan,
    required this.namaBank,
    required this.nomorRekening,
    required this.atasNama,
    required this.catatan,
    this.periodeMulai = '',
  });

  final int nominalBulanan;
  final String namaBank;
  final String nomorRekening;
  final String atasNama;
  final String catatan;
  final String periodeMulai;

  static const KasSettings defaults = KasSettings(
    nominalBulanan: 25000,
    namaBank: 'Transfer Bank / QRIS',
    nomorRekening: 'Hubungi Bendahara IWAPI Beji',
    atasNama: 'IWAPI Ranting Beji',
    catatan:
        'Lakukan pembayaran kas bulanan lalu unggah foto bukti pembayaran untuk diverifikasi admin.',
    periodeMulai: '',
  );

  KasPeriod get effectiveStartPeriod {
    if (periodeMulai.trim().isNotEmpty) {
      return KasPeriod.fromKey(periodeMulai.trim());
    }
    return KasPeriod.defaultTrackingStart();
  }

  factory KasSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return defaults;
    final rawNominal = json['nominalBulanan'];
    final parsedNominal = rawNominal is int
        ? rawNominal
        : int.tryParse(rawNominal?.toString() ?? '') ?? defaults.nominalBulanan;

    String pick(String key, String fallback) {
      final val = json[key]?.toString().trim() ?? '';
      return val.isEmpty ? fallback : val;
    }

    return KasSettings(
      nominalBulanan:
          parsedNominal > 0 ? parsedNominal : defaults.nominalBulanan,
      namaBank: pick('namaBank', defaults.namaBank),
      nomorRekening: pick('nomorRekening', defaults.nomorRekening),
      atasNama: pick('atasNama', defaults.atasNama),
      catatan: pick('catatan', defaults.catatan),
      periodeMulai: json['periodeMulai']?.toString().trim() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'nominalBulanan': nominalBulanan,
        'namaBank': namaBank,
        'nomorRekening': nomorRekening,
        'atasNama': atasNama,
        'catatan': catatan,
        'periodeMulai': periodeMulai,
      };
}

/// Admin adjustment / manual cash-in correction for a billing period (`kas_adjustments/<periode>`).
class KasPeriodAdjustment {
  const KasPeriodAdjustment({
    required this.periode,
    required this.nominalKoreksi,
    required this.catatan,
  });

  final String periode;
  final int nominalKoreksi;
  final String catatan;

  static KasPeriodAdjustment empty(String periode) => KasPeriodAdjustment(
        periode: periode,
        nominalKoreksi: 0,
        catatan: '',
      );

  factory KasPeriodAdjustment.fromJson(
    String periode,
    Map<String, dynamic>? json,
  ) {
    if (json == null) return empty(periode);
    final raw = json['nominalKoreksi'];
    final parsed = raw is int ? raw : int.tryParse(raw?.toString() ?? '') ?? 0;
    return KasPeriodAdjustment(
      periode: periode,
      nominalKoreksi: parsed,
      catatan: json['catatan']?.toString().trim() ?? '',
    );
  }
}

/// Monthly payment status entry for tracking multi-month paid/unpaid history.
class MonthlyKasEntry {
  const MonthlyKasEntry({
    required this.periode,
    required this.payment,
    required this.status,
  });

  final KasPeriod periode;
  final KasPayment? payment;
  final KasStatus status;

  bool get needsPayment =>
      status == KasStatus.unpaid || status == KasStatus.rejected;
}

/// Parses a Firestore `List<dynamic>` field of `YYYY-MM` period keys safely.
List<String> parsePeriodKeyList(dynamic raw) {
  if (raw is! Iterable) return const <String>[];
  return raw
      .map((e) => e.toString().trim())
      .where((e) => RegExp(r'^\d{4}-\d{2}$').hasMatch(e))
      .toSet()
      .toList();
}

/// Builds a formatted WhatsApp kas payment reminder message for [user].
String buildKasReminderMessage({
  required AppUserAccount user,
  required KasPeriod activePeriode,
  required List<KasPeriod> unpaidPeriods,
  required KasSettings settings,
}) {
  final targetPeriods =
      unpaidPeriods.isNotEmpty ? unpaidPeriods : <KasPeriod>[activePeriode];
  final sortedAsc = List<KasPeriod>.from(targetPeriods)
    ..sort((a, b) => a.compareTo(b));
  final monthsText = sortedAsc.map((p) => p.label).join(', ');
  final totalNominal = sortedAsc.length * settings.nominalBulanan;

  return '🌸 *IWAPI RANTING BEJI* 🌸\n'
      '━━━━━━━━━━━━━━━━━━\n'
      '📋 *PENGINGAT PEMBAYARAN UANG KAS*\n\n'
      'Yth. Ibu/Saudari *${user.nama}*,\n'
      'Mohon kesediaannya untuk melunasi iuran kas anggota dengan rincian:\n\n'
      '• *Periode:* $monthsText\n'
      '• *Jumlah Bulan:* ${sortedAsc.length} bulan\n'
      '• *Iuran / Bulan:* ${formatRupiah(settings.nominalBulanan)}\n'
      '• *Total Tagihan:* *${formatRupiah(totalNominal)}*\n\n'
      '💳 *Tujuan Pembayaran:*\n'
      '• Metode/Bank: ${settings.namaBank}\n'
      '• No. Rekening: ${settings.nomorRekening}\n'
      '• Atas Nama: ${settings.atasNama}\n\n'
      '📲 _Setelah transfer, mohon kirim foto bukti pembayaran melalui menu *Dashboard* di aplikasi IWAPI Beji agar dapat diverifikasi Admin._\n\n'
      'Terima kasih atas perhatian & kerjasamanya. 🙏';
}

/// Builds chronological (newest first) status entries from [startPeriod] up to [endPeriod],
/// incorporating per-user Admin [manualUnpaidMonths] and [excludedKasMonths].
List<MonthlyKasEntry> buildMonthlyKasEntries({
  required KasPeriod startPeriod,
  required KasPeriod endPeriod,
  required List<KasPayment> userPayments,
  List<String> manualUnpaidMonths = const <String>[],
  List<String> excludedKasMonths = const <String>[],
}) {
  final map = <String, KasPayment>{};
  for (final p in userPayments) {
    if (p.periode.isEmpty) continue;
    map[p.periode] = p;
  }

  final manualSet = manualUnpaidMonths.toSet();
  final excludedSet = excludedKasMonths.toSet();
  final periodByKey = <String, KasPeriod>{};

  for (final period in KasPeriod.rangeDescending(startPeriod, endPeriod)) {
    final key = period.key;
    if (!excludedSet.contains(key) ||
        map.containsKey(key) ||
        manualSet.contains(key)) {
      periodByKey[key] = period;
    }
  }

  for (final key in manualSet) {
    periodByKey.putIfAbsent(key, () => KasPeriod.fromKey(key));
  }
  for (final key in map.keys) {
    periodByKey.putIfAbsent(key, () => KasPeriod.fromKey(key));
  }

  final periods = periodByKey.values.toList()..sort((a, b) => b.compareTo(a));
  return periods.map((period) {
    final payment = map[period.key];
    return MonthlyKasEntry(
      periode: period,
      payment: payment,
      status: payment?.status ?? KasStatus.unpaid,
    );
  }).toList();
}

/// Registered app user record from `user_profiles`.
class AppUserAccount {
  const AppUserAccount({
    required this.uid,
    required this.nama,
    required this.telepon,
    required this.email,
    required this.alamat,
    this.authEmail = '',
    this.hasAuthAccount = false,
    this.manualUnpaidMonths = const <String>[],
    this.excludedKasMonths = const <String>[],
  });

  final String uid;
  final String nama;
  final String telepon;
  final String email;
  final String alamat;
  final String authEmail;
  final bool hasAuthAccount;
  final List<String> manualUnpaidMonths;
  final List<String> excludedKasMonths;

  factory AppUserAccount.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final nama = data['nama']?.toString().trim() ?? '';
    final email = data['email']?.toString().trim() ?? '';
    final rawAuthEmail = data['authEmail']?.toString().trim() ?? '';
    final resolvedAuthEmail = rawAuthEmail.isNotEmpty ? rawAuthEmail : email;
    final hasAuth = data['hasAuthAccount'] == true ||
        (data['isManualMember'] != true && resolvedAuthEmail.isNotEmpty);

    return AppUserAccount(
      uid: doc.id,
      nama: nama.isEmpty ? 'Anggota IWAPI' : nama,
      telepon: data['telepon']?.toString().trim() ?? '',
      email: email,
      alamat: data['alamat']?.toString().trim() ?? '',
      authEmail: resolvedAuthEmail,
      hasAuthAccount: hasAuth,
      manualUnpaidMonths: parsePeriodKeyList(data['manualUnpaidMonths']),
      excludedKasMonths: parsePeriodKeyList(data['excludedKasMonths']),
    );
  }

  bool get isAdminAccount =>
      email.trim().toLowerCase() == adminEmail.toLowerCase();
}

/// Kas payment submission record stored in `kas_payments/<periode>_<uid>`.
class KasPayment {
  const KasPayment({
    required this.id,
    required this.uid,
    required this.userNama,
    required this.userTelepon,
    required this.userEmail,
    required this.periode,
    required this.periodeLabel,
    required this.nominal,
    required this.metodePembayaran,
    required this.tanggalBayar,
    required this.catatanUser,
    required this.buktiUrl,
    required this.status,
    required this.catatanAdmin,
    required this.verifiedBy,
    this.createdAt,
    this.updatedAt,
    this.verifiedAt,
  });

  final String id;
  final String uid;
  final String userNama;
  final String userTelepon;
  final String userEmail;
  final String periode;
  final String periodeLabel;
  final int nominal;
  final String metodePembayaran;
  final String tanggalBayar;
  final String catatanUser;
  final String buktiUrl;
  final KasStatus status;
  final String catatanAdmin;
  final String verifiedBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? verifiedAt;

  factory KasPayment.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};
    final rawNominal = data['nominal'];
    final parsedNominal = rawNominal is int
        ? rawNominal
        : int.tryParse(rawNominal?.toString() ?? '') ?? 0;

    DateTime? parseTs(dynamic val) => val is Timestamp ? val.toDate() : null;

    final periode = data['periode']?.toString().trim() ?? '';
    final periodeLabel = data['periodeLabel']?.toString().trim() ?? '';

    return KasPayment(
      id: doc.id,
      uid: data['uid']?.toString().trim() ?? '',
      userNama: data['userNama']?.toString().trim() ?? 'Anggota',
      userTelepon: data['userTelepon']?.toString().trim() ?? '',
      userEmail: data['userEmail']?.toString().trim() ?? '',
      periode: periode,
      periodeLabel: periodeLabel.isNotEmpty
          ? periodeLabel
          : (periode.isNotEmpty ? KasPeriod.fromKey(periode).label : '-'),
      nominal: parsedNominal,
      metodePembayaran:
          data['metodePembayaran']?.toString().trim() ?? 'Transfer Bank',
      tanggalBayar: data['tanggalBayar']?.toString().trim() ?? '-',
      catatanUser: data['catatanUser']?.toString().trim() ?? '',
      buktiUrl: data['buktiUrl']?.toString().trim() ?? '',
      status: KasStatus.fromRaw(data['status']?.toString()),
      catatanAdmin: data['catatanAdmin']?.toString().trim() ?? '',
      verifiedBy: data['verifiedBy']?.toString().trim() ?? '',
      createdAt: parseTs(data['createdAt']),
      updatedAt: parseTs(data['updatedAt']),
      verifiedAt: parseTs(data['verifiedAt']),
    );
  }
}

/// Repository helpers for reading and updating kas settings & payments in Firestore.
class KasRepository {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static String paymentDocId(String periodeKey, String uid) =>
      '${periodeKey}_$uid';

  static Stream<KasSettings> watchSettings() {
    return _db
        .collection('kas_settings')
        .doc('default')
        .snapshots()
        .map((doc) => KasSettings.fromJson(doc.data()));
  }

  static Future<void> saveSettings(KasSettings settings) async {
    await _db.collection('kas_settings').doc('default').set({
      ...settings.toJson(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Stream<List<KasPayment>> watchPaymentsForUser(String uid) {
    if (uid.isEmpty) return Stream.value(const <KasPayment>[]);
    return _db
        .collection('kas_payments')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(KasPayment.fromDoc).toList();
      list.sort((a, b) => b.periode.compareTo(a.periode));
      return list;
    });
  }

  static Stream<List<KasPayment>> watchAllPayments() {
    return _db.collection('kas_payments').snapshots().map((snap) {
      final list = snap.docs.map(KasPayment.fromDoc).toList();
      list.sort((a, b) {
        final cmpPeriod = b.periode.compareTo(a.periode);
        if (cmpPeriod != 0) return cmpPeriod;
        final aTime = a.updatedAt ?? a.createdAt ?? DateTime(2000);
        final bTime = b.updatedAt ?? b.createdAt ?? DateTime(2000);
        return bTime.compareTo(aTime);
      });
      return list;
    });
  }

  static Stream<List<AppUserAccount>> watchRegisteredUsers() {
    return _db.collection('user_profiles').snapshots().map((snap) {
      final users = snap.docs
          .map(AppUserAccount.fromDoc)
          .where((u) => !u.isAdminAccount)
          .toList();
      users.sort(
        (a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()),
      );
      return users;
    });
  }

  /// Submits a user kas confirmation along with payment proof image.
  static Future<void> submitPaymentProof({
    required String uid,
    required String userNama,
    required String userTelepon,
    required String userEmail,
    required KasPeriod periode,
    required int nominal,
    required String metodePembayaran,
    required String tanggalBayar,
    required String catatanUser,
    required Uint8List proofBytes,
  }) async {
    final docId = paymentDocId(periode.key, uid);
    final buktiUrl = await uploadImageBytesWithFallback(
      storagePath: 'kas_bukti/$docId.jpg',
      imageBytes: proofBytes,
    );

    await _db.collection('kas_payments').doc(docId).set({
      'id': docId,
      'uid': uid,
      'userNama': userNama.trim(),
      'userTelepon': userTelepon.trim(),
      'userEmail': userEmail.trim(),
      'periode': periode.key,
      'periodeLabel': periode.label,
      'nominal': nominal,
      'metodePembayaran': metodePembayaran,
      'tanggalBayar': tanggalBayar,
      'catatanUser': catatanUser.trim(),
      'buktiUrl': buktiUrl,
      'status': KasStatus.pending.firestoreValue,
      'catatanAdmin': '',
      'verifiedBy': '',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'verifiedAt': null,
    }, SetOptions(merge: true));
  }

  /// Admin approves or rejects a submitted kas payment proof.
  static Future<void> verifyPayment({
    required String paymentId,
    required bool approve,
    required String adminIdentifier,
    String catatanAdmin = '',
  }) async {
    await _db.collection('kas_payments').doc(paymentId).update({
      'status':
          (approve ? KasStatus.approved : KasStatus.rejected).firestoreValue,
      'catatanAdmin': catatanAdmin.trim(),
      'verifiedBy': adminIdentifier,
      'verifiedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Allows Admin to manually mark a user as paid (e.g. direct cash payment).
  static Future<void> markPaidManually({
    required AppUserAccount user,
    required KasPeriod periode,
    required int nominal,
    required String adminIdentifier,
    String catatanAdmin = 'Dicatat lunas langsung oleh Admin',
  }) async {
    final docId = paymentDocId(periode.key, user.uid);
    final now = DateTime.now();
    final tanggal =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

    await _db.collection('kas_payments').doc(docId).set({
      'id': docId,
      'uid': user.uid,
      'userNama': user.nama,
      'userTelepon': user.telepon,
      'userEmail': user.email,
      'periode': periode.key,
      'periodeLabel': periode.label,
      'nominal': nominal,
      'metodePembayaran': 'Tunai (Langsung)',
      'tanggalBayar': tanggal,
      'catatanUser': 'Pembayaran langsung ke pengurus/bendahara',
      'buktiUrl': '',
      'status': KasStatus.approved.firestoreValue,
      'catatanAdmin': catatanAdmin,
      'verifiedBy': adminIdentifier,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'verifiedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Reverts a user's kas record for [periode] back to Belum Bayar.
  static Future<void> markUnpaid({
    required String uid,
    required KasPeriod periode,
  }) async {
    final docId = paymentDocId(periode.key, uid);
    await _db.collection('kas_payments').doc(docId).delete();
  }

  /// Updates an existing kas payment record's nominal/method/date/note (Admin edit).
  static Future<void> updatePaymentEntry({
    required String paymentId,
    required int nominal,
    required String metodePembayaran,
    required String tanggalBayar,
    required String catatanAdmin,
    required String adminIdentifier,
  }) async {
    await _db.collection('kas_payments').doc(paymentId).update({
      'nominal': nominal,
      'metodePembayaran': metodePembayaran.trim(),
      'tanggalBayar': tanggalBayar.trim(),
      'catatanAdmin': catatanAdmin.trim(),
      'verifiedBy': adminIdentifier,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Watches Admin kas-masuk adjustment for [periodeKey].
  static Stream<KasPeriodAdjustment> watchPeriodAdjustment(String periodeKey) {
    return _db
        .collection('kas_adjustments')
        .doc(periodeKey)
        .snapshots()
        .map((doc) => KasPeriodAdjustment.fromJson(periodeKey, doc.data()));
  }

  /// Saves Admin kas-masuk adjustment/correction for [periodeKey].
  static Future<void> savePeriodAdjustment({
    required String periodeKey,
    required int nominalKoreksi,
    required String catatan,
    required String adminIdentifier,
  }) async {
    await _db.collection('kas_adjustments').doc(periodeKey).set({
      'periode': periodeKey,
      'nominalKoreksi': nominalKoreksi,
      'catatan': catatan.trim(),
      'updatedBy': adminIdentifier,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Resets kas payment & adjustment data for [onlyPeriode], or all periods if `null`.
  static Future<int> resetKasData({KasPeriod? onlyPeriode}) async {
    int deletedCount = 0;

    Future<void> deleteDocs(
        List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) async {
      for (int i = 0; i < docs.length; i += 400) {
        final chunk =
            docs.sublist(i, i + 400 > docs.length ? docs.length : i + 400);
        final batch = _db.batch();
        for (final doc in chunk) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        deletedCount += chunk.length;
      }
    }

    if (onlyPeriode != null) {
      final paymentsSnap = await _db
          .collection('kas_payments')
          .where('periode', isEqualTo: onlyPeriode.key)
          .get();
      await deleteDocs(paymentsSnap.docs);
      await _db.collection('kas_adjustments').doc(onlyPeriode.key).delete();
      return deletedCount;
    }

    final allPayments = await _db.collection('kas_payments').get();
    await deleteDocs(allPayments.docs);
    final allAdjustments = await _db.collection('kas_adjustments').get();
    await deleteDocs(allAdjustments.docs);
    final profiles = await _db.collection('user_profiles').get();
    for (final doc in profiles.docs) {
      await doc.reference.set({
        'manualUnpaidMonths': <String>[],
        'excludedKasMonths': <String>[],
      }, SetOptions(merge: true));
    }
    return deletedCount;
  }

  /// Deletes all user-account & kas documents associated with [memberId].
  static Future<void> deleteMemberLinkedUserData(String memberId) async {
    Future<void> deleteMatching(String collection, String field) async {
      final snap = await _db
          .collection(collection)
          .where(field, isEqualTo: memberId)
          .get();
      for (final doc in snap.docs) {
        await doc.reference.delete();
      }
    }

    await _db.collection('user_profiles').doc(memberId).delete();
    await deleteMatching('phone_lookup', 'uid');
    await deleteMatching('email_lookup', 'uid');
    await deleteMatching('kas_payments', 'uid');
  }

  /// Removes orphan/duplicate `user_profiles` that no longer have an active `iwapi` member.
  static Future<int> cleanupOrphanUserProfiles(
    List<AppUserAccount> orphans,
  ) async {
    int removed = 0;
    for (final orphan in orphans) {
      await deleteMemberLinkedUserData(orphan.uid);
      removed++;
    }
    return removed;
  }

  /// Updates per-user monthly kas status (Belum Bayar, Sudah Bayar, or Tidak Ditagih).
  static Future<void> saveUserMonthlyKasStates({
    required AppUserAccount user,
    required List<String> manualUnpaidMonths,
    required List<String> excludedKasMonths,
    required List<String> markPaidMonths,
    required List<String> removePaymentMonths,
    required int nominalBulanan,
    required String adminIdentifier,
  }) async {
    await _db.collection('user_profiles').doc(user.uid).set({
      'manualUnpaidMonths': manualUnpaidMonths.toSet().toList(),
      'excludedKasMonths': excludedKasMonths.toSet().toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    for (final key in removePaymentMonths) {
      final docId = paymentDocId(key, user.uid);
      await _db.collection('kas_payments').doc(docId).delete();
    }

    for (final key in markPaidMonths) {
      final periode = KasPeriod.fromKey(key);
      await markPaidManually(
        user: user,
        periode: periode,
        nominal: nominalBulanan,
        adminIdentifier: adminIdentifier,
      );
    }
  }
}

/// Result of 1-to-1 reconciliation between active `iwapi` members and `user_profiles`.
class ReconciledUsersResult {
  const ReconciledUsersResult({
    required this.validUsers,
    required this.orphanUsers,
  });

  final List<AppUserAccount> validUsers;
  final List<AppUserAccount> orphanUsers;
}

/// Enforces `1 user = 1 anggota`: matches each active `iwapi` document to at most
/// one unique `user_profiles` account, separating unlinked/duplicate records into [orphanUsers].
ReconciledUsersResult reconcileUsersWithMembers({
  required List<QueryDocumentSnapshot<Map<String, dynamic>>> memberDocs,
  required List<AppUserAccount> registeredUsers,
}) {
  final memberIds = <String>{};
  final memberPhones = <String, String>{};
  for (final doc in memberDocs) {
    memberIds.add(doc.id);
    final noHp = doc.data()['noHp']?.toString() ?? '';
    final digits = noHp.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isNotEmpty) {
      final norm = digits.startsWith('0')
          ? '62${digits.substring(1)}'
          : (digits.startsWith('8') ? '62$digits' : digits);
      if (norm.length >= 9) {
        memberPhones[norm] = doc.id;
      }
    }
  }

  final validUsers = <AppUserAccount>[];
  final orphanUsers = <AppUserAccount>[];
  final claimedMemberIds = <String>{};
  final claimedPhones = <String>{};

  String normPhone(String raw) {
    final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return '';
    if (d.startsWith('0')) return '62${d.substring(1)}';
    if (d.startsWith('8')) return '62$d';
    return d;
  }

  // Pass 1: exact 1-to-1 match by uid == iwapi doc id.
  final remaining = <AppUserAccount>[];
  for (final user in registeredUsers) {
    if (memberIds.contains(user.uid) && !claimedMemberIds.contains(user.uid)) {
      claimedMemberIds.add(user.uid);
      final p = normPhone(user.telepon);
      if (p.isNotEmpty) claimedPhones.add(p);
      validUsers.add(user);
    } else {
      remaining.add(user);
    }
  }

  // Pass 2: match remaining users to unlinked iwapi members by normalized phone (max 1 per member).
  for (final user in remaining) {
    final p = normPhone(user.telepon);
    final linkedMemberId = p.isNotEmpty ? memberPhones[p] : null;
    if (linkedMemberId != null &&
        !claimedMemberIds.contains(linkedMemberId) &&
        !claimedPhones.contains(p)) {
      claimedMemberIds.add(linkedMemberId);
      claimedPhones.add(p);
      validUsers.add(user);
    } else {
      orphanUsers.add(user);
    }
  }

  validUsers.sort(
    (a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()),
  );
  return ReconciledUsersResult(
    validUsers: validUsers,
    orphanUsers: orphanUsers,
  );
}

/// Compact status chip shared across User and Admin Kas dashboards.
class KasStatusChip extends StatelessWidget {
  const KasStatusChip({super.key, required this.status});

  final KasStatus status;

  @override
  Widget build(BuildContext context) {
    final c = status.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 13.5, color: c),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable dialog for previewing an uploaded payment proof image cleanly.
void showKasProofDialog(
  BuildContext context, {
  required String title,
  required String buktiUrl,
  String? subtitle,
}) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    const Icon(
                      Icons.receipt_long_rounded,
                      size: 19,
                      color: AppTheme.primaryBlue,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (subtitle != null && subtitle.isNotEmpty)
                            Text(
                              subtitle,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.lato(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: AppTheme.textSecondary,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Container(
                  width: double.infinity,
                  height: 240,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.borderLight),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: PengurusPhotoImage(
                      fotoUrl: buktiUrl,
                      fit: BoxFit.contain,
                      fallback: Center(
                        child: Text(
                          'Bukti pembayaran tidak tersedia.',
                          style: GoogleFonts.lato(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
