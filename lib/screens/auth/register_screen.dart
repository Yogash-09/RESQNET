import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../widgets/auth_ui.dart';
import '../../widgets/register_ui.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.isCompletingProfile = false});

  final bool isCompletingProfile;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  // Text controllers
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emergencyNameController = TextEditingController();
  final _emergencyPhoneController = TextEditingController();

  bool _isLoading = false;
  bool _isCompleting = false;
  bool _passwordVisible = false;
  bool _confirmPasswordVisible = false;

  @override
  void initState() {
    super.initState();
    final user = _authService.currentUser;
    if (user != null) {
      if ((user.email ?? '').isNotEmpty) {
        _emailController.text = user.email!;
      }
      if ((user.displayName ?? '').isNotEmpty) {
        _nameController.text = user.displayName!;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _phoneController.dispose();
    _emergencyNameController.dispose();
    _emergencyPhoneController.dispose();

    super.dispose();
  }

  // Show message
  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // Step 1: Create email account (if not already signed in) and save profile
  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      var user = _authService.currentUser;

      // Only create a Firebase Auth user if not already signed in (prevents
      // email-already-in-use on Firestore save retries and handles Google users).
      if (user == null) {
        final credential = await _authService.registerWithEmail(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
        user = credential.user;
      }

      if (user == null) {
        throw Exception('Authentication failed. Please try again.');
      }

      await _completeProfile(user);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage(e.message ?? 'Registration failed.');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      _showMessage('Error: $e');
    }
  }

  // Step 2: Save citizen profile
  Future<void> _completeProfile(User firebaseUser) async {
    if (_isCompleting) return;

    _isCompleting = true;

    try {
      final email = (firebaseUser.email ?? '').trim().isNotEmpty
          ? firebaseUser.email!.trim()
          : _emailController.text.trim();

      final citizen = UserModel(
        uid: firebaseUser.uid,
        fullName: _nameController.text.trim(),
        email: email,
        phoneNumber: _phoneController.text.trim(),
        phoneVerified: false,
        emergencyContactName: _emergencyNameController.text.trim(),
        emergencyContactPhone: _emergencyPhoneController.text.trim(),
        createdAt: DateTime.now(),
      );

      // Save profile in Firestore
      await _authService.saveCitizenProfile(citizen);

      if (!mounted) return;

      _showMessage('RESQNET registration successful!');

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/',
        (route) => false,
      );
    } catch (e) {
      _showMessage('Profile creation failed: $e');

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } finally {
      _isCompleting = false;
    }
  }

  Future<void> _signOutAndReturn() async {
    await _authService.logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  // Name with initial: "Arun Kumar S", "S. Priya", "K R Vijay"
  String? _validateNameWithInitial(String? value) {
    final name = value?.trim() ?? '';
    final parts = name.split(RegExp(r'[\s.]+')).where((p) => p.isNotEmpty);
    final lettersOnly = RegExp(r'^[A-Za-z .]+$').hasMatch(name);
    final hasInitial = parts.any((p) => p.length == 1);
    final hasName = parts.any((p) => p.length > 1);

    if (!lettersOnly || !hasInitial || !hasName) {
      return 'Enter name with initial, e.g. Arun Kumar S';
    }
    return null;
  }

  String? _validateExactEmail(String? value) {
    final email = value?.trim() ?? '';
    final pattern = RegExp(
      r'^[A-Za-z0-9]+([._%+-][A-Za-z0-9]+)*@'
      r'([A-Za-z0-9]+(-[A-Za-z0-9]+)*\.)+[A-Za-z]{2,}$',
    );
    return pattern.hasMatch(email)
        ? null
        : 'Use the format name@example.com';
  }

  String? _validateStrongPassword(String? value) {
    final password = value ?? '';
    if (password.length < 8 ||
        !RegExp(r'[A-Z]').hasMatch(password) ||
        !RegExp(r'[a-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password) ||
        !RegExp(r'[^A-Za-z0-9\s]').hasMatch(password)) {
      return 'Min 8 characters with A-Z, a-z, number and symbol (!@#\$)';
    }
    return null;
  }

  Widget _eye(bool visible, VoidCallback toggle) => IconButton(
        icon: Icon(
          visible
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          size: 18,
        ),
        onPressed: () => setState(toggle),
      );

  @override
  Widget build(BuildContext context) {
    final currentUser = _authService.currentUser;
    final hasSignedInUser = currentUser != null;
    final lockEmail =
        hasSignedInUser && (currentUser.email ?? '').trim().isNotEmpty;
    final editable = !_isLoading;
    const red = Color(0xFFD31F26);

    final isRootCompleteFlow =
        widget.isCompletingProfile && !Navigator.canPop(context);

    return RegisterShell(
      onBack: isRootCompleteFlow ? _signOutAndReturn : null,
      backLabel: isRootCompleteFlow ? 'Sign Out' : 'Back',
      backIcon: isRootCompleteFlow ? Icons.logout : Icons.chevron_left,
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              hasSignedInUser || widget.isCompletingProfile
                  ? 'Complete Your Profile'
                  : 'Create Your Account',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              hasSignedInUser || widget.isCompletingProfile
                  ? 'Add your contact details to finish setting up RESQNET.'
                  : 'Register to access instant emergency assistance.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 22),
            const SectionTitle(Icons.person_outline, 'Personal Information'),
            LabeledField(
              label: 'Full Name with Initial',
              hint: 'e.g., Arun Kumar S',
              icon: Icons.person_outline,
              controller: _nameController,
              enabled: editable,
              validator: _validateNameWithInitial,
            ),
            LabeledField(
              label: 'Email Address',
              hint: 'e.g., arun@example.com',
              icon: Icons.mail_outline,
              controller: _emailController,
              enabled: editable && !lockEmail,
              keyboardType: TextInputType.emailAddress,
              validator: _validateExactEmail,
            ),
            if (!hasSignedInUser) ...[
              LabeledField(
                label: 'Password',
                hint: 'Min. 8 chars with 1 symbol (e.g., Safe@123)',
                icon: Icons.lock_outline,
                controller: _passwordController,
                enabled: editable,
                obscure: !_passwordVisible,
                suffix: _eye(_passwordVisible,
                    () => _passwordVisible = !_passwordVisible),
                validator: _validateStrongPassword,
              ),
              LabeledField(
                label: 'Confirm Password',
                hint: 'Re-enter your password',
                icon: Icons.verified_user_outlined,
                controller: _confirmPasswordController,
                enabled: editable,
                obscure: !_confirmPasswordVisible,
                suffix: _eye(
                    _confirmPasswordVisible,
                    () => _confirmPasswordVisible = !_confirmPasswordVisible),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please confirm your password.';
                  }
                  return value == _passwordController.text
                      ? null
                      : 'Passwords do not match.';
                },
              ),
            ],
            LabeledPhoneField(
              label: 'Phone Number',
              hint: 'e.g., 98765 43210',
              target: _phoneController,
              enabled: editable,
            ),
            const SizedBox(height: 4),

            // Emergency contact card
            Container(
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 0),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8F8),
                border: Border.all(color: const Color(0xFFFCE0E0)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const SectionTitle(
                    Icons.emergency,
                    'Emergency Contact',
                    subtitle: 'Alerted immediately when you trigger an SOS',
                    badge: 'TRUSTED',
                  ),
                  LabeledField(
                    label: 'Contact Name',
                    hint: 'e.g., Priya Kumar',
                    icon: Icons.contact_page_outlined,
                    controller: _emergencyNameController,
                    enabled: editable,
                    fill: Colors.white,
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Please enter emergency contact name.'
                            : null,
                  ),
                  LabeledPhoneField(
                    label: 'Contact Phone Number',
                    hint: 'e.g., 91234 56789',
                    target: _emergencyPhoneController,
                    enabled: editable,
                    fill: Colors.white,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            SosButton(
              label: hasSignedInUser ? 'Complete Registration' : 'Create Account',
              icon: Icons.check_circle,
              loading: _isLoading,
              onPressed: _register,
            ),
            if (!hasSignedInUser) ...[
              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('or', style: TextStyle(color: Colors.grey)),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 14),
              GoogleButton(enabled: editable),
            ],
            const SizedBox(height: 12),
            const Text(
              'By registering, you agree to receive emergency SMS alerts.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
            ),
            if (!hasSignedInUser)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Already have an account?'),
                  TextButton(
                    onPressed: _isLoading
                        ? null
                        : () =>
                            Navigator.pushReplacementNamed(context, '/login'),
                    style: TextButton.styleFrom(foregroundColor: red),
                    child: const Text('Login'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
