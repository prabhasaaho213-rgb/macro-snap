import 'package:flutter/material.dart';

/// A short, translation-only reveal for a retained navigation tab.
///
/// The child stays mounted when inactive. No full-screen opacity layer is
/// needed, and interrupted switches restart from the newly selected tab.
class TabPageReveal extends StatefulWidget {
  const TabPageReveal({
    super.key,
    required this.active,
    required this.direction,
    required this.child,
    this.animateOnMount = true,
  });

  final bool active;
  final int direction;
  final Widget child;
  final bool animateOnMount;

  @override
  State<TabPageReveal> createState() => _TabPageRevealState();
}

class _TabPageRevealState extends State<TabPageReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 1,
  );
  late Animation<Offset> _position;
  late bool _pending;
  bool _reduceMotion = false;

  void _setPosition() {
    _position = Tween<Offset>(
      begin: Offset(widget.direction < 0 ? -0.025 : 0.025, 0),
      end: Offset.zero,
    ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(_controller);
  }

  @override
  void initState() {
    super.initState();
    _setPosition();
    _pending = widget.active && widget.animateOnMount;
  }

  void _reveal() {
    _pending = false;
    if (_reduceMotion) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion) {
      _pending = false;
      _controller.value = 1;
    } else if (_pending) {
      _reveal();
    }
  }

  @override
  void didUpdateWidget(covariant TabPageReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _setPosition();
      _reveal();
    } else if (!widget.active && oldWidget.active) {
      _pending = false;
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(position: _position, child: widget.child);
  }
}
