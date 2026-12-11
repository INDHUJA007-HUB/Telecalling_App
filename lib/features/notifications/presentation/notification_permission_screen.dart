import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/notification_service.dart';

/// Post-sign-in explanation screen requesting Android 13+ `POST_NOTIFICATIONS`.
class NotificationPermissionScreen extends ConsumerStatefulWidget {
  /// Creates a [NotificationPermissionScreen].
  const NotificationPermissionScreen({super.key});

  @override
  ConsumerState<NotificationPermissionScreen> createState() =>
      _NotificationPermissionScreenState();
}

class _NotificationPermissionScreenState
    extends ConsumerState<NotificationPermissionScreen> {
  bool _isRequesting = false;
  bool _notificationsDisabled = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final enabled =
          await ref.read(notificationServiceProvider).areNotificationsEnabled();
      if (mounted && !enabled) {
        setState(() => _notificationsDisabled = true);
      }
    });
  }

  Future<void> _allow() async {
    setState(() => _isRequesting = true);
    final granted =
        await ref.read(notificationServiceProvider).requestPermission();
    if (!mounted) {
      return;
    }
    setState(() {
      _isRequesting = false;
      _notificationsDisabled = !granted;
    });
    if (granted) {
      _finish();
    }
  }

  Future<void> _openSettings() async {
    await ref.read(notificationServiceProvider).openNotificationSettings();
  }

  Future<void> _skip() async {
    await ref.read(notificationServiceProvider).markPermissionPromptShown();
    if (!mounted) {
      return;
    }
    _finish();
  }

  void _finish() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/today');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Enable Notifications')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - 48).clamp(0.0, double.infinity),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Icons.notifications_active_outlined,
                        size: 64,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Never miss an inbound call or callback',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'MY CONNECT uses notifications to alert you about '
                        'incoming calls, newly assigned leads, due follow-ups, and '
                        'pending call outcomes.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (_notificationsDisabled) ...[
                        const SizedBox(height: 16),
                        Text(
                          'Notifications are currently turned off in Android settings. '
                          'Open system settings to enable "$kCallsNotificationChannelName".',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      FilledButton(
                        key: const Key('notifications_allow_button'),
                        onPressed: _isRequesting ? null : _allow,
                        child: _isRequesting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Allow notifications'),
                      ),
                      if (_notificationsDisabled) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          key: const Key('notifications_open_settings_button'),
                          onPressed: _openSettings,
                          icon: const Icon(Icons.settings_outlined),
                          label: const Text('Open notification settings'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      TextButton(
                        key: const Key('notifications_not_now_button'),
                        onPressed: _isRequesting ? null : _skip,
                        child: const Text('Not now'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
