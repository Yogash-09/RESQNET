import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/theme/resqnet_theme.dart';
import '../../services/auth_service.dart';
import '../../widgets/resqnet_app_bar.dart';
import '../../widgets/resqnet_asset_icon.dart';
import '../../widgets/resqnet_card.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/tracking_widgets.dart';
import 'about_resqnet_screen.dart';
import 'edit_profile_screen.dart';
import 'emergency_contacts_screen.dart';
import 'privacy_permissions_screen.dart';
import 'saved_addresses_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  String _text(Map<String, dynamic> data, String key,
      [String fallback = 'Not set']) {
    final value = data[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  Future<void> _logout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out of RESQNET?'),
        content: const Text(
          'You will need to sign in again to submit SOS reports.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: ResqnetColors.red),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await AuthService().logout();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid;

    return Theme(
      data: ResqnetTheme.light,
      child: Scaffold(
        backgroundColor: ResqnetColors.bg,
        appBar: const ResqnetAppBar(
          title: 'Profile',
          automaticallyImplyLeading: false,
        ),
        body: ListView(
          padding: const EdgeInsets.all(ResqnetSpacing.lg),
          children: [
            if (uid == null)
              const InfoCard('Signed out', [
                Text('Please log in again to view your profile.'),
              ])
            else
              LiveDocument(
                path: 'users/$uid',
                builder: (data) {
                  final map = data ?? <String, dynamic>{};
                  final name = _text(map, 'fullName', 'Citizen');
                  final email = _text(
                    map,
                    'email',
                    user?.email ?? 'Not available',
                  );
                  final phone = _text(map, 'phoneNumber');
                  final bloodGroup = _text(map, 'bloodGroup', '');
                  final emergencyName = _text(map, 'emergencyContactName');
                  final emergencyPhone = _text(map, 'emergencyContactPhone', '');

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ResqnetCard(
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: ResqnetColors.navy,
                              foregroundColor: Colors.white,
                              child: Text(
                                name.characters.first.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: ResqnetSpacing.lg),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: ResqnetColors.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    email,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: ResqnetColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: ResqnetSpacing.xs,
                                    runSpacing: ResqnetSpacing.xs,
                                    children: [
                                      if (phone != 'Not set')
                                        StatusBadge(
                                          label: phone,
                                          foreground: ResqnetColors.navy,
                                          background: ResqnetColors.navyTint,
                                          icon: Icons.phone_outlined,
                                        ),
                                      if (bloodGroup.isNotEmpty)
                                        StatusBadge(
                                          label: 'Blood: $bloodGroup',
                                          foreground: ResqnetColors.red,
                                          background: ResqnetColors.redSoft,
                                          icon: Icons.bloodtype_outlined,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      InfoCard(
                        'Primary Emergency Contact',
                        [
                          InfoRow('Name', emergencyName),
                          if (emergencyPhone.isNotEmpty)
                            InfoRow('Phone', emergencyPhone),
                        ],
                        trailing: TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const EmergencyContactsScreen(),
                            ),
                          ),
                          child: const Text('Manage'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            const ResqnetSectionTitle('Account'),
            ResqnetCard(
              padding: const EdgeInsets.symmetric(
                horizontal: ResqnetSpacing.lg,
                vertical: ResqnetSpacing.xs,
              ),
              child: Column(
                children: [
                  _menuTile(
                    context,
                    icon: Icons.edit_outlined,
                    title: 'Edit Profile',
                    subtitle: 'Name, phone number, blood group & medical notes',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const EditProfileScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: ResqnetColors.divider),
                  _menuTile(
                    context,
                    icon: Icons.contact_phone_outlined,
                    assetPath: 'assets/images/Phone.png',
                    title: 'Emergency Contacts',
                    subtitle: 'Trusted family or friends for emergencies',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const EmergencyContactsScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: ResqnetColors.divider),
                  _menuTile(
                    context,
                    icon: Icons.bookmark_border,
                    title: 'Saved Addresses',
                    subtitle: 'Home, work, and frequent locations',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SavedAddressesScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const ResqnetSectionTitle('Preferences & Info'),
            ResqnetCard(
              padding: const EdgeInsets.symmetric(
                horizontal: ResqnetSpacing.lg,
                vertical: ResqnetSpacing.xs,
              ),
              child: Column(
                children: [
                  _menuTile(
                    context,
                    icon: Icons.settings_outlined,
                    title: 'Settings',
                    subtitle: 'Alert preferences & distance units',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsScreen()),
                    ),
                  ),
                  const Divider(height: 1, color: ResqnetColors.divider),
                  _menuTile(
                    context,
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy & Permissions',
                    subtitle: 'GPS, location permissions, and data privacy',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPermissionsScreen(),
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: ResqnetColors.divider),
                  _menuTile(
                    context,
                    icon: Icons.info_outline,
                    title: 'About RESQNET',
                    subtitle: 'App version, emergency notice & roadmap',
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AboutResqnetScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: ResqnetSpacing.sm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ResqnetColors.red,
                side: BorderSide(
                  color: ResqnetColors.red.withValues(alpha: 0.4),
                ),
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed: () => _logout(context),
              icon: const Icon(Icons.logout),
              label: const Text('Log Out'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuTile(
    BuildContext context, {
    required IconData icon,
    String? assetPath,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 12,
      leading: Container(
        width: 40,
        height: 40,
        padding: assetPath != null ? const EdgeInsets.all(6) : EdgeInsets.zero,
        decoration: BoxDecoration(
          color: ResqnetColors.navyTint,
          borderRadius: BorderRadius.circular(10),
        ),
        child: assetPath != null
            ? ResqnetAssetIcon(
                assetPath: assetPath,
                fallbackIcon: icon,
                fallbackColor: ResqnetColors.navy,
                size: 26,
              )
            : Icon(icon, color: ResqnetColors.navy, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: ResqnetColors.navy,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12.5, color: ResqnetColors.muted),
      ),
      trailing: const Icon(Icons.chevron_right, color: ResqnetColors.muted),
      onTap: onTap,
    );
  }
}
