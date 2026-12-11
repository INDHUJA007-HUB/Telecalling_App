import 'package:material_ui/material_ui.dart';
import 'package:myconnect_api/myconnect_api.dart';

/// Semantic status colors exposed on [ThemeData.extensions].
@immutable
class CallStatusColors extends ThemeExtension<CallStatusColors> {
  /// Creates a [CallStatusColors] extension.
  const CallStatusColors({
    required this.connecting,
    required this.answered,
    required this.busy,
    required this.unanswered,
    required this.failed,
    required this.ended,
  });

  /// Color for `connecting` / `reserved` calls.
  final Color connecting;

  /// Color for `answered` calls.
  final Color answered;

  /// Color for `busy` calls.
  final Color busy;

  /// Color for `unanswered` calls.
  final Color unanswered;

  /// Color for `failed` calls.
  final Color failed;

  /// Color for `ended` calls.
  final Color ended;

  /// Light-mode palette.
  static const light = CallStatusColors(
    connecting: Color(0xFF1565C0),
    answered: Color(0xFF2E7D32),
    busy: Color(0xFFEF6C00),
    unanswered: Color(0xFF616161),
    failed: Color(0xFFC62828),
    ended: Color(0xFF3949AB),
  );

  /// Dark-mode palette.
  static const dark = CallStatusColors(
    connecting: Color(0xFF64B5F6),
    answered: Color(0xFF81C784),
    busy: Color(0xFFFFB74D),
    unanswered: Color(0xFFBDBDBD),
    failed: Color(0xFFE57373),
    ended: Color(0xFF9FA8DA),
  );

  /// Resolves the color for a technical [CallStatus].
  Color forCallStatus(CallStatus status) => switch (status) {
        CallStatus.reserved || CallStatus.connecting => connecting,
        CallStatus.answered => answered,
        CallStatus.busy => busy,
        CallStatus.unanswered => unanswered,
        CallStatus.failed => failed,
        CallStatus.ended || CallStatus.unknownDefaultOpenApi => ended,
      };

  @override
  CallStatusColors copyWith({
    Color? connecting,
    Color? answered,
    Color? busy,
    Color? unanswered,
    Color? failed,
    Color? ended,
  }) {
    return CallStatusColors(
      connecting: connecting ?? this.connecting,
      answered: answered ?? this.answered,
      busy: busy ?? this.busy,
      unanswered: unanswered ?? this.unanswered,
      failed: failed ?? this.failed,
      ended: ended ?? this.ended,
    );
  }

  @override
  CallStatusColors lerp(ThemeExtension<CallStatusColors>? other, double t) {
    if (other is! CallStatusColors) {
      return this;
    }
    return CallStatusColors(
      connecting: Color.lerp(connecting, other.connecting, t) ?? connecting,
      answered: Color.lerp(answered, other.answered, t) ?? answered,
      busy: Color.lerp(busy, other.busy, t) ?? busy,
      unanswered: Color.lerp(unanswered, other.unanswered, t) ?? unanswered,
      failed: Color.lerp(failed, other.failed, t) ?? failed,
      ended: Color.lerp(ended, other.ended, t) ?? ended,
    );
  }
}

/// Application Material 3 light and dark themes.
abstract final class AppTheme {
  static const _seed = Color(0xFF283593);

  /// Light Material 3 theme.
  static ThemeData light() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _seed,
        brightness: Brightness.light,
      ),
      extensions: const [CallStatusColors.light],
    );
  }

  /// Dark Material 3 theme.
  static ThemeData dark() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _seed,
        brightness: Brightness.dark,
      ),
      extensions: const [CallStatusColors.dark],
    );
  }
}
