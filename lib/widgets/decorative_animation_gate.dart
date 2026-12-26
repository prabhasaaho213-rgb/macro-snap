import 'package:flutter/material.dart';

/// Runs decorative loops only while the route is settled and visible.
/// Inherited dependencies also pause loops in hidden tabs and reduced motion.
class DecorativeAnimationGate {
  DecorativeAnimationGate(this.onChanged);

  final ValueChanged<bool> onChanged;
  Animation<double>? _primary;
  Animation<double>? _secondary;
  ModalRoute<dynamic>? _route;
  bool _allowedByMedia = true;
  bool _enabled = false;
  bool _scheduled = false;
  bool _disposed = false;

  bool get enabled => _enabled;

  void update(BuildContext context) {
    final route = ModalRoute.of(context);
    final primary = route?.animation;
    final secondary = route?.secondaryAnimation;
    if (!identical(primary, _primary)) {
      _primary?.removeStatusListener(_onStatus);
      _primary = primary;
      _primary?.addStatusListener(_onStatus);
    }
    if (!identical(secondary, _secondary)) {
      _secondary?.removeStatusListener(_onStatus);
      _secondary = secondary;
      _secondary?.addStatusListener(_onStatus);
    }
    _route = route;
    _allowedByMedia =
        TickerMode.valuesOf(context).enabled &&
        !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    _sync();
  }

  void _onStatus(AnimationStatus _) => _sync();

  bool get _ready =>
      _allowedByMedia &&
      (_route?.isCurrent ?? true) &&
      (_primary == null || _primary!.status == AnimationStatus.completed) &&
      (_secondary == null || _secondary!.status == AnimationStatus.dismissed);

  void _sync() {
    if (!_ready) {
      if (_enabled) {
        _enabled = false;
        onChanged(false);
      }
      return;
    }
    if (_enabled || _scheduled) return;
    // A newly installed route can briefly expose the completed proxy
    // animation before its push controller attaches during the first frame.
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (_disposed || !_ready || _enabled) return;
      _enabled = true;
      onChanged(true);
    });
  }

  void dispose() {
    _disposed = true;
    _primary?.removeStatusListener(_onStatus);
    _secondary?.removeStatusListener(_onStatus);
  }
}
