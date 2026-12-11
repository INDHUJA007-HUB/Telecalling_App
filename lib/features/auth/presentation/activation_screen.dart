import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors.dart';
import '../application/auth_controller.dart';

/// Account activation screen for setting a password with a one-time code.
class ActivationScreen extends ConsumerStatefulWidget {
  /// Creates an [ActivationScreen].
  const ActivationScreen({super.key});

  @override
  ConsumerState<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends ConsumerState<ActivationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _codeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  Map<String, List<String>> _serverFieldErrors = const {};
  String? _bannerError;

  @override
  void dispose() {
    _identifierController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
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

    final result = await ref.read(authControllerProvider.notifier).activate(
          employeeIdentifier: _identifierController.text.trim(),
          activationCode: _codeController.text.trim(),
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
    final isSubmitting = ref.watch(authControllerProvider).isSubmitting;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Activate account')),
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
                      key: const Key('activate_identifier_field'),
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
                      key: const Key('activate_code_field'),
                      controller: _codeController,
                      enabled: !isSubmitting,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'One-time activation code',
                        border: const OutlineInputBorder(),
                        errorText: _fieldError('activation_code'),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Enter your activation code';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('activate_password_field'),
                      controller: _passwordController,
                      enabled: !isSubmitting,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'New password (min 8 characters)',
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
                        if (value == null || value.length < 8) {
                          return 'Password must be at least 8 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('activate_confirm_field'),
                      controller: _confirmController,
                      enabled: !isSubmitting,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Confirm password',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'Passwords do not match';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      key: const Key('activate_submit_button'),
                      onPressed: isSubmitting ? null : _submit,
                      child: isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Activate & Sign in'),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      key: const Key('go_to_login_button'),
                      onPressed:
                          isSubmitting ? null : () => context.go('/login'),
                      child: const Text('Already activated? Sign in'),
                    ),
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
