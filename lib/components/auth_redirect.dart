import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:iwapi_beji/components/Navbar/NavbarAdmin.dart';
import 'package:iwapi_beji/components/Navbar/NavbarUser.dart';

const String adminEmail = 'iwapi@gmail.com';

/// Resolves the initial Firebase Auth user once persistence finishes loading.
Future<User?> resolveCurrentUser() async {
  final current = FirebaseAuth.instance.currentUser;
  if (current != null) return current;

  try {
    return await FirebaseAuth.instance
        .authStateChanges()
        .first
        .timeout(const Duration(seconds: 2));
  } catch (_) {
    return FirebaseAuth.instance.currentUser;
  }
}

/// Returns the appropriate home page widget for [user], or `null` if signed out.
Widget? homePageForUser(User? user) {
  if (user == null) return null;
  return user.email == adminEmail
      ? const NavbarPageAdmin()
      : const NavbarPageUser();
}
