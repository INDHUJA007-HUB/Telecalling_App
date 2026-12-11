import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../../core/errors.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/widgets/widgets.dart';
import '../../../data/providers.dart';
import '../../auth/application/auth_controller.dart';
import '../application/profile_controller.dart';

/// Employee profile, availability toggle, and sign-out screen.
class ProfileScreen extends ConsumerStatefulWidget {
  /// Creates a [ProfileScreen].
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _updatingAvailability = false;
  bool? _notificationsEnabled;

  @override
  void initState() {
    super.initState();
    Future.microtask(_refreshNotificationStatus);
  }

  Future<void> _refreshNotificationStatus() async {
    final enabled =
        await ref.read(notificationServiceProvider).areNotificationsEnabled();
    if (mounted) {
      setState(() => _notificationsEnabled = enabled);
    }
  }

  Future<void> _changeAvailability(Availability target) async {
    if (_updatingAvailability) {
      return;
    }
    setState(() => _updatingAvailability = true);
    final error = await ref
        .read(profileControllerProvider.notifier)
        .setAvailability(target);
    if (!mounted) {
      return;
    }
    setState(() => _updatingAvailability = false);

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileControllerProvider);
    final isSigningOut = ref.watch(authControllerProvider).isSubmitting;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profileAsync.when(
        loading: () => const LoadingView(message: 'Loading profile...'),
        error: (error, _) {
          final message = error is AppError
              ? error.message
              : 'Could not load profile.';
          return ErrorView(
            message: message,
            onRetry: () => ref.read(profileControllerProvider.notifier).refresh(),
          );
        },
        data: (profile) => RefreshIndicator(
          onRefresh: () =>
              ref.read(profileControllerProvider.notifier).refresh(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ProfileHeaderCard(profile: profile),
              const SizedBox(height: 16),
              _DetailsCard(profile: profile),
              const SizedBox(height: 16),
              _AvailabilityCard(
                availability: profile.availability,
                isUpdating: _updatingAvailability,
                onChanged: _changeAvailability,
              ),
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      key: const Key('profile_notifications_tile'),
                      leading: Icon(
                        _notificationsEnabled == false
                            ? Icons.notifications_off_outlined
                            : Icons.notifications_active_outlined,
                      ),
                      title: const Text('Notification alerts'),
                      subtitle: Text(
                        _notificationsEnabled == false
                            ? 'Notifications disabled — tap to open settings'
                            : 'Channel "$kCallsNotificationChannelName" enabled',
                      ),
                      trailing: _notificationsEnabled == false
                          ? TextButton(
                              key: const Key(
                                'profile_open_notification_settings_button',
                              ),
                              onPressed: () => ref
                                  .read(notificationServiceProvider)
                                  .openNotificationSettings(),
                              child: const Text('Settings'),
                            )
                          : const Icon(Icons.open_in_new),
                      onTap: () => ref
                          .read(notificationServiceProvider)
                          .openNotificationSettings(),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const Key('profile_oem_push_help_tile'),
                      leading: const Icon(Icons.battery_saver_outlined),
                      title: const Text('Push delivery troubleshooting'),
                      subtitle: const Text(
                        'Autostart & battery steps for Vivo, Oppo, Xiaomi',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/notifications/troubleshoot'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (ref.watch(documentsFeatureEnabledProvider)) ...[
                Card(
                  child: ListTile(
                    key: const Key('profile_documents_tile'),
                    leading: const Icon(Icons.folder_shared_outlined),
                    title: const Text('Private documents'),
                    subtitle: const Text('Upload & view encrypted S3 files'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/documents'),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('profile_sign_out_button'),
                onPressed: isSigningOut
                    ? null
                    : () => ref.read(authControllerProvider.notifier).logout(),
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final initials = _initials(profile.name);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              child: Text(
                initials,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  StatusChip.availability(context, profile.availability),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.profile});

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.business_outlined),
            title: const Text('Branch'),
            subtitle: Text(profile.branch.name),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.group_outlined),
            title: const Text('Team'),
            subtitle: Text(profile.team?.name ?? 'No team assigned'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.dialpad_outlined),
            title: const Text('Extension'),
            subtitle: Text(profile.extension_),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.phone_outlined),
            title: const Text('Registered calling number'),
            subtitle: Text(profile.registeredPhone ?? 'Not configured'),
          ),
        ],
      ),
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({
    required this.availability,
    required this.isUpdating,
    required this.onChanged,
  });

  final Availability availability;
  final bool isUpdating;
  final ValueChanged<Availability> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isOnCall = availability == Availability.onACall;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Availability',
                  style: theme.textTheme.titleMedium,
                ),
                const Spacer(),
                if (isUpdating)
                  const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (isOnCall) ...[
              StatusChip.availability(context, Availability.onACall),
              const SizedBox(height: 8),
              Text(
                'On a call (read-only while a call is active).',
                key: const Key('on_a_call_readonly_note'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ] else
              SegmentedButton<Availability>(
                key: const Key('availability_segmented_button'),
                segments: const [
                  ButtonSegment(
                    value: Availability.available,
                    label: Text('Available'),
                    icon: Icon(Icons.check_circle_outline),
                  ),
                  ButtonSegment(
                    value: Availability.unavailable,
                    label: Text('Unavailable'),
                    icon: Icon(Icons.pause_circle_outline),
                  ),
                ],
                selected: {
                  availability == Availability.unavailable
                      ? Availability.unavailable
                      : Availability.available,
                },
                onSelectionChanged: isUpdating
                    ? null
                    : (selection) {
                        if (selection.isNotEmpty) {
                          onChanged(selection.first);
                        }
                      },
              ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) {
    return 'MC';
  }
  if (parts.length == 1) {
    return parts.first[0].toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}
