import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:iwapi_beji/components/auth_redirect.dart';
import 'package:whatsapp_unilink/whatsapp_unilink.dart';

/// Synthetic domain used by Firebase Auth when a user registers with phone only.
const String kSyntheticAuthDomain = 'iwapibeji.app';

/// Builds a synthetic Firebase Auth email for phone-only accounts.
String buildSyntheticAuthEmail(String normalizedPhone) {
  return '$normalizedPhone@$kSyntheticAuthDomain';
}

/// Returns `true` when [email] is a generated phone-only auth identifier.
bool isSyntheticAuthEmail(String email) {
  return email.trim().toLowerCase().endsWith('@$kSyntheticAuthDomain');
}

/// Normalizes Indonesian and international phone numbers to digits starting with `62` when local.
String normalizePhoneNumber(String input) {
  final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  if (digits.startsWith('0')) {
    return '62${digits.substring(1)}';
  }
  if (digits.startsWith('8')) {
    return '62$digits';
  }
  return digits;
}

/// Returns `true` when [input] looks like a valid phone number (>= 9 digits).
bool isValidPhoneNumber(String input) {
  final normalized = normalizePhoneNumber(input);
  return normalized.length >= 9 && normalized.length <= 16;
}

/// Builds a `https://wa.me/<digits>` URI via `whatsapp_unilink`, optionally pre-filling [text].
Uri? buildWhatsAppUri(String rawPhone, {String? text}) {
  final normalized = normalizePhoneNumber(rawPhone);
  if (normalized.length < 9) return null;
  final trimmedText = text?.trim() ?? '';
  return WhatsAppUnilink(
    phoneNumber: '+$normalized',
    text: trimmedText.isEmpty ? null : trimmedText,
  ).asUri();
}

/// Builds a native `whatsapp://send?phone=<digits>` URI for mobile apps, optionally pre-filling [text].
Uri? buildWhatsAppSchemeUri(String rawPhone, {String? text}) {
  final normalized = normalizePhoneNumber(rawPhone);
  if (normalized.length < 9) return null;
  final trimmedText = text?.trim() ?? '';
  return Uri(
    scheme: 'whatsapp',
    host: 'send',
    queryParameters: <String, String>{
      'phone': normalized,
      if (trimmedText.isNotEmpty) 'text': trimmedText,
    },
  );
}

String _extractAuthEmail(Map<String, dynamic> data) {
  final authEmail = data['authEmail']?.toString().trim() ?? '';
  if (authEmail.isNotEmpty) return authEmail;
  return data['email']?.toString().trim() ?? '';
}

/// Resolves candidate Firebase Auth emails from either an email string or a registered phone number.
Future<List<String>> resolveAuthEmailCandidates(String identifier) async {
  final trimmed = identifier.trim();
  if (trimmed.isEmpty) return const <String>[];

  final firestore = FirebaseFirestore.instance;
  final candidates = <String>[];

  void addCandidate(String value) {
    final clean = value.trim();
    if (clean.isNotEmpty && !candidates.contains(clean)) {
      candidates.add(clean);
    }
  }

  if (trimmed.contains('@')) {
    final lowerEmail = trimmed.toLowerCase();

    final lookupDoc =
        await firestore.collection('email_lookup').doc(lowerEmail).get();
    final lookupData = lookupDoc.data();
    if (lookupData != null) {
      addCandidate(_extractAuthEmail(lookupData));
    }

    final byLower = await firestore
        .collection('user_profiles')
        .where('emailLower', isEqualTo: lowerEmail)
        .limit(1)
        .get();
    if (byLower.docs.isNotEmpty) {
      addCandidate(_extractAuthEmail(byLower.docs.first.data()));
    }

    final byExact = await firestore
        .collection('user_profiles')
        .where('email', isEqualTo: trimmed)
        .limit(1)
        .get();
    if (byExact.docs.isNotEmpty) {
      addCandidate(_extractAuthEmail(byExact.docs.first.data()));
    }

    addCandidate(trimmed);
    return candidates;
  }

  final normalized = normalizePhoneNumber(trimmed);
  if (normalized.isEmpty) return const <String>[];

  final lookupDoc =
      await firestore.collection('phone_lookup').doc(normalized).get();
  final lookupData = lookupDoc.data();
  if (lookupData != null) {
    addCandidate(_extractAuthEmail(lookupData));
  }

  final byNormalized = await firestore
      .collection('user_profiles')
      .where('teleponNormalized', isEqualTo: normalized)
      .limit(1)
      .get();
  if (byNormalized.docs.isNotEmpty) {
    final data = byNormalized.docs.first.data();
    addCandidate(_extractAuthEmail(data));
    addCandidate(data['email']?.toString() ?? '');
  }

  final byRaw = await firestore
      .collection('user_profiles')
      .where('telepon', isEqualTo: trimmed)
      .limit(1)
      .get();
  if (byRaw.docs.isNotEmpty) {
    final data = byRaw.docs.first.data();
    addCandidate(_extractAuthEmail(data));
    addCandidate(data['email']?.toString() ?? '');
  }

  return candidates;
}

/// Resolves the primary Firebase Auth email from either an email string or a registered phone number.
Future<String?> resolveEmailFromIdentifier(String identifier) async {
  final candidates = await resolveAuthEmailCandidates(identifier);
  if (candidates.isEmpty) return null;
  return candidates.first;
}

/// Validates after Firebase Auth login that [identifier] matches the user's latest profile email/phone.
Future<String?> validateIdentifierAgainstUserProfile({
  required String uid,
  required String authEmail,
  required String identifier,
}) async {
  final trimmed = identifier.trim();
  if (trimmed.isEmpty) return null;

  final firestore = FirebaseFirestore.instance;
  final profileSnap = await firestore.collection('user_profiles').doc(uid).get();
  final data = profileSnap.data();
  final memberSnap = await firestore.collection('iwapi').doc(uid).get();

  // Enforce 1 user = 1 active anggota: reject deleted or unlinked non-admin accounts.
  if (data == null) {
    return 'Akun ini sudah tidak terdaftar sebagai anggota aktif IWAPI Beji.';
  }

  if (!memberSnap.exists) {
    final userPhoneNorm =
        normalizePhoneNumber((data['telepon'] ?? '').toString());
    bool matchedByPhone = false;
    if (userPhoneNorm.isNotEmpty) {
      final allMembers = await firestore.collection('iwapi').get();
      for (final m in allMembers.docs) {
        final mPhone = normalizePhoneNumber(
          (m.data()['noHp'] ?? '').toString(),
        );
        if (mPhone.isNotEmpty && mPhone == userPhoneNorm) {
          matchedByPhone = true;
          break;
        }
      }
    }
    if (!matchedByPhone) {
      return 'Data anggota akun ini tidak ditemukan atau telah dihapus Admin.';
    }
  }

  if (trimmed.contains('@')) {
    final enteredLower = trimmed.toLowerCase();
    final rawProfileEmail = (data['email'] ?? '').toString().trim();
    final currentEmailLower =
        (rawProfileEmail == '-' ? '' : rawProfileEmail).toLowerCase();

    if (currentEmailLower != enteredLower && data.containsKey('email')) {
      return 'Email akun telah diperbarui. Silakan masuk menggunakan email atau nomor HP terbaru Anda.';
    }
  } else {
    final enteredNormalized = normalizePhoneNumber(trimmed);
    final currentNormalized =
        (data['teleponNormalized'] ?? '').toString().trim();
    if (currentNormalized.isNotEmpty &&
        currentNormalized != enteredNormalized) {
      return 'Nomor HP akun telah diperbarui. Silakan masuk menggunakan nomor HP atau email terbaru Anda.';
    }
  }

  // Keep lookup authEmail in sync if Firebase Auth's own email was verified & updated.
  final storedAuthEmail = (data['authEmail'] ?? '').toString().trim();
  if (authEmail.trim().isNotEmpty && storedAuthEmail != authEmail.trim()) {
    final rawPhone = (data['telepon'] ?? '').toString().trim();
    final rawEmail = (data['email'] ?? '').toString().trim();
    await firestore.collection('user_profiles').doc(uid).set({
      'authEmail': authEmail.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await syncLoginLookups(
      uid: uid,
      authEmail: authEmail.trim(),
      rawPhone: rawPhone,
      displayEmail: rawEmail,
      syncEmailLookup: true,
    );
  }

  return null;
}

Future<bool> _isActiveLookupConflict({
  required FirebaseFirestore firestore,
  required String ownerUid,
  required String uid,
  String? reclaimFromUid,
}) async {
  final cleanOwner = ownerUid.trim();
  if (cleanOwner.isEmpty || cleanOwner == uid) return false;
  final cleanReclaim = (reclaimFromUid ?? '').trim();
  if (cleanReclaim.isNotEmpty && cleanOwner == cleanReclaim) return false;

  // Reclaim stale/orphan lookup entries whose profile document was deleted.
  final ownerProfile =
      await firestore.collection('user_profiles').doc(cleanOwner).get();
  return ownerProfile.exists;
}

Future<void> _deleteStaleLookupDocs({
  required FirebaseFirestore firestore,
  required String collection,
  required String ownerUid,
  required String keepDocId,
}) async {
  final snap = await firestore
      .collection(collection)
      .where('uid', isEqualTo: ownerUid)
      .get();
  for (final doc in snap.docs) {
    if (doc.id != keepDocId) {
      await doc.reference.delete();
    }
  }
}

/// Syncs `phone_lookup` and optionally `email_lookup` so only the latest phone/email can log in.
Future<void> syncLoginLookups({
  required String uid,
  required String authEmail,
  required String rawPhone,
  String? displayEmail,
  String? previousPhone,
  String? previousEmail,
  bool syncEmailLookup = true,
  String? reclaimFromUid,
  bool allowUnchangedOwnPhone = false,
}) async {
  final firestore = FirebaseFirestore.instance;
  final cleanAuthEmail = authEmail.trim();
  final cleanReclaimUid = (reclaimFromUid ?? '').trim();
  final normalizedPhone = normalizePhoneNumber(rawPhone);
  final rawCleanEmail = (displayEmail ?? '').trim();
  final cleanEmailLower =
      (rawCleanEmail == '-' || isSyntheticAuthEmail(rawCleanEmail))
          ? ''
          : rawCleanEmail.toLowerCase();

  // Check collisions before deleting old lookup entries.
  final isOwnUnchangedPhone = allowUnchangedOwnPhone &&
      normalizedPhone.isNotEmpty &&
      normalizedPhone == normalizePhoneNumber(previousPhone ?? '');
  if (normalizedPhone.isNotEmpty && !isOwnUnchangedPhone) {
    final phoneDoc =
        await firestore.collection('phone_lookup').doc(normalizedPhone).get();
    final ownerUid = phoneDoc.data()?['uid']?.toString().trim() ?? '';
    if (phoneDoc.exists &&
        await _isActiveLookupConflict(
          firestore: firestore,
          ownerUid: ownerUid,
          uid: uid,
          reclaimFromUid: cleanReclaimUid,
        )) {
      throw StateError('Nomor HP sudah digunakan oleh akun lain.');
    }
  }

  if (syncEmailLookup && cleanEmailLower.isNotEmpty) {
    final emailDoc =
        await firestore.collection('email_lookup').doc(cleanEmailLower).get();
    final ownerUid = emailDoc.data()?['uid']?.toString().trim() ?? '';
    if (emailDoc.exists &&
        await _isActiveLookupConflict(
          firestore: firestore,
          ownerUid: ownerUid,
          uid: uid,
          reclaimFromUid: cleanReclaimUid,
        )) {
      throw StateError('Email sudah digunakan oleh akun lain.');
    }

    final existingProfiles = await firestore
        .collection('user_profiles')
        .where('emailLower', isEqualTo: cleanEmailLower)
        .limit(3)
        .get();
    for (final doc in existingProfiles.docs) {
      if (doc.id != uid && doc.id != cleanReclaimUid) {
        throw StateError('Email sudah digunakan oleh akun lain.');
      }
    }
  }

  // Remove stale phone_lookup records belonging to this uid (or migrated oldUid).
  await _deleteStaleLookupDocs(
    firestore: firestore,
    collection: 'phone_lookup',
    ownerUid: uid,
    keepDocId: normalizedPhone,
  );
  if (cleanReclaimUid.isNotEmpty && cleanReclaimUid != uid) {
    await _deleteStaleLookupDocs(
      firestore: firestore,
      collection: 'phone_lookup',
      ownerUid: cleanReclaimUid,
      keepDocId: normalizedPhone,
    );
  }

  final oldNormalizedPhone = normalizePhoneNumber(previousPhone ?? '');
  if (oldNormalizedPhone.isNotEmpty && oldNormalizedPhone != normalizedPhone) {
    final oldDoc = await firestore
        .collection('phone_lookup')
        .doc(oldNormalizedPhone)
        .get();
    final ownerUid = oldDoc.data()?['uid']?.toString().trim() ?? '';
    if (oldDoc.exists &&
        (ownerUid.isEmpty ||
            ownerUid == uid ||
            (cleanReclaimUid.isNotEmpty && ownerUid == cleanReclaimUid))) {
      await oldDoc.reference.delete();
    }
  }

  if (normalizedPhone.isNotEmpty) {
    await firestore.collection('phone_lookup').doc(normalizedPhone).set({
      'uid': uid,
      'email': cleanAuthEmail,
      'authEmail': cleanAuthEmail,
      'telepon': rawPhone.trim(),
      'teleponNormalized': normalizedPhone,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  if (!syncEmailLookup) return;

  // Remove stale email_lookup records belonging to this uid (or migrated oldUid).
  await _deleteStaleLookupDocs(
    firestore: firestore,
    collection: 'email_lookup',
    ownerUid: uid,
    keepDocId: cleanEmailLower,
  );
  if (cleanReclaimUid.isNotEmpty && cleanReclaimUid != uid) {
    await _deleteStaleLookupDocs(
      firestore: firestore,
      collection: 'email_lookup',
      ownerUid: cleanReclaimUid,
      keepDocId: cleanEmailLower,
    );
  }

  final oldEmailLower = (previousEmail ?? '').trim().toLowerCase();
  if (oldEmailLower.isNotEmpty &&
      oldEmailLower != '-' &&
      oldEmailLower != cleanEmailLower) {
    final oldDoc =
        await firestore.collection('email_lookup').doc(oldEmailLower).get();
    final ownerUid = oldDoc.data()?['uid']?.toString().trim() ?? '';
    if (oldDoc.exists &&
        (ownerUid.isEmpty ||
            ownerUid == uid ||
            (cleanReclaimUid.isNotEmpty && ownerUid == cleanReclaimUid))) {
      await oldDoc.reference.delete();
    }
  }

  if (cleanEmailLower.isNotEmpty) {
    await firestore.collection('email_lookup').doc(cleanEmailLower).set({
      'uid': uid,
      'email': cleanEmailLower,
      'authEmail': cleanAuthEmail,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

/// Checks that [rawPhone] is not already used by another `iwapi` member (`1 user = 1 data`).
Future<void> ensureUniquePhoneForMember(
  String rawPhone, {
  String? excludeDocId,
}) async {
  final normalized = normalizePhoneNumber(rawPhone);
  if (normalized.isEmpty) return;

  final firestore = FirebaseFirestore.instance;
  final members = await firestore.collection('iwapi').get();
  for (final doc in members.docs) {
    if (excludeDocId != null && doc.id == excludeDocId) continue;
    final existingNorm = normalizePhoneNumber(
      (doc.data()['noHp'] ?? '').toString(),
    );
    if (existingNorm.isNotEmpty && existingNorm == normalized) {
      throw StateError(
        'Nomor HP sudah terdaftar pada anggota lain (1 user = 1 data).',
      );
    }
  }
}

/// Validates [newPhone] for member [uid] (`1 user = 1 data`) while allowing
/// the member's own unchanged phone and returning any unlinked orphan `iwapi`
/// duplicates (without an active `user_profiles` doc) to consolidate onto [uid].
Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
    findReclaimableDuplicateMembers({
  required String uid,
  required String newPhone,
  required String previousPhone,
}) async {
  final newNorm = normalizePhoneNumber(newPhone);
  final prevNorm = normalizePhoneNumber(previousPhone);
  if (newNorm.isEmpty) return const [];

  final firestore = FirebaseFirestore.instance;
  final members = await firestore.collection('iwapi').get();
  final reclaimable = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
  final isOwnUnchangedPhone = prevNorm.isNotEmpty && newNorm == prevNorm;

  for (final doc in members.docs) {
    if (doc.id == uid) continue;
    final existingNorm = normalizePhoneNumber(
      (doc.data()['noHp'] ?? '').toString(),
    );
    if (existingNorm.isEmpty || existingNorm != newNorm) continue;

    final linkedProfile =
        await firestore.collection('user_profiles').doc(doc.id).get();
    if (!linkedProfile.exists && isOwnUnchangedPhone) {
      reclaimable.add(doc);
      continue;
    }

    if (isOwnUnchangedPhone) {
      // User kept their own current phone number (e.g. only updating photo/profile).
      continue;
    }

    throw StateError(
      'Nomor HP sudah terdaftar pada anggota lain (1 user = 1 data).',
    );
  }

  return reclaimable;
}

/// Stores or updates the phone-to-email index in Firestore for phone login & password reset.
Future<void> upsertPhoneLookup({
  required String uid,
  required String email,
  required String rawPhone,
}) async {
  await syncLoginLookups(
    uid: uid,
    authEmail: email,
    rawPhone: rawPhone,
    syncEmailLookup: false,
  );
}

Future<FirebaseAuth> _getSecondaryAuth() async {
  FirebaseApp secondaryApp;
  const appName = 'adminUserCreator';
  final existing = Firebase.apps.where((app) => app.name == appName);
  if (existing.isNotEmpty) {
    secondaryApp = existing.first;
  } else {
    secondaryApp = await Firebase.initializeApp(
      name: appName,
      options: Firebase.app().options,
    );
  }
  return FirebaseAuth.instanceFor(app: secondaryApp);
}

/// Validates email & phone uniqueness for Admin-created user accounts.
Future<void> ensureUniqueAccountCredentials({
  required String rawPhone,
  required String enteredEmail,
  String? excludeDocId,
}) async {
  await ensureUniquePhoneForMember(rawPhone, excludeDocId: excludeDocId);

  final firestore = FirebaseFirestore.instance;
  final normalizedPhone = normalizePhoneNumber(rawPhone);
  if (normalizedPhone.isNotEmpty) {
    final phoneDoc =
        await firestore.collection('phone_lookup').doc(normalizedPhone).get();
    final ownerUid = phoneDoc.data()?['uid']?.toString().trim() ?? '';
    if (phoneDoc.exists &&
        ownerUid.isNotEmpty &&
        ownerUid != excludeDocId) {
      throw StateError('Nomor HP sudah terdaftar pada akun lain.');
    }
  }

  final cleanEmail = enteredEmail.trim().toLowerCase();
  if (cleanEmail.isNotEmpty) {
    final emailDoc =
        await firestore.collection('email_lookup').doc(cleanEmail).get();
    final ownerUid = emailDoc.data()?['uid']?.toString().trim() ?? '';
    if (emailDoc.exists && ownerUid.isNotEmpty && ownerUid != excludeDocId) {
      throw StateError('Email sudah digunakan oleh akun lain.');
    }
    final byEmailProfile = await firestore
        .collection('user_profiles')
        .where('emailLower', isEqualTo: cleanEmail)
        .limit(2)
        .get();
    for (final doc in byEmailProfile.docs) {
      if (doc.id != excludeDocId) {
        throw StateError('Email sudah digunakan oleh akun lain.');
      }
    }
  }
}

/// Creates a real Firebase Auth user on a secondary FirebaseApp so the Admin stays signed in.
Future<String> createAuthUserByAdmin({
  required String rawPhone,
  required String enteredEmail,
  required String password,
  required String displayName,
}) async {
  final normalizedPhone = normalizePhoneNumber(rawPhone);
  final cleanEmail = enteredEmail.trim();
  final effectiveAuthEmail = cleanEmail.isNotEmpty
      ? cleanEmail
      : buildSyntheticAuthEmail(normalizedPhone);

  final secondaryAuth = await _getSecondaryAuth();
  try {
    final credential = await secondaryAuth.createUserWithEmailAndPassword(
      email: effectiveAuthEmail,
      password: password,
    );
    final createdUser = credential.user;
    if (createdUser == null) {
      throw StateError('Gagal membuat akun Firebase Auth.');
    }
    if (displayName.trim().isNotEmpty) {
      try {
        await createdUser.updateDisplayName(displayName.trim());
      } catch (_) {}
    }
    return createdUser.uid;
  } finally {
    try {
      await secondaryAuth.signOut();
    } catch (_) {}
  }
}

/// Updates an existing user's Firebase Auth password using secondary auth (Admin stays signed in).
Future<void> updateUserPasswordByAdmin({
  required String authEmail,
  required String currentPassword,
  required String newPassword,
}) async {
  final secondaryAuth = await _getSecondaryAuth();
  try {
    final cred = await secondaryAuth.signInWithEmailAndPassword(
      email: authEmail.trim(),
      password: currentPassword,
    );
    final targetUser = cred.user;
    if (targetUser == null) {
      throw StateError('Akun pengguna tidak ditemukan.');
    }
    await targetUser.updatePassword(newPassword);
  } finally {
    try {
      await secondaryAuth.signOut();
    } catch (_) {}
  }
}

/// Summary of an account resolved by phone number for quick password reset.
class PhoneResetTarget {
  const PhoneResetTarget({
    required this.oldUid,
    required this.nama,
    required this.telepon,
    required this.displayEmail,
    required this.authEmail,
    required this.isAdmin,
  });

  final String oldUid;
  final String nama;
  final String telepon;
  final String displayEmail;
  final String authEmail;
  final bool isAdmin;
}

/// Finds an account by [rawPhone] from `phone_lookup` / `user_profiles`.
Future<PhoneResetTarget?> lookupAccountForPhoneReset(String rawPhone) async {
  final normalized = normalizePhoneNumber(rawPhone);
  if (normalized.length < 9) return null;

  final firestore = FirebaseFirestore.instance;
  String oldUid = '';
  String authEmail = '';
  Map<String, dynamic>? profileData;

  final lookupDoc =
      await firestore.collection('phone_lookup').doc(normalized).get();
  final lookupData = lookupDoc.data();
  if (lookupData != null) {
    oldUid = (lookupData['uid'] ?? '').toString().trim();
    authEmail = _extractAuthEmail(lookupData);
  }

  if (oldUid.isNotEmpty) {
    final pSnap = await firestore.collection('user_profiles').doc(oldUid).get();
    if (pSnap.exists) {
      profileData = pSnap.data();
    }
  }

  if (profileData == null) {
    final byNormalized = await firestore
        .collection('user_profiles')
        .where('teleponNormalized', isEqualTo: normalized)
        .limit(1)
        .get();
    if (byNormalized.docs.isNotEmpty) {
      oldUid = byNormalized.docs.first.id;
      profileData = byNormalized.docs.first.data();
    }
  }

  if (profileData == null) {
    final byRaw = await firestore
        .collection('user_profiles')
        .where('telepon', isEqualTo: rawPhone.trim())
        .limit(1)
        .get();
    if (byRaw.docs.isNotEmpty) {
      oldUid = byRaw.docs.first.id;
      profileData = byRaw.docs.first.data();
    }
  }

  if (oldUid.isEmpty && authEmail.isEmpty) return null;

  final nama = (profileData?['nama'] ?? '').toString().trim();
  final telepon = (profileData?['telepon'] ?? rawPhone).toString().trim();
  final rawDisplayEmail = (profileData?['email'] ?? '').toString().trim();
  final displayEmail =
      isSyntheticAuthEmail(rawDisplayEmail) ? '' : rawDisplayEmail;
  final resolvedAuthEmail =
      authEmail.isNotEmpty ? authEmail : _extractAuthEmail(profileData ?? {});
  final isAdmin =
      resolvedAuthEmail.toLowerCase() == adminEmail.toLowerCase() ||
          displayEmail.toLowerCase() == adminEmail.toLowerCase();

  return PhoneResetTarget(
    oldUid: oldUid,
    nama: nama.isEmpty ? 'Anggota IWAPI' : nama,
    telepon: telepon,
    displayEmail: displayEmail,
    authEmail: resolvedAuthEmail,
    isAdmin: isAdmin,
  );
}

Future<void> _migrateUserUidAndCredentials({
  required FirebaseFirestore firestore,
  required String oldUid,
  required String newUid,
  required String newAuthEmail,
  required String rawPhone,
  required String nama,
  required String displayEmail,
}) async {
  final normPhone = normalizePhoneNumber(rawPhone);
  final cleanDisplayEmail =
      isSyntheticAuthEmail(displayEmail) ? '' : displayEmail.trim();
  final cleanEmailLower = cleanDisplayEmail.toLowerCase();

  Map<String, dynamic> profileData = <String, dynamic>{};
  if (oldUid.isNotEmpty) {
    final oldProfileSnap =
        await firestore.collection('user_profiles').doc(oldUid).get();
    if (oldProfileSnap.exists && oldProfileSnap.data() != null) {
      profileData = Map<String, dynamic>.from(oldProfileSnap.data()!);
    }
  }

  final resolvedPhone =
      (profileData['telepon']?.toString().trim().isNotEmpty ?? false)
          ? profileData['telepon'].toString().trim()
          : rawPhone.trim();

  // Reclaim lookup entries first so a genuine third-party conflict fails cleanly before mutating profiles.
  await syncLoginLookups(
    uid: newUid,
    authEmail: newAuthEmail,
    rawPhone: resolvedPhone,
    displayEmail: cleanDisplayEmail,
    previousPhone: rawPhone,
    previousEmail: cleanDisplayEmail,
    syncEmailLookup: true,
    reclaimFromUid: oldUid,
  );

  profileData['uid'] = newUid;
  profileData['nama'] =
      (profileData['nama']?.toString().trim().isNotEmpty ?? false)
          ? profileData['nama']
          : nama;
  profileData['telepon'] = resolvedPhone;
  profileData['teleponNormalized'] = normPhone;
  profileData['email'] = cleanDisplayEmail;
  profileData['emailLower'] = cleanEmailLower;
  profileData['authEmail'] = newAuthEmail;
  profileData['isManualMember'] = false;
  profileData['hasAuthAccount'] = true;
  profileData['updatedAt'] = FieldValue.serverTimestamp();
  profileData.putIfAbsent('ranting', () => 'Ranting Beji');
  profileData.putIfAbsent('createdAt', () => FieldValue.serverTimestamp());

  await firestore
      .collection('user_profiles')
      .doc(newUid)
      .set(profileData, SetOptions(merge: true));

  if (oldUid.isNotEmpty && newUid != oldUid) {
    final oldMemberSnap = await firestore.collection('iwapi').doc(oldUid).get();
    if (oldMemberSnap.exists && oldMemberSnap.data() != null) {
      final memberData = Map<String, dynamic>.from(oldMemberSnap.data()!);
      memberData['id'] = newUid;
      await firestore
          .collection('iwapi')
          .doc(newUid)
          .set(memberData, SetOptions(merge: true));
      await oldMemberSnap.reference.delete();
    } else if (normPhone.isNotEmpty) {
      // Fallback: if the user's iwapi doc used a legacy/unlinked doc ID, migrate it onto newUid.
      final allMembers = await firestore.collection('iwapi').get();
      for (final m in allMembers.docs) {
        if (m.id == newUid) continue;
        final mNorm = normalizePhoneNumber((m.data()['noHp'] ?? '').toString());
        if (mNorm != normPhone) continue;
        final linkedProfile =
            await firestore.collection('user_profiles').doc(m.id).get();
        if (!linkedProfile.exists) {
          final memberData = Map<String, dynamic>.from(m.data());
          memberData['id'] = newUid;
          await firestore
              .collection('iwapi')
              .doc(newUid)
              .set(memberData, SetOptions(merge: true));
          await m.reference.delete();
          break;
        }
      }
    }

    final oldPayments = await firestore
        .collection('kas_payments')
        .where('uid', isEqualTo: oldUid)
        .get();
    for (final pDoc in oldPayments.docs) {
      final pData = Map<String, dynamic>.from(pDoc.data());
      final periode = (pData['periode'] ?? '').toString().trim();
      if (periode.isNotEmpty) {
        final newDocId = '${periode}_$newUid';
        pData['id'] = newDocId;
        pData['uid'] = newUid;
        await firestore
            .collection('kas_payments')
            .doc(newDocId)
            .set(pData, SetOptions(merge: true));
      }
      await pDoc.reference.delete();
    }

    await firestore.collection('user_profiles').doc(oldUid).delete();
  }
}

/// Resets a regular user's password directly using only their phone number + new password.
Future<void> resetPasswordByPhoneDirect({
  required PhoneResetTarget target,
  required String newPassword,
}) async {
  if (target.isAdmin) {
    throw StateError(
      'Reset password Admin dilakukan lewat email verifikasi resmi.',
    );
  }
  final normPhone = normalizePhoneNumber(target.telepon);
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final newAuthEmail = '${normPhone}_$stamp@$kSyntheticAuthDomain';

  final credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
    email: newAuthEmail,
    password: newPassword,
  );
  final createdUser = credential.user;
  if (createdUser == null) {
    throw StateError('Gagal membuat kredensial password baru.');
  }

  try {
    try {
      await createdUser.updateDisplayName(target.nama);
    } catch (_) {}

    await _migrateUserUidAndCredentials(
      firestore: FirebaseFirestore.instance,
      oldUid: target.oldUid,
      newUid: createdUser.uid,
      newAuthEmail: newAuthEmail,
      rawPhone: target.telepon,
      nama: target.nama,
      displayEmail: target.displayEmail,
    );
  } catch (e) {
    try {
      await createdUser.delete();
    } catch (_) {}
    rethrow;
  } finally {
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }
}

/// Allows Admin to reset any non-admin user's password directly without needing old password.
Future<void> resetUserPasswordDirectlyByAdmin({
  required String oldUid,
  required String nama,
  required String rawPhone,
  required String displayEmail,
  required String newPassword,
}) async {
  final normPhone = normalizePhoneNumber(rawPhone);
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final newAuthEmail = '${normPhone}_$stamp@$kSyntheticAuthDomain';

  final secondaryAuth = await _getSecondaryAuth();
  String newUid;
  try {
    final credential = await secondaryAuth.createUserWithEmailAndPassword(
      email: newAuthEmail,
      password: newPassword,
    );
    final createdUser = credential.user;
    if (createdUser == null) {
      throw StateError('Gagal memperbarui kredensial password.');
    }
    newUid = createdUser.uid;
    try {
      await createdUser.updateDisplayName(nama);
    } catch (_) {}
  } finally {
    try {
      await secondaryAuth.signOut();
    } catch (_) {}
  }

  await _migrateUserUidAndCredentials(
    firestore: FirebaseFirestore.instance,
    oldUid: oldUid,
    newUid: newUid,
    newAuthEmail: newAuthEmail,
    rawPhone: rawPhone,
    nama: nama,
    displayEmail: displayEmail,
  );
}
