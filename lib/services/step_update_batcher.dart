import 'dart:async';

/// Coalesces frequent sensor events while keeping the in-memory count current.
/// A trailing update delivers the final reading when walking stops.
class StepUpdateBatcher {
  StepUpdateBatcher({
    required this.onDisplay,
    required this.onPersist,
    this.displayInterval = const Duration(seconds: 1),
    this.persistInterval = const Duration(seconds: 5),
  });

  final void Function() onDisplay;
  final Future<void> Function() onPersist;
  final Duration displayInterval;
  final Duration persistInterval;
  Timer? _displayTimer;
  Timer? _persistTimer;
  Future<void> _saving = Future<void>.value();
  bool _displayPending = false;
  bool _persistPending = false;

  void changed() {
    _persistPending = true;
    _persistTimer ??= Timer(persistInterval, () {
      _persistTimer = null;
      if (!_persistPending) return;
      _persistPending = false;
      _saving = onPersist();
      unawaited(_saving);
    });
    if (_displayTimer == null) {
      _emitDisplay();
    } else {
      _displayPending = true;
    }
  }

  void _emitDisplay() {
    _displayPending = false;
    onDisplay();
    _displayTimer = Timer(displayInterval, () {
      _displayTimer = null;
      if (_displayPending) _emitDisplay();
    });
  }

  /// Flush before stopping, switching accounts, or leaving the foreground.
  Future<void> flush() async {
    _displayTimer?.cancel();
    _persistTimer?.cancel();
    _displayTimer = null;
    _persistTimer = null;
    final display = _displayPending;
    final persist = _persistPending;
    _displayPending = false;
    _persistPending = false;
    if (display) onDisplay();
    if (persist) _saving = onPersist();
    await _saving;
  }
}
