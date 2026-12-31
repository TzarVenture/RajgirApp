import 'package:flutter/material.dart';

/// Premium motion primitives. Short, eased, never looping, and skipped entirely when the phone
/// asks for reduced motion (MediaQuery.disableAnimations).

/// Fades and rises a child into place the first time it is built.
/// Use [order] to stagger siblings (each step waits 50 ms, capped so long pages never lag).
class Reveal extends StatelessWidget {
  final Widget child;
  final int order;
  final double rise;
  const Reveal({
    super.key,
    required this.child,
    this.order = 0,
    this.rise = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final delay = (order.clamp(0, 6)) * 50;
    final total = 380 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * rise), child: c),
      ),
    );
  }
}

/// A whole number that counts up to [value] (and eases between later changes).
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final String suffix;
  const CountUp(this.value, {super.key, this.style, this.suffix = ''});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return Text('$value$suffix', style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Text('${v.round()}$suffix', style: style),
    );
  }
}

/// Scales a tappable child down slightly while pressed, like a physical button.
class PressScale extends StatefulWidget {
  final Widget child;
  const PressScale({super.key, required this.child});

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => _down = true),
    onPointerUp: (_) => setState(() => _down = false),
    onPointerCancel: (_) => setState(() => _down = false),
    child: AnimatedScale(
      scale: _down ? 0.97 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}
