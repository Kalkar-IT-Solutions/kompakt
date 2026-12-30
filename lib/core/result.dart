/// The outcome of a recoverable operation: a value or a typed failure.
/// Recoverable failures are values; only bugs throw.
sealed class Result<T, F> {
  const new();
}

/// The operation succeeded with [value].
final class Ok<T, F> extends Result<T, F> {
  const new(this.value);

  final T value;
}

/// The operation failed with [failure].
final class Err<T, F> extends Result<T, F> {
  const new(this.failure);

  final F failure;
}
