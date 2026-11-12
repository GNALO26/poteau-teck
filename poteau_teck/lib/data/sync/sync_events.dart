import 'dart:async';

/// Signale les écritures locales pour déclencher une synchronisation
/// différée, sans coupler les dépôts aux providers Riverpod.
abstract final class SyncEvents {
  static final StreamController<void> _controller =
      StreamController<void>.broadcast();

  static Stream<void> get mutations => _controller.stream;

  static void notifyMutation() {
    if (!_controller.isClosed) _controller.add(null);
  }
}
