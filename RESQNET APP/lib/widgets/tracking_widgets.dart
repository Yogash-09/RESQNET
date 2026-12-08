import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/resqnet_theme.dart';
import 'resqnet_card.dart';
import 'resqnet_states.dart';

// Live view of one Firestore document with loading, error and offline states
class LiveDocument extends StatefulWidget {
  const LiveDocument({super.key, required this.path, required this.builder});

  final String path;
  final Widget Function(Map<String, dynamic>? data) builder;

  @override
  State<LiveDocument> createState() => _LiveDocumentState();
}

class _LiveDocumentState extends State<LiveDocument> {
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _stream;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LiveDocument oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _load();
    }
  }

  void _load() {
    _stream = FirebaseFirestore.instance
        .doc(widget.path)
        .snapshots(includeMetadataChanges: true);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return InfoCard('Could not load', [
            const Text(
              'Check your connection and permissions.',
              style: TextStyle(color: ResqnetColors.textSecondary),
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => setState(_load),
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ),
          ]);
        }
        final doc = snapshot.data;
        if (doc == null) {
          return const ResqnetLoadingCard(message: 'Loading live data...');
        }
        // An empty cache result does not mean the document does not exist
        if (!doc.exists && doc.metadata.isFromCache) {
          return const InfoCard('Waiting for the server', [
            Text(
              'No saved data. Check your internet connection.',
              style: TextStyle(color: ResqnetColors.textSecondary),
            ),
          ]);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (doc.metadata.isFromCache) const ResqnetCacheBanner(),
            widget.builder(doc.data()),
          ],
        );
      },
    );
  }
}

class InfoCard extends StatelessWidget {
  const InfoCard(
    this.title,
    this.children, {
    super.key,
    this.trailing,
    this.borderColor = ResqnetColors.border,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return ResqnetCard(
      borderColor: borderColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: ResqnetColors.navy,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: ResqnetSpacing.md),
          ...children,
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow(
    this.label,
    this.value, {
    super.key,
    this.trailing,
    this.valueColor,
  });

  final String label;
  final String value;
  final Widget? trailing;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: ResqnetSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(
                      color: ResqnetColors.muted,
                      fontSize: 13.5,
                    ),
                  ),
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      color: valueColor ?? ResqnetColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

Future<void> callNumber(BuildContext context, String number) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(Uri(scheme: 'tel', path: number));
  } catch (_) {}
  if (!opened) {
    messenger.showSnackBar(
      SnackBar(content: Text('Dial $number on your phone.')),
    );
  }
}

Future<void> copyText(
  BuildContext context,
  String text, {
  String label = 'Copied',
}) async {
  final messenger = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: text));
  messenger.showSnackBar(
    SnackBar(
      content: Text('$label: $text'),
      duration: const Duration(seconds: 2),
    ),
  );
}
