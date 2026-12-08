import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _bloodCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _bloodCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _error = 'Please log in again.';
      });
      return;
    }
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 10));
      final data = doc.data() ?? {};
      _nameCtrl.text = (data['fullName'] ?? '').toString();
      _phoneCtrl.text = (data['phoneNumber'] ?? '').toString();
      _bloodCtrl.text = (data['bloodGroup'] ?? '').toString();
      _notesCtrl.text = (data['medicalNotes'] ?? '').toString();
    } catch (_) {
      _error = 'Could not load profile. Check your connection.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'fullName': _nameCtrl.text.trim(),
        'phoneNumber': _phoneCtrl.text.trim(),
        'bloodGroup': _bloodCtrl.text.trim(),
        'medicalNotes': _notesCtrl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 12));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated.')),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not save changes. Please retry.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(title: 'Edit Profile'),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: ResqnetColors.navy),
              )
            : Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.all(ResqnetSpacing.lg),
                  children: [
                    if (_error != null)
                      ResqnetMessageCard(
                        icon: Icons.error_outline,
                        iconColor: ResqnetColors.red,
                        message: _error!,
                      ),
                    ResqnetCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _nameCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Full Name *',
                              prefixIcon: Icon(Icons.person_outline),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter your full name'
                                : null,
                          ),
                          const SizedBox(height: ResqnetSpacing.md),
                          TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.next,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9+\-() ]'),
                              ),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            validator: (v) {
                              final raw = (v ?? '').trim();
                              if (raw.isEmpty) return null;
                              final digits =
                                  raw.replaceAll(RegExp(r'[^0-9]'), '');
                              return digits.length < 7
                                  ? 'Enter a valid phone number'
                                  : null;
                            },
                          ),
                          const SizedBox(height: ResqnetSpacing.md),
                          TextFormField(
                            controller: _bloodCtrl,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Blood Group (optional)',
                              hintText: 'e.g. O+, A-, B+',
                              prefixIcon: Icon(Icons.bloodtype_outlined),
                            ),
                          ),
                          const SizedBox(height: ResqnetSpacing.md),
                          TextFormField(
                            controller: _notesCtrl,
                            maxLines: 3,
                            maxLength: 300,
                            decoration: const InputDecoration(
                              labelText: 'Medical Notes / Allergies (optional)',
                              hintText: 'Helpful for medical responders',
                              prefixIcon: Icon(Icons.medical_information_outlined),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(ResqnetSpacing.lg),
            child: ResqnetPrimaryButton(
              label: _saving ? 'Saving...' : 'Save Changes',
              onPressed: (_loading || _saving) ? null : _save,
            ),
          ),
        ),
      ),
    );
  }
}
