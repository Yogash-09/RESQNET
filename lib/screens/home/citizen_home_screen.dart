import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../models/emergency_model.dart';
import '../../services/auth_service.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/resqnet_states.dart';
import '../../widgets/status_badge.dart';
import '../map/disaster_map_screen.dart';
import '../reports/my_reports_screen.dart';
import '../reports/report_details_screen.dart';
import '../sos/emergency_type_screen.dart';

typedef _Json = Map<String, dynamic>;

String _text(_Json data, String key, [String fallback = 'Not available']) {
  final value = data[key]?.toString().trim() ?? '';
  return value.isEmpty ? fallback : value;
}

DateTime? _date(dynamic value) => value is Timestamp ? value.toDate() : null;

void _openPlaceholder(BuildContext context, String title, String message) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Theme(
        data: ResqnetTheme.light,
        child: Scaffold(
          backgroundColor: ResqnetColors.bg,
          appBar: ResqnetAppBar(title: title),
          body: _Placeholder(message),
        ),
      ),
    ),
  );
}

void _openSos(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EmergencyTypeScreen()),
    );

class CitizenHomeScreen extends StatefulWidget {
  const CitizenHomeScreen({super.key});

  @override
  State<CitizenHomeScreen> createState() => _CitizenHomeScreenState();
}

class _CitizenHomeScreenState extends State<CitizenHomeScreen> {
  int _tab = 0;
  // Tabs are created on first visit and then keep their state
  final _visited = <int>{0};

  void _select(int tab) => setState(() {
        _tab = tab;
        _visited.add(tab);
      });

  Future<void> _logout() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        body: IndexedStack(
          index: _tab,
          children: [
            _HomeTab(onSelectTab: _select),
            _visited.contains(1)
                ? const DisasterMapScreen()
                : const SizedBox(),
            _visited.contains(2)
                ? MyReportsScreen(onReport: () => _openSos(context))
                : const SizedBox(),
            Scaffold(
              backgroundColor: ResqnetColors.bg,
              appBar: const ResqnetAppBar(
                title: 'Profile',
                automaticallyImplyLeading: false,
              ),
              body: _Placeholder(
                'Profile settings are not built yet.',
                action: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: const Text('Log out'),
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: ResqnetColors.border)),
          ),
          child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: _select,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map),
                label: 'Map',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_outlined),
                selectedIcon: Icon(Icons.assignment),
                label: 'Reports',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab({required this.onSelectTab});

  final ValueChanged<int> onSelectTab;

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final String? _uid = AuthService().currentUser?.uid;

  // Streams are created once, so rebuilds do not repeat queries
  Stream<DocumentSnapshot<_Json>>? _profile;
  Stream<QuerySnapshot<_Json>>? _reports;
  late Stream<QuerySnapshot<_Json>> _alerts;

  Position? _position;
  String _locationStatus = 'Getting location...';
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _createStreams();
    _locate();
  }

  void _createStreams() {
    final db = FirebaseFirestore.instance;
    if (_uid != null) {
      _profile = db.collection('users').doc(_uid).snapshots();
      _reports = db
          .collection('emergency_reports')
          .where('userId', isEqualTo: _uid)
          .snapshots();
    }
    _alerts = db
        .collection('disaster_alerts')
        .where('isActive', isEqualTo: true)
        .snapshots();
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _position = null;
      _locationStatus = 'Getting location...';
    });

    Position? position;
    var status = '';
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        status = 'GPS is off. Turn it on and retry.';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied) {
          status = 'Location permission denied.';
        } else if (permission == LocationPermission.deniedForever) {
          status = 'Allow location in app or browser settings.';
        } else {
          position = await Geolocator.getCurrentPosition(
            locationSettings:
                const LocationSettings(timeLimit: Duration(seconds: 15)),
          );
          status = 'GPS active, accuracy ${position.accuracy.round()} m '
              '(${position.latitude.toStringAsFixed(4)}, '
              '${position.longitude.toStringAsFixed(4)})';
        }
      }
    } catch (_) {
      status = 'Could not get location. Tap to retry.';
    }

    if (!mounted) return;
    setState(() {
      _position = position;
      _locationStatus = status;
      _locating = false;
    });
  }

  Future<void> _refresh() async {
    setState(_createStreams);
    await _locate();
  }

  void _sos() => _openSos(context);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _navyHeader(),
        Expanded(
          child: RefreshIndicator(
            color: ResqnetColors.navy,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                ResqnetSpacing.lg,
                ResqnetSpacing.sm,
                ResqnetSpacing.lg,
                ResqnetSpacing.xl,
              ),
              children: [
                _gpsBanner(),
                const SizedBox(height: ResqnetSpacing.md),
                _sosHero(),
                const ResqnetSectionTitle('My Active Emergency'),
                _activeEmergency(),
                const ResqnetSectionTitle('Disaster Alerts'),
                _alertList(),
                const ResqnetSectionTitle('Quick Access'),
                _quickAccess(),
                const ResqnetSectionTitle('Live Map'),
                _mapCard(),
                const ResqnetSectionTitle('Emergency Contact'),
                _contact(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _navyHeader() {
    return StreamBuilder<DocumentSnapshot<_Json>>(
      stream: _profile,
      builder: (context, snapshot) {
        final name = _text(snapshot.data?.data() ?? {}, 'fullName', 'Citizen');
        return Container(
          color: ResqnetColors.navy,
          padding: const EdgeInsets.fromLTRB(
            ResqnetSpacing.lg,
            ResqnetSpacing.md,
            ResqnetSpacing.sm,
            ResqnetSpacing.lg,
          ),
          child: SafeArea(
            bottom: false,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'RESQNET',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Welcome, $name',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Notifications',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(
                    Icons.notifications_outlined,
                    color: Colors.white,
                  ),
                  onPressed: () => _openPlaceholder(
                    context,
                    'Notifications',
                    'Notifications are not built yet.',
                  ),
                ),
                IconButton(
                  tooltip: 'Profile',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  onPressed: () => widget.onSelectTab(3),
                  icon: const Icon(Icons.person_outline, color: Colors.white),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _gpsBanner() {
    final active = _position != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(ResqnetRadius.input),
        onTap: _locate,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ResqnetSpacing.xs,
              vertical: ResqnetSpacing.sm,
            ),
            child: Row(
              children: [
                Icon(
                  active ? Icons.location_on_outlined : Icons.location_off,
                  size: 18,
                  color: active ? ResqnetColors.success : ResqnetColors.red,
                ),
                const SizedBox(width: ResqnetSpacing.sm),
                Expanded(
                  child: Text(
                    _locationStatus,
                    style: const TextStyle(
                      fontSize: 13,
                      color: ResqnetColors.textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: ResqnetSpacing.sm),
                _locating
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ResqnetColors.navy,
                        ),
                      )
                    : const Icon(
                        Icons.refresh,
                        size: 18,
                        color: ResqnetColors.muted,
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sosHero() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ResqnetSpacing.sm),
      child: Column(
        children: [
          const Text(
            'Need immediate help?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ResqnetColors.navy,
            ),
          ),
          const SizedBox(height: ResqnetSpacing.lg),
          Semantics(
            button: true,
            label: 'SOS tap to report emergency',
            child: Container(
              width: 172,
              height: 172,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ResqnetColors.red.withValues(alpha: 0.16),
              ),
              child: Material(
                color: ResqnetColors.red,
                shape: const CircleBorder(),
                elevation: 4,
                shadowColor: ResqnetColors.red.withValues(alpha: 0.4),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _sos,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'SOS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 34,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.2,
                              height: 1.05,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'TAP TO REPORT',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: ResqnetSpacing.sm),
        ],
      ),
    );
  }

  // Shared loading, error and offline handling for Firestore lists
  Widget _stream(
    Stream<QuerySnapshot<_Json>>? stream,
    Widget Function(List<QueryDocumentSnapshot<_Json>>) builder,
  ) {
    return StreamBuilder<QuerySnapshot<_Json>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const ResqnetMessageCard(
            icon: Icons.error_outline,
            iconColor: ResqnetColors.red,
            message: 'Could not load. Pull down to retry.',
          );
        }
        if (stream == null) {
          return const ResqnetMessageCard(
            icon: Icons.lock_outline,
            message: 'Please log in again.',
          );
        }
        if (!snapshot.hasData) {
          return const ResqnetLoadingCard();
        }
        final data = snapshot.data!;
        if (data.metadata.isFromCache && data.docs.isEmpty) {
          return const ResqnetMessageCard(
            icon: Icons.cloud_off,
            iconColor: ResqnetColors.red,
            message: 'No server data yet. Check your connection.',
          );
        }
        return Column(
          children: [
            if (data.metadata.isFromCache) const ResqnetCacheBanner(),
            builder(data.docs),
          ],
        );
      },
    );
  }

  Widget _activeEmergency() {
    return _stream(_reports, (docs) {
      final active = docs.where((doc) {
        final status = _text(doc.data(), 'status', '').toLowerCase();
        return status != 'resolved' && status != 'rejected';
      }).toList();

      if (active.isEmpty) {
        return const ResqnetMessageCard(
          icon: Icons.check_circle_outline,
          iconColor: ResqnetColors.success,
          message: 'You have no active reports.',
        );
      }

      return Column(
        children: [
          for (final doc in active) _activeReportCard(doc),
        ],
      );
    });
  }

  Widget _activeReportCard(QueryDocumentSnapshot<_Json> doc) {
    final emergency = Emergency(doc.id, doc.data());
    final team = _text(
      doc.data(),
      'assignedTeamName',
      _text(doc.data(), 'assignedTeamId', 'Not assigned'),
    );

    return ResqnetCard(
      borderColor: ResqnetColors.red.withValues(alpha: 0.45),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReportDetailsScreen(reportId: doc.id),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  'Active report: ${emergency.type}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: ResqnetColors.navy,
                  ),
                ),
              ),
              const SizedBox(width: ResqnetSpacing.sm),
              StatusBadge.status(emergency.status, emergency.statusGroup),
            ],
          ),
          const SizedBox(height: ResqnetSpacing.xs),
          Text(
            emergency.address,
            style: const TextStyle(fontSize: 13.5, color: ResqnetColors.muted),
          ),
          const SizedBox(height: ResqnetSpacing.xs),
          Text(
            'ID: ${doc.id}  •  Team: $team',
            style: const TextStyle(fontSize: 12.5, color: ResqnetColors.muted),
          ),
          const SizedBox(height: ResqnetSpacing.sm),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => widget.onSelectTab(2),
              icon: const Icon(Icons.arrow_forward, size: 16),
              label: const Text('Track Rescue'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _alertList() {
    return _stream(_alerts, (docs) {
      if (docs.isEmpty) {
        return const ResqnetMessageCard(
          icon: Icons.notifications_none,
          message:
              'No alerts published in RESQNET. This does not mean it is safe.',
        );
      }

      final sorted = [...docs]..sort((a, b) =>
          (_date(b.data()['createdAt']) ?? DateTime(0))
              .compareTo(_date(a.data()['createdAt']) ?? DateTime(0)));

      return Column(
        children: [for (final doc in sorted) _alertCard(doc.data())],
      );
    });
  }

  Widget _alertCard(_Json data) {
    final severity = _text(data, 'severity', 'Unknown');
    final color = severityColor(severity);
    final created = _date(data['createdAt']);
    final when = formatDate(created);
    final type = _text(data, 'disasterType', 'Alert');
    final location = _text(data, 'location');
    final description = _text(data, 'description', '');

    return ResqnetCard(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: color),
              const SizedBox(width: ResqnetSpacing.sm),
              Expanded(child: Text(type)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                StatusBadge.severity(severity, compact: false),
                const SizedBox(height: ResqnetSpacing.md),
                Text('Location: $location'),
                const SizedBox(height: ResqnetSpacing.xs),
                Text('Time: $when'),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: ResqnetSpacing.md),
                  Text(description),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.warning_amber_rounded, color: color, size: 22),
          ),
          const SizedBox(width: ResqnetSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        type,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: ResqnetColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: ResqnetSpacing.sm),
                    StatusBadge.severity(severity),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$location  •  $when',
                  style: const TextStyle(
                    fontSize: 13,
                    color: ResqnetColors.muted,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: ResqnetColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: ResqnetSpacing.xs),
          const Icon(Icons.chevron_right, color: ResqnetColors.muted),
        ],
      ),
    );
  }

  Widget _mapCard() {
    return ResqnetCard(
      onTap: () => widget.onSelectTab(1),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: ResqnetColors.navyTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.map_outlined, color: ResqnetColors.navy),
          ),
          const SizedBox(width: ResqnetSpacing.md),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'View Live Map',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: ResqnetColors.navy,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'See emergencies, alert zones and safe places on the map.',
                  style: TextStyle(fontSize: 13, color: ResqnetColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: ResqnetSpacing.sm),
          TextButton(
            onPressed: () => widget.onSelectTab(1),
            child: const Text('View Full Map'),
          ),
        ],
      ),
    );
  }

  Widget _quickAccess() {
    Widget tile(IconData icon, String label, VoidCallback onTap) {
      return Expanded(
        child: ResqnetCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(
            horizontal: ResqnetSpacing.md,
            vertical: ResqnetSpacing.md,
          ),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Row(
              children: [
                Icon(icon, color: ResqnetColors.navy, size: 22),
                const SizedBox(width: ResqnetSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: ResqnetColors.navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    void soon(String title) =>
        _openPlaceholder(context, title, '$title is not built yet.');

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(Icons.assignment_outlined, 'My Reports',
                  () => widget.onSelectTab(2)),
              const SizedBox(width: ResqnetSpacing.md),
              tile(
                Icons.call_outlined,
                'Emergency Help',
                () => _openPlaceholder(
                  context,
                  'Emergency Help',
                  'In an emergency in India, call 112.',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ResqnetSpacing.md),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(Icons.local_hospital_outlined, 'Hospitals',
                  () => soon('Hospitals')),
              const SizedBox(width: ResqnetSpacing.md),
              tile(Icons.night_shelter_outlined, 'Shelters',
                  () => soon('Shelters')),
            ],
          ),
        ),
      ],
    );
  }

  Widget _contact() {
    return StreamBuilder<DocumentSnapshot<_Json>>(
      stream: _profile,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const ResqnetMessageCard(
            icon: Icons.error_outline,
            iconColor: ResqnetColors.red,
            message: 'Could not load contact.',
          );
        }
        if (_profile != null && !snapshot.hasData) {
          return const ResqnetLoadingCard(message: 'Loading emergency contact...');
        }
        final data = snapshot.data?.data() ?? {};
        final name = _text(data, 'emergencyContactName', 'No contact saved');
        final phone = _text(data, 'emergencyContactPhone', '');

        return ResqnetCard(
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: ResqnetColors.redSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.contact_phone, color: ResqnetColors.red),
              ),
              const SizedBox(width: ResqnetSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: ResqnetColors.textPrimary,
                      ),
                    ),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        phone,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: ResqnetColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.message, {this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ResqnetEmptyState(
      icon: Icons.info_outline,
      message: message,
      actionLabel: null,
      subtitle: null,
    )._withAction(action);
  }
}

extension on ResqnetEmptyState {
  Widget _withAction(Widget? customAction) {
    if (customAction == null) return this;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(ResqnetSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: const BoxDecoration(
                color: ResqnetColors.navyTint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: ResqnetColors.navy),
            ),
            const SizedBox(height: ResqnetSpacing.md),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ResqnetColors.textPrimary,
              ),
            ),
            const SizedBox(height: ResqnetSpacing.lg),
            customAction,
          ],
        ),
      ),
    );
  }
}
