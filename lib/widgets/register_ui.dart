// Save as: lib/widgets/register_ui.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _red = Color(0xFFD31F26);
const _ink = Color(0xFF111827);
const _grey = Color(0xFF6B7280);
const _hint = Color(0xFF9CA3AF);
const _line = Color(0xFFE2E8F0);

OutlineInputBorder _border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: color),
    );

InputDecoration _decoration(String hint, Widget prefix,
        {Widget? suffix, Color fill = const Color(0xFFF9FAFB)}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _hint, fontSize: 13),
      prefixIcon: prefix,
      suffixIcon: suffix,
      filled: true,
      fillColor: fill,
      isDense: true,
      errorMaxLines: 3,
      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      enabledBorder: _border(_line),
      disabledBorder: _border(_line),
      focusedBorder: _border(_red),
      errorBorder: _border(_red),
      focusedErrorBorder: _border(_red),
    );

Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: text,
          children: const [
            TextSpan(text: ' *', style: TextStyle(color: _red)),
          ],
        ),
        style: const TextStyle(
            fontSize: 12, fontWeight: FontWeight.w600, color: _ink),
      ),
    );

// Red header with a floating white card
class RegisterShell extends StatelessWidget {
  const RegisterShell({
    super.key,
    required this.child,
    this.onBack,
    this.backLabel = 'Back',
    this.backIcon = Icons.chevron_left,
  });

  final Widget child;
  final VoidCallback? onBack;
  final String backLabel;
  final IconData backIcon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Stack(
              children: [
                Container(
                  height: 140,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [_red, Color(0xFFB9151B)],
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                    child: Column(
                      children: [
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                onPressed:
                                    onBack ?? () => Navigator.maybePop(context),
                                icon: Icon(backIcon, size: 18),
                                label: Text(backLabel),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                  backgroundColor: Colors.white12,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                border: Border.all(color: Colors.white38),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.circle,
                                      size: 7, color: Colors.white),
                                  SizedBox(width: 5),
                                  Text('SOS',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: const [
                              BoxShadow(
                                  color: Color(0x14000000),
                                  blurRadius: 20,
                                  offset: Offset(0, 8)),
                            ],
                          ),
                          child: child,
                        ),
                      ],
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

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.icon, this.title,
      {super.key, this.subtitle, this.badge});

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 17, color: _red),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: _ink)),
                  if (subtitle != null)
                    Text(subtitle!,
                        style: const TextStyle(fontSize: 11, color: _grey)),
                ],
              ),
            ),
            if (badge != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(badge!,
                    style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: _red)),
              ),
          ],
        ),
        const Divider(height: 24, color: Color(0xFFF1E4E4)),
      ],
    );
  }
}

class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    required this.validator,
    this.enabled = true,
    this.obscure = false,
    this.suffix,
    this.keyboardType,
    this.fill = const Color(0xFFF9FAFB),
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final String? Function(String?) validator;
  final bool enabled;
  final bool obscure;
  final Widget? suffix;
  final TextInputType? keyboardType;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(label),
          TextFormField(
            controller: controller,
            validator: validator,
            enabled: enabled,
            obscureText: obscure,
            keyboardType: keyboardType,
            style: const TextStyle(fontSize: 13),
            decoration: _decoration(
              hint,
              Icon(icon, size: 18, color: _hint),
              suffix: suffix,
              fill: fill,
            ),
          ),
        ],
      ),
    );
  }
}

// Writes the full number (+91XXXXXXXXXX) into [target]
class LabeledPhoneField extends StatefulWidget {
  const LabeledPhoneField({
    super.key,
    required this.label,
    required this.hint,
    required this.target,
    this.enabled = true,
    this.fill = const Color(0xFFF9FAFB),
  });

  final String label;
  final String hint;
  final TextEditingController target;
  final bool enabled;
  final Color fill;

  @override
  State<LabeledPhoneField> createState() => _LabeledPhoneFieldState();
}

class _LabeledPhoneFieldState extends State<LabeledPhoneField> {
  // dial code: (label, min digits, max digits)
  static const _regions = {
    '+91': ('IN +91', 10, 10),
    '+94': ('LK +94', 9, 9),
    '+971': ('AE +971', 9, 9),
    '+65': ('SG +65', 8, 8),
    '+60': ('MY +60', 9, 10),
    '+44': ('GB +44', 10, 10),
    '+1': ('US +1', 10, 10),
  };

  final _local = TextEditingController();
  String _code = '+91';

  String get _digits => _local.text.replaceAll(' ', '');

  void _sync() =>
      widget.target.text = _digits.isEmpty ? '' : '$_code$_digits';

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(widget.label),
          TextFormField(
            controller: _local,
            enabled: widget.enabled,
            keyboardType: TextInputType.phone,
            style: const TextStyle(fontSize: 13),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9 ]')),
              LengthLimitingTextInputFormatter(region.$3 + 1),
            ],
            onChanged: (_) => _sync(),
            validator: (_) {
              if (_digits.length < region.$2 || _digits.length > region.$3) {
                return 'Enter a valid number for $_code';
              }
              if (_code == '+91' && !RegExp(r'^[6-9]').hasMatch(_digits)) {
                return 'Indian mobile numbers start with 6, 7, 8 or 9';
              }
              return null;
            },
            decoration: _decoration(
              widget.hint,
              Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.only(left: 10, right: 4),
                decoration: const BoxDecoration(
                  border: Border(right: BorderSide(color: _line)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _code,
                    isDense: true,
                    icon: const Icon(Icons.keyboard_arrow_down, size: 16),
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _ink),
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
              fill: widget.fill,
            ),
          ),
        ],
      ),
    );
  }
}
