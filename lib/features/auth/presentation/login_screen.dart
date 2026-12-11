import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors.dart';
import '../../../data/providers.dart';
import '../application/auth_controller.dart';

/// Employee sign-in screen.
class LoginScreen extends ConsumerStatefulWidget {
  /// Creates a [LoginScreen].
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  Map<String, List<String>> _serverFieldErrors = const {};
  String? _bannerError;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _serverFieldErrors = const {};
      _bannerError = null;
    });
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final result = await ref.read(authControllerProvider.notifier).login(
          employeeIdentifier: _identifierController.text.trim(),
          password: _passwordController.text,
        );

    if (!mounted) {
      return;
    }

    final error = result.errorOrNull;
    if (error != null) {
      setState(() {
        _serverFieldErrors = error.fieldErrors;
        _bannerError = error.code == AppErrorCode.validationFailed &&
                error.fieldErrors.isNotEmpty
            ? null
            : error.message;
      });
    }
  }

  String? _fieldError(String key) {
    final errors = _serverFieldErrors[key];
    if (errors == null || errors.isEmpty) {
      return null;
    }
    return errors.first;
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isSubmitting = authState.isSubmitting;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'MY CONNECT',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Sign in to your telecaller workspace',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 28),
                    if (_bannerError != null) ...[
                      Card(
                        color: theme.colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            _bannerError!,
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    TextFormField(
                      key: const Key('login_identifier_field'),
                      controller: _identifierController,
                      enabled: !isSubmitting,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Email or employee code',
                        border: const OutlineInputBorder(),
                        errorText: _fieldError('employee_identifier'),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter your email or employee code';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('login_password_field'),
                      controller: _passwordController,
                      enabled: !isSubmitting,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        border: const OutlineInputBorder(),
                        errorText: _fieldError('password'),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Enter your password';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      key: const Key('login_submit_button'),
                      onPressed: isSubmitting ? null : _submit,
                      child: isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Sign in'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      key: const Key('go_to_activate_button'),
                      onPressed:
                          isSubmitting ? null : () => context.go('/activate'),
                      child: const Text('First time here? Activate account'),
                    ),
                    if (ref.watch(isMockModeProvider)) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('mock_quick_enter_button'),
                        onPressed: isSubmitting
                            ? null
                            : () => ref.read(authControllerProvider.notifier).login(
                                  employeeIdentifier: 'ananya@myconnect.in',
                                  password: 'mock-password',
                                ),
                        icon: const Icon(Icons.play_arrow_outlined),
                        label: const Text('Enter App (Mock Mode)'),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Mock mode active (API_MODE=mock)',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
