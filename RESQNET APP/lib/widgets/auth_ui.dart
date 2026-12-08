// Save as: lib/widgets/auth_ui.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/auth_service.dart';

const kRed = Color(0xFFD31F26);
const kDarkRed = Color(0xFF8E0000);
const kGradient = LinearGradient(
  colors: [Color(0xFFFF5252), kDarkRed],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

// Red header with a white rounded sheet below it
class AuthShell extends StatelessWidget {
  const AuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);

    return Theme(
      data: base.copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: kRed, primary: kRed),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFFFF7F7),
          errorMaxLines: 3,
          helperMaxLines: 3,
          enabledBorder: _border(const Color(0xFFE8CACA)),
          disabledBorder: _border(const Color(0xFFEEEEEE)),
          focusedBorder: _border(kRed, 2),
          errorBorder: _border(kRed),
          focusedErrorBorder: _border(kRed, 2),
        ),
      ),
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: kGradient),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_ios_new, size: 16),
                    label: const Text('Back'),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                  ),
                ),
                const Icon(Icons.sos, color: Colors.white, size: 60),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(36)),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  fontSize: 25, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 6),
                          Text(subtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.black54)),
                          const SizedBox(height: 24),
                          child,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Pill-shaped gradient button
class SosButton extends StatelessWidget {
  const SosButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: kGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: kRed.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: SizedBox(
        height: 54,
        child: TextButton(
          onPressed: loading ? null : onPressed,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            disabledForegroundColor: Colors.white70,
          ),
          child: loading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon),
                    const SizedBox(width: 10),
                    Text(label,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
        ),
      ),
    );
  }
}

// Google sign-in (the only social login)
class GoogleButton extends StatefulWidget {
  const GoogleButton({super.key, this.enabled = true});

  final bool enabled;

  @override
  State<GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<GoogleButton> {
  final AuthService _authService = AuthService();
  bool _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      final result = await _authService.signInWithGoogle();
      if (result == null || !mounted) return;

      navigator.pushNamedAndRemoveUntil('/', (route) => false);
    } on GoogleSignInException catch (e) {
      if (e.code != GoogleSignInExceptionCode.canceled) {
        messenger.showSnackBar(
          SnackBar(content: Text('Google sign-in failed: ${e.description}')),
        );
      }
    } on FirebaseException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(e.message ?? 'Google sign-in failed.')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Google sign-in failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: widget.enabled && !_busy ? _signIn : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.black87,
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset(
              'assets/images/google_logo.png',
              width: 24,
              height: 24,
            ),
            const SizedBox(width: 12),
            Text(_busy ? 'Please wait...' : 'Sign in with Google'),
          ],
        ),
      ),
    );
  }
}

// Phone field with country selector.
// Writes the full number (+91XXXXXXXXXX) into [target].
class RegionPhoneField extends StatefulWidget {
  const RegionPhoneField({
    super.key,
    required this.target,
    required this.label,
    this.enabled = true,
  });

  final TextEditingController target;
  final String label;
  final bool enabled;

  @override
  State<RegionPhoneField> createState() => _RegionPhoneFieldState();
}

class _RegionPhoneFieldState extends State<RegionPhoneField> {
  // dial code: (flag and code, min digits, max digits)
  static const _regions = {
    '+91': ('🇮🇳 +91', 10, 10),
    '+94': ('🇱🇰 +94', 9, 9),
    '+971': ('🇦🇪 +971', 9, 9),
    '+65': ('🇸🇬 +65', 8, 8),
    '+60': ('🇲🇾 +60', 9, 10),
    '+44': ('🇬🇧 +44', 10, 10),
    '+1': ('🇺🇸 +1', 10, 10),
  };

  final _local = TextEditingController();
  String _code = '+91';

  void _sync() {
    final digits = _local.text.replaceAll(RegExp(r'[^0-9]'), '');
    widget.target.text = digits.isEmpty ? '' : '$_code$digits';
  }

  @override
  void dispose() {
    _local.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final region = _regions[_code]!;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: _local,
        enabled: widget.enabled,
        keyboardType: TextInputType.phone,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(region.$3),
        ],
        onChanged: (_) => _sync(),
        validator: (value) {
          final digits = value ?? '';
          if (digits.length < region.$2 || digits.length > region.$3) {
            return 'Enter a valid number for $_code';
          }
          if (_code == '+91' && !RegExp(r'^[6-9]').hasMatch(digits)) {
            return 'Indian mobile numbers start with 6, 7, 8 or 9';
          }
          return null;
        },
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _code,
                items: [
                  for (final entry in _regions.entries)
                    DropdownMenuItem(
                        value: entry.key, child: Text(entry.value.$1)),
                ],
                onChanged: widget.enabled
                    ? (code) {
                        setState(() => _code = code!);
                        _sync();
                      }
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
