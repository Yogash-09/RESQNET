import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../widgets/auth_ui.dart';
import '../home/citizen_home_screen.dart';
import '../welcome_screen.dart';
import 'register_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final AuthService _authService = AuthService();
  Future<DocumentSnapshot<Map<String, dynamic>>>? _profileFuture;
  String? _loadedUid;

  // Completes once Firebase has restored the saved login
  late final Future<User?> _sessionRestored =
      FirebaseAuth.instance.authStateChanges().first;

  Future<DocumentSnapshot<Map<String, dynamic>>> _loadProfile(String uid) {
    return _authService.getUserProfile(uid);
  }

  void _retry(String uid) {
    setState(() {
      _loadedUid = uid;
      _profileFuture = _loadProfile(uid);
    });
  }

  Widget _loading() {
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: kGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 16),
              Text(
                'Checking your RESQNET profile...',
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _error(String uid) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: kGradient),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.cloud_off, size: 52, color: kRed),
                    const SizedBox(height: 16),
                    const Text(
                      'Unable to Load Profile',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Please check your internet connection and try again.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 24),
                    SosButton(
                      label: 'Retry',
                      icon: Icons.refresh,
                      onPressed: () => _retry(uid),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForUser() {
    final User? user = _authService.currentUser;

    if (user == null) {
      _loadedUid = null;
      _profileFuture = null;
      return const WelcomeScreen();
    }

    if (_profileFuture == null || _loadedUid != user.uid) {
      _loadedUid = user.uid;
      _profileFuture = _loadProfile(user.uid);
    }

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _loading();
        }

        if (snapshot.hasError) {
          return _error(user.uid);
        }

        final doc = snapshot.data;
        if (doc != null && _authService.isProfileComplete(doc)) {
          return const CitizenHomeScreen();
        }

        return const RegisterScreen(isCompletingProfile: true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<User?>(
      future: _sessionRestored,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _loading();
        }
        return _buildForUser();
      },
    );
  }
}