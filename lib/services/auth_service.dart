import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_model.dart';

class AuthService {
  // Web client ID (client_type: 3) from android/app/google-services.json
  static const String googleWebClientId =
      '634723533154-rjh57mifi3vltpv3fktoi500fo29abhq.apps.googleusercontent.com';

  static Future<void>? _googleInit;
  static AuthCredential? _pendingGoogleCredential;
  static String? _pendingGoogleEmail;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> _ensureGoogleInitialized() async {
    if (kIsWeb) return;
    await (_googleInit ??= GoogleSignIn.instance.initialize(
      serverClientId: googleWebClientId,
    ));
  }

  // 1. Register with email and password
  Future<UserCredential> registerWithEmail({
    required String email,
    required String password,
  }) async {
    return await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // 2. Sign in with Google (returns null if cancelled by user)
  Future<UserCredential?> signInWithGoogle() async {
    try {
      if (kIsWeb) {
        final provider = GoogleAuthProvider()
          ..setCustomParameters({'prompt': 'select_account'});
        return await _auth.signInWithPopup(provider);
      }

      await _ensureGoogleInitialized();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw FirebaseAuthException(
          code: 'missing-google-id-token',
          message: 'Google sign-in did not return an ID token.',
        );
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);
      return await _auth.signInWithCredential(credential);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return null;
      }
      rethrow;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request' ||
          e.code == 'user-cancelled') {
        return null;
      }
      if (e.code == 'account-exists-with-different-credential') {
        _pendingGoogleCredential = e.credential;
        _pendingGoogleEmail = e.email?.trim().toLowerCase();
        throw FirebaseAuthException(
          code: e.code,
          message:
              'An account with this email already uses a password. '
              'Please log in with your email and password.',
        );
      }
      rethrow;
    }
  }

  // 3. Read citizen profile document
  Future<DocumentSnapshot<Map<String, dynamic>>> getUserProfile(
    String uid,
  ) async {
    return await _firestore.collection('users').doc(uid).get();
  }

  // Check whether the Firestore profile document has required citizen details.
  // Phone number is optional here so Google users are not blocked if omitted.
  bool isProfileComplete(DocumentSnapshot<Map<String, dynamic>> doc) {
    if (!doc.exists) return false;
    final data = doc.data();
    if (data == null) return false;

    final fullName = (data['fullName'] as String? ?? '').trim();
    final emergencyName =
        (data['emergencyContactName'] as String? ?? '').trim();
    final emergencyPhone =
        (data['emergencyContactPhone'] as String? ?? '').trim();

    return fullName.isNotEmpty &&
        emergencyName.isNotEmpty &&
        emergencyPhone.isNotEmpty;
  }

  // 4. Save citizen profile without overwriting an existing complete profile
  Future<void> saveCitizenProfile(
    UserModel user, {
    bool overwrite = false,
  }) async {
    final currentUser = _auth.currentUser;

    if (currentUser == null || currentUser.uid != user.uid) {
      throw Exception('Authentication failed.');
    }

    final docRef = _firestore.collection('users').doc(user.uid);
    if (!overwrite) {
      final existing = await docRef.get();
      if (isProfileComplete(existing)) {
        return;
      }
    }

    await docRef.set(user.toMap(), SetOptions(merge: true));
  }

  // 5. Login (and link any pending Google credential from an earlier conflict)
  Future<UserCredential> login({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim();
    final credential = await _auth.signInWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    final pending = _pendingGoogleCredential;
    final pendingEmail = _pendingGoogleEmail;
    if (pending != null &&
        (pendingEmail == null ||
            pendingEmail == normalizedEmail.toLowerCase())) {
      try {
        await credential.user?.linkWithCredential(pending);
        _pendingGoogleCredential = null;
        _pendingGoogleEmail = null;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'provider-already-linked' ||
            e.code == 'credential-already-in-use') {
          _pendingGoogleCredential = null;
          _pendingGoogleEmail = null;
        } else {
          rethrow;
        }
      }
    }

    return credential;
  }

  // 6. Forgot password
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  // 7. Logout from both Google and Firebase
  Future<void> logout() async {
    _pendingGoogleCredential = null;
    _pendingGoogleEmail = null;

    if (!kIsWeb) {
      try {
        await _ensureGoogleInitialized();
        await GoogleSignIn.instance.signOut();
      } catch (_) {
        // Always proceed with Firebase sign-out even if Google sign-out fails.
      }
    }

    await _auth.signOut();
  }

  // 8. Current user
  User? get currentUser => _auth.currentUser;
}
