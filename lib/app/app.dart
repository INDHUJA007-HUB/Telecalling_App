import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_config.dart';
import 'router.dart';
import 'theme.dart';

/// Exposed configuration validation error (`null` when valid or mock mode).
///
/// Overridable in widget tests to verify fail-fast behavior cleanly.
final liveConfigErrorProvider = Provider<String?>((_) {
  return AppConfig.liveConfigError;
});

/// Root widget for the MY CONNECT mobile application.
class MyConnectApp extends ConsumerWidget {
  /// Creates the root application widget.
  const MyConnectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configError = ref.watch(liveConfigErrorProvider);
    if (configError != null) {
      return MaterialApp(
        title: 'MY CONNECT',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: _ConfigErrorScreen(message: configError),
      );
    }

    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'MY CONNECT',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: router,
      builder: (context, child) {
        if (!kDebugMode || child == null) {
          return child ?? const SizedBox.shrink();
        }
        final hostLabel = AppConfig.apiBaseHost.isNotEmpty
            ? AppConfig.apiBaseHost
            : (AppConfig.isMock ? 'local mock' : 'unconfigured');
        final reverbLabel =
            AppConfig.reverbHost.isNotEmpty ? AppConfig.reverbHost : 'off';

        return Stack(
          children: [
            child,
            Positioned(
              left: 8,
              right: 8,
              bottom: 4,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: IgnorePointer(
                child: SafeArea(
                  top: false,
                  child: Container(
                    key: const Key('debug_api_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: (AppConfig.isMock
                              ? const Color(0xFF1E293B)
                              : const Color(0xFF0F766E))
                          .withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${AppConfig.apiMode.toUpperCase()} • $hostLabel • reverb: $reverbLabel',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ConfigErrorScreen extends StatelessWidget {
  const _ConfigErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      key: const Key('live_config_error_screen'),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: theme.colorScheme.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Live Configuration Error',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        kDebugMode
                            ? message
                            : 'App backend configuration is missing or invalid.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (kDebugMode) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'flutter run --dart-define-from-file=env/dev.json',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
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
