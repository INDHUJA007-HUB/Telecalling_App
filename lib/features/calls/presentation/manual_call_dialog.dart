import 'package:material_ui/material_ui.dart';

import '../../../core/formatters.dart';

/// Dialog for manual outbound E.164 dialing with a `+91` helper.
///
/// Returns the normalized E.164 phone number when submitted, or `null`.
class ManualCallDialog extends StatefulWidget {
  /// Creates a [ManualCallDialog].
  const ManualCallDialog({super.key});

  @override
  State<ManualCallDialog> createState() => _ManualCallDialogState();
}

class _ManualCallDialogState extends State<ManualCallDialog> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _applyPlus91() {
    final text = _phoneController.text.trim();
    if (!text.startsWith('+')) {
      final cleaned = text.replaceAll(RegExp(r'[\s\-()]'), '');
      final next = cleaned.startsWith('91') && cleaned.length > 10
          ? '+$cleaned'
          : '+91$cleaned';
      _phoneController
        ..text = next
        ..selection = TextSelection.collapsed(offset: next.length);
    }
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    Navigator.of(context).pop(normalizeIndiaE164(_phoneController.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Manual call'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              key: const Key('manual_dial_phone_field'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Phone number (E.164)',
                hintText: '+919876543210',
                border: const OutlineInputBorder(),
                suffixIcon: TextButton(
                  key: const Key('manual_dial_plus91_button'),
                  onPressed: _applyPlus91,
                  child: const Text('+91'),
                ),
              ),
              validator: validatePhoneE164,
            ),
            const SizedBox(height: 8),
            Text(
              '10-digit Indian numbers automatically use +91.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          key: const Key('manual_dial_submit_button'),
          onPressed: _submit,
          icon: const Icon(Icons.call),
          label: const Text('Call'),
        ),
      ],
    );
  }
}
