import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Thin wrapper around the Google + Facebook SDKs. It only obtains the
/// provider token (ID token for Google, access token for Facebook) — the
/// backend does the real verification and login. Returns null when the user
/// cancels, or throws a readable message on error.
///
/// Google sign-in ALSO signs the user into Firebase Auth (project BDTuition,
/// bdtuition-7015b) with the same Google credential, so Firebase Auth is a
/// live session alongside the existing Sanctum/API login — it never replaces
/// it. The web client ID is NOT hardcoded here: google_sign_in reads
/// `default_web_client_id` from android/app/google-services.json, so swapping
/// Firebase projects only needs the new config file, never a code change.
class SocialAuthService {
  static final GoogleSignIn _google = GoogleSignIn(
    scopes: const ['email', 'profile'],
    // No serverClientId: the Android plugin falls back to the
    // default_web_client_id string generated from google-services.json.
  );

  /// The Firebase Auth user signed in via Google, if any.
  static User? get firebaseUser => FirebaseAuth.instance.currentUser;

  /// Signs in with Google and returns the ID token, or null if cancelled.
  /// Also signs into Firebase Auth with the same Google credential.
  static Future<String?> googleIdToken() async {
    // Sign out first so the account chooser always shows (avoids silently
    // reusing a stale account).
    await _google.signOut();

    final account = await _google.signIn();
    if (account == null) return null; // user cancelled

    final auth = await account.authentication;
    final idToken = auth.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw 'Could not get Google credentials. Please try again.';
    }

    // Firebase Auth session (additional to the backend login below — the
    // backend still verifies this same ID token and issues the Sanctum token).
    // Non-fatal: a Firebase hiccup must never block the normal app login.
    try {
      await FirebaseAuth.instance.signInWithCredential(
        GoogleAuthProvider.credential(
          idToken: idToken,
          accessToken: auth.accessToken,
        ),
      );
    } catch (e) {
      debugPrint('Firebase Auth Google sign-in skipped: $e');
    }
    return idToken;
  }

  /// Signs in with Facebook and returns the access token, or null if cancelled.
  static Future<String?> facebookAccessToken() async {
    final result = await FacebookAuth.instance.login(
      permissions: const ['email', 'public_profile'],
    );

    switch (result.status) {
      case LoginStatus.success:
        final token = result.accessToken?.tokenString;
        if (token == null || token.isEmpty) {
          throw 'Could not get Facebook credentials. Please try again.';
        }
        return token;
      case LoginStatus.cancelled:
        return null;
      case LoginStatus.failed:
      case LoginStatus.operationInProgress:
        throw result.message ?? 'Facebook sign-in failed. Please try again.';
    }
  }

  /// Clears any cached social session (called on logout).
  static Future<void> signOutAll() async {
    try {
      await _google.signOut();
    } catch (_) {}
    try {
      await FacebookAuth.instance.logOut();
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }
}
