import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/env.dart';
import 'router.dart';
import 'theme.dart';

/// Root widget for the MY CONNECT mobile application.
class MyConnectApp extends ConsumerWidget {
  /// Creates the root application widget.
  const MyConnectApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        final baseLabel = Env.apiBase.isEmpty ? 'local mock' : Env.apiBase;
        return Stack(
          children: [
            child,
            Positioned(
              left: 8,
              bottom: 4,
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
                      color: (Env.isMock
                              ? const Color(0xFF1E293B)
                              : const Color(0xFF0F766E))
                          .withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${Env.apiMode.toUpperCase()} • $baseLabel',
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
          ],
        );
      },
    );
  }
}
