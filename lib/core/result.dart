import 'errors.dart';

/// Represents a cursor-paginated list returned by the API.
class CursorPage<T> {
  /// Creates a [CursorPage].
  const CursorPage({
    required this.items,
    required this.nextCursor,
  });

  /// Items in this page.
  final List<T> items;

  /// Opaque cursor for the next page, or `null` when no more pages exist.
  final String? nextCursor;

  /// Whether another page is available.
  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;
}

/// Represents the outcome of a repository or service call.
sealed class Result<T> {
  const Result();

  /// Returns `true` when this is [Success].
  bool get isSuccess => this is Success<T>;

  /// Returns the wrapped value if [Success], otherwise `null`.
  T? get valueOrNull => switch (this) {
        Success<T>(:final value) => value,
        Failure<T>() => null,
      };

  /// Returns the wrapped [AppError] if [Failure], otherwise `null`.
  AppError? get errorOrNull => switch (this) {
        Success<T>() => null,
        Failure<T>(:final error) => error,
      };

  /// Pattern-matches both branches of this result.
  R when<R>({
    required R Function(T value) success,
    required R Function(AppError error) failure,
  }) =>
      switch (this) {
        Success<T>(:final value) => success(value),
        Failure<T>(:final error) => failure(error),
      };
}

/// Successful [Result] containing [value].
final class Success<T> extends Result<T> {
  /// Creates a [Success] result.
  const Success(this.value);

  /// The returned value.
  final T value;
}

/// Failed [Result] containing an [AppError].
final class Failure<T> extends Result<T> {
  /// Creates a [Failure] result.
  const Failure(this.error);

  /// The normalized application error.
  final AppError error;
}
