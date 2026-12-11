import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

import '../../app/theme.dart';

/// Compact pill displaying a status label with semantic color styling.
class StatusChip extends StatelessWidget {
  /// Creates a generic [StatusChip].
  const StatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  /// Creates a [StatusChip] for a technical [CallStatus].
  factory StatusChip.callStatus(BuildContext context, CallStatus status) {
    final palette =
        Theme.of(context).extension<CallStatusColors>() ?? CallStatusColors.light;
    final label = switch (status) {
      CallStatus.reserved || CallStatus.connecting => 'Connecting',
      CallStatus.answered => 'Answered',
      CallStatus.busy => 'Busy',
      CallStatus.unanswered => 'Unanswered',
      CallStatus.failed => 'Failed',
      CallStatus.ended => 'Ended',
      CallStatus.unknownDefaultOpenApi => 'Unknown',
    };
    return StatusChip(
      label: label,
      color: palette.forCallStatus(status),
    );
  }

  /// Creates a [StatusChip] for employee [Availability].
  factory StatusChip.availability(
    BuildContext context,
    Availability availability,
  ) {
    final palette =
        Theme.of(context).extension<CallStatusColors>() ?? CallStatusColors.light;
    return switch (availability) {
      Availability.available => StatusChip(
          label: 'Available',
          color: palette.answered,
          icon: Icons.check_circle_outline,
        ),
      Availability.unavailable => StatusChip(
          label: 'Unavailable',
          color: palette.unanswered,
          icon: Icons.pause_circle_outline,
        ),
      Availability.onACall => StatusChip(
          label: 'On a call',
          color: palette.connecting,
          icon: Icons.phone_in_talk,
        ),
      Availability.unknownDefaultOpenApi => StatusChip(
          label: 'Unknown',
          color: palette.unanswered,
        ),
    };
  }

  /// Display text inside the chip.
  final String label;

  /// Semantic accent color for text, border, and tinted background.
  final Color color;

  /// Optional leading icon.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
