import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import 'report_details_screen.dart';

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key, required this.onReport});

  final VoidCallback onReport;

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  static const _filters = [
    'All',
    'Pending',
    'Verified',
    'Assigned',
    'In Progress',
    'Resolved',
    'Rejected',
  ];

  Stream<QuerySnapshot<Map<String, dynamic>>>? _stream;
  String _filter = 'All';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _stream = null;
      return;
    }
    _stream = FirebaseFirestore.instance
        .collection('emergency_reports')
        .where('userId', isEqualTo: uid)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'My Reports',
          automaticallyImplyLeading: false,
        ),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (_stream == null) {
              return const ResqnetEmptyState(
                icon: Icons.lock_outline,
                message: 'Please log in again.',
              );
            }
            if (snapshot.hasError) {
              return ResqnetEmptyState(
                icon: Icons.error_outline,
                message: 'Could not load your reports.',
                actionLabel: 'Retry',
                onAction: () => setState(_load),
              );
            }
            if (!snapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: ResqnetColors.navy),
              );
            }

            final cached = snapshot.data!.metadata.isFromCache;
            final all = snapshot.data!.docs
                .map((d) => Emergency(d.id, d.data()))
                .toList()
              ..sort((a, b) => (b.createdAt ?? DateTime(0))
                  .compareTo(a.createdAt ?? DateTime(0)));

            if (all.isEmpty) {
              return cached
                  ? ResqnetEmptyState(
                      icon: Icons.cloud_off,
                      message: 'No saved reports. Check your connection.',
                      actionLabel: 'Retry',
                      onAction: () => setState(_load),
                    )
                  : ResqnetEmptyState(
                      icon: Icons.assignment_outlined,
                      message: 'No emergency reports yet.',
                      subtitle:
                          'Reports you submit will appear here so you can track updates.',
                      actionLabel: 'Report Emergency',
                      actionIsDanger: true,
                      onAction: widget.onReport,
                    );
            }
            return _list(all, cached);
          },
        ),
      ),
    );
  }

  Widget _list(List<Emergency> all, bool cached) {
    int count(String group) => all.where((r) => r.statusGroup == group).length;
    final activeCount =
        count('Verified') + count('Assigned') + count('In Progress');

    final shown = all.where((r) {
      if (_filter != 'All' && r.statusGroup != _filter) return false;
      return '${r.id} ${r.type} ${r.address} ${r.text('description', '')}'
          .toLowerCase()
          .contains(_query.toLowerCase());
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(ResqnetSpacing.lg),
      children: [
        if (cached) const ResqnetCacheBanner(),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _summary('Total', all.length, ResqnetColors.navy),
              const SizedBox(width: ResqnetSpacing.sm),
              _summary('Pending', count('Pending'), ResqnetColors.warning),
              const SizedBox(width: ResqnetSpacing.sm),
              _summary('Active', activeCount, ResqnetColors.info),
              const SizedBox(width: ResqnetSpacing.sm),
              _summary('Resolved', count('Resolved'), ResqnetColors.success),
            ],
          ),
        ),
        const SizedBox(height: ResqnetSpacing.md),
        TextField(
          onChanged: (value) => setState(() => _query = value.trim()),
          decoration: const InputDecoration(
            hintText: 'Search ID, type or location',
            prefixIcon: Icon(Icons.search, color: ResqnetColors.muted),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: ResqnetSpacing.md),
          child: Row(
            children: [
              for (final name in _filters)
                Padding(
                  padding: const EdgeInsets.only(right: ResqnetSpacing.sm),
                  child: ChoiceChip(
                    label: Text(name),
                    selected: _filter == name,
                    showCheckmark: false,
                    selectedColor: ResqnetColors.navy,
                    backgroundColor: Colors.white,
                    side: BorderSide(
                      color: _filter == name
                          ? ResqnetColors.navy
                          : ResqnetColors.border,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color:
                          _filter == name ? Colors.white : ResqnetColors.navy,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(ResqnetRadius.pill),
                    ),
                    onSelected: (_) => setState(() => _filter = name),
                  ),
                ),
            ],
          ),
        ),
        if (shown.isEmpty)
          const ResqnetMessageCard(
            icon: Icons.search_off,
            message: 'No reports match your search or filter.',
          ),
        for (final report in shown) _card(report),
      ],
    );
  }

  Widget _summary(String label, int value, Color color) => Expanded(
        child: ResqnetCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(
            vertical: ResqnetSpacing.md,
            horizontal: ResqnetSpacing.xs,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$value',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ResqnetColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _card(Emergency report) {
    final team = report.text(
      'assignedTeamName',
      report.text('assignedTeamId', 'Not assigned'),
    );
    return ResqnetCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReportDetailsScreen(reportId: report.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: ResqnetColors.navyTint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  typeIcon(report.category),
                  color: ResqnetColors.navy,
                  size: 20,
                ),
              ),
              const SizedBox(width: ResqnetSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.type,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                        color: ResqnetColors.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ID: ${report.id}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: ResqnetColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: ResqnetSpacing.sm),
              StatusBadge.status(report.status, report.statusGroup),
            ],
          ),
          const SizedBox(height: ResqnetSpacing.md),
          Wrap(
            spacing: ResqnetSpacing.sm,
            runSpacing: ResqnetSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusBadge.severity(report.severity),
              Text(
                formatDate(report.createdAt),
                style: const TextStyle(
                  fontSize: 12.5,
                  color: ResqnetColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: ResqnetSpacing.sm),
          Text(
            report.address,
            style: const TextStyle(
              fontSize: 13.5,
              color: ResqnetColors.textSecondary,
            ),
          ),
          const SizedBox(height: ResqnetSpacing.xs),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Team: $team',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: ResqnetColors.muted,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReportDetailsScreen(reportId: report.id),
                  ),
                ),
                child: const Text('View Details'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
