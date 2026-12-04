import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// Everything the citizen enters, passed from screen to screen
class SosDraft {
  String type = '';
  String severity = '';
  String description = '';
  int affected = 1;
  int injured = 0;
  int trapped = 0;
  final assistance = <String>{};
}

// Shown on every SOS screen so a phone call is always one tap away
class Call112Button extends StatelessWidget {
  const Call112Button({super.key});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: Colors.white),
      icon: const Icon(Icons.call),
      label: const Text('112'),
      onPressed: () async {
        final messenger = ScaffoldMessenger.of(context);
        var opened = false;
        try {
          opened = await launchUrl(Uri(scheme: 'tel', path: '112'));
        } catch (_) {}
        if (!opened) {
          messenger.showSnackBar(
              const SnackBar(content: Text('Dial 112 on your phone.')));
        }
      },
    );
  }
}
