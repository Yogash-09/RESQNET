import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';

class AddEditContactScreen extends StatefulWidget {
  const AddEditContactScreen({
    super.key,
    this.contactId,
    this.initialName = '',
    this.initialPhone = '',
    this.initialRelation = '',
    this.isPrimaryOnly = false,
  });

  final String? contactId;
  final String initialName;
  final String initialPhone;
  final String initialRelation;
  final bool isPrimaryOnly;

  @override
  State<AddEditContactScreen> createState() => _AddEditContactScreenState();
}

class _AddEditContactScreenState extends State<AddEditContactScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameCtrl = TextEditingController(text: widget.initialName);
  late final _phoneCtrl = TextEditingController(text: widget.initialPhone);
  late final _relationCtrl =
      TextEditingController(text: widget.initialRelation);
  late bool _setPrimary = widget.isPrimaryOnly;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _relationCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    final name = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final relation = _relationCtrl.text.trim();
    final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);

    try {
      if (!widget.isPrimaryOnly) {
        final col = userDoc.collection('emergency_contacts');
        final payload = {
          'name': name,
          'phone': phone,
          'relationship': relation,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (widget.contactId == null) {
          await col.add({
            ...payload,
            'createdAt': FieldValue.serverTimestamp(),
          }).timeout(const Duration(seconds: 12));
        } else {
          await col
              .doc(widget.contactId)
              .set(payload, SetOptions(merge: true))
              .timeout(const Duration(seconds: 12));
        }
      }

      if (_setPrimary || widget.isPrimaryOnly) {
        await userDoc.set({
          'emergencyContactName': name,
          'emergencyContactPhone': phone,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)).timeout(const Duration(seconds: 12));
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not save contact. Please retry.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.contactId != null || widget.isPrimaryOnly;

    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: ResqnetAppBar(
          title: editing ? 'Edit Contact' : 'Add Contact',
        ),
        body: Form(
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
                        labelText: 'Contact Name *',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter contact name'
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
                        labelText: 'Phone Number *',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                      validator: (v) {
                        final digits =
                            (v ?? '').replaceAll(RegExp(r'[^0-9]'), '');
                        return digits.length < 7
                            ? 'Enter a valid phone number'
                            : null;
                      },
                    ),
                    if (!widget.isPrimaryOnly) ...[
                      const SizedBox(height: ResqnetSpacing.md),
                      TextFormField(
                        controller: _relationCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Relationship (optional)',
                          hintText: 'e.g. Family, Friend, Neighbor',
                          prefixIcon: Icon(Icons.group_outlined),
                        ),
                      ),
                      const SizedBox(height: ResqnetSpacing.sm),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        activeThumbColor: ResqnetColors.navy,
                        title: const Text(
                          'Set as Primary Emergency Contact',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: _setPrimary,
                        onChanged: (v) => setState(() => _setPrimary = v),
                      ),
                    ],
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
              label: _saving ? 'Saving...' : 'Save Contact',
              onPressed: _saving ? null : _save,
            ),
          ),
        ),
      ),
    );
  }
}
