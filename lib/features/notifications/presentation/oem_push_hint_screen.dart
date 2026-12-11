import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/notification_service.dart';

/// One-time troubleshooting hint for Vivo, Oppo, and Xiaomi devices when push
/// notifications are delayed or disabled by OEM battery/autostart managers.
class OemPushHintScreen extends ConsumerStatefulWidget {
  /// Creates an [OemPushHintScreen].
  const OemPushHintScreen({super.key});

  @override
  ConsumerState<OemPushHintScreen> createState() => _OemPushHintScreenState();
}

class _OemPushHintScreenState extends ConsumerState<OemPushHintScreen> {
  Future<void> _openSettings() async {
    await ref.read(notificationServiceProvider).markPushTroubleshootingHintShown();
    await ref.read(notificationServiceProvider).openNotificationSettings();
  }

  Future<void> _dismiss() async {
    await ref.read(notificationServiceProvider).markPushTroubleshootingHintShown();
    if (!mounted) {
      return;
    }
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
      appBar: AppBar(title: const Text('Push Delivery Help')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(
              Icons.battery_saver_outlined,
              size: 48,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Not receiving call or callback alerts?',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Some Android phones pause background push delivery unless '
              'Autostart and Unrestricted battery settings are enabled for MY CONNECT.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            const _OemGuideCard(
              title: 'Vivo / iQOO (FuntouchOS / OriginOS)',
              steps: [
                'Settings -> Apps -> MY CONNECT -> Permissions -> Autostart: ON.',
                'Settings -> Battery -> Background power consumption -> MY CONNECT: Allow high background power usage.',
              ],
            ),
            const SizedBox(height: 12),
            const _OemGuideCard(
              title: 'Oppo / Realme / OnePlus (ColorOS)',
              steps: [
                'Settings -> Apps -> App management -> MY CONNECT -> Battery usage: Allow background activity & Allow auto-launch.',
                'Recent apps -> tap menu on MY CONNECT -> Lock app so it stays active.',
              ],
            ),
            const SizedBox(height: 12),
            const _OemGuideCard(
              title: 'Xiaomi / Redmi / POCO (MIUI / HyperOS)',
              steps: [
                'Settings -> Apps -> Manage apps -> MY CONNECT -> Autostart: ON.',
                'Settings -> Apps -> Manage apps -> MY CONNECT -> Battery saver: No restrictions.',
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Also ensure channel "$kCallsNotificationChannelName" '
              '($kCallsNotificationChannelId) is enabled in Android notification settings.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('oem_open_settings_button'),
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined),
              label: const Text('Open notification settings'),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('oem_hint_got_it_button'),
              onPressed: _dismiss,
              child: const Text('Got it'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OemGuideCard extends StatelessWidget {
  const _OemGuideCard({
    required this.title,
    required this.steps,
  });

  final String title;
  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final step in steps)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• '),
                    Expanded(child: Text(step, style: theme.textTheme.bodySmall)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
