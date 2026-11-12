/// Résultat explicite d'une opération métier, prêt pour un futur backend.
sealed class Result<T> {
  const Result();

  bool get isSuccess => this is Ok<T>;
  bool get isFailure => this is Err<T>;

  T? get valueOrNull => switch (this) {
        Ok<T>(:final value) => value,
        Err<T>() => null,
      };

  String? get errorOrNull => switch (this) {
        Ok<T>() => null,
        Err<T>(:final message) => message,
      };

  R fold<R>(R Function(T value) onOk, R Function(String message) onErr) {
    return switch (this) {
      Ok<T>(:final value) => onOk(value),
      Err<T>(:final message) => onErr(message),
    };
  }
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);

  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.message);

  final String message;
}
