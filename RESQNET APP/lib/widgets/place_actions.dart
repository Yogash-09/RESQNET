import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

// Opens turn-by-turn directions in the phone's maps app
Future<void> openDirections(
  BuildContext context, {
  double? lat,
  double? lng,
  String address = '',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final destination =
      (lat != null && lng != null) ? '$lat,$lng' : address.trim();

  if (destination.isEmpty) {
    messenger.showSnackBar(const SnackBar(
        content: Text('No location is saved for directions.')));
    return;
  }

  var opened = false;
  try {
    opened = await launchUrl(
      Uri.https('www.google.com', '/maps/dir/',
          {'api': '1', 'destination': destination}),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {}
  if (!opened) {
    messenger.showSnackBar(
        const SnackBar(content: Text('Could not open a maps app.')));
  }
}
