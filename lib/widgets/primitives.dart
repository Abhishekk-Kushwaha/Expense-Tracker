import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../theme/tokens.dart';
import '../utils/format.dart';

/// Wrap anything tappable in this. It shrinks a little on press, springs back
/// on release and ticks the haptic motor. This alone makes an app feel premium.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.96,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: _down ? const Duration(milliseconds: 90) : const Duration(milliseconds: 380),
        curve: _down ? Curves.easeOut : Curves.easeOutBack, // soft spring back
        child: widget.child,
      ),
    );
  }
}

/// White rounded card.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({super.key, required this.child, this.padding, this.onTap});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(Gap.card),
      decoration: BoxDecoration(
        color: context.c.surface,
        borderRadius: BorderRadius.circular(R.card),
      ),
      child: child,
    );
    return onTap == null ? card : Pressable(scale: 0.98, onTap: onTap, child: card);
  }
}

/// The soft aurora gradient card with a fine dot texture (the hero look).
class HeroGradientCard extends StatelessWidget {
  const HeroGradientCard({super.key, required this.child, this.padding, this.tint = 0, this.colors});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  /// Custom 4-stop gradient (overrides [tint]); the last color also glows
  /// in the bottom-right corner.
  final List<Color>? colors;

  /// 0 = lavender/pink/peach (overview), 1 = peach/cream (accounts),
  /// 2 = blue/lavender (profile).
  final int tint;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final colors = this.colors ?? switch (tint) {
      1 => [c.heroD.withValues(alpha: 0.55), c.heroB, c.heroC.withValues(alpha: 0.8), c.heroD],
      2 => [c.heroA, c.heroB, c.heroC, c.heroD.withValues(alpha: 0.7)],
      _ => [c.heroA, c.heroB, c.heroC.withValues(alpha: 0.9), c.heroD],
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(R.card),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
            stops: const [0, 0.45, 0.78, 1],
          ),
        ),
        child: DecoratedBox(
          // A warm glow in the bottom-right corner.
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(1.1, 1.1),
              radius: 0.9,
              colors: [colors.last, colors.last.withValues(alpha: 0)],
            ),
          ),
          child: CustomPaint(
            painter: _DotPainter(c.ink.withValues(alpha: 0.045)),
            child: Container(
              width: double.infinity,
              padding: padding ?? const EdgeInsets.all(Gap.card),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(R.card),
                border: Border.all(
                    color: Colors.white.withValues(
                        alpha: Theme.of(context).brightness == Brightness.dark ? 0.07 : 0.5)),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    const step = 5.0;
    for (double y = 0; y < size.height; y += step) {
      final shift = (y / step).floor().isOdd ? step / 2 : 0;
      for (double x = shift.toDouble(); x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 0.6, p);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.color != color;
}

/// Segmented control with a thumb that glides between options.
class SegmentedPill<V> extends StatelessWidget {
  const SegmentedPill({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.expand = false,
    this.dense = false,
    this.background,
  });

  final List<V> values;
  final V selected;
  final String Function(V) label;
  final ValueChanged<V> onChanged;
  final bool expand; // fill the width (filter tabs) or hug content
  final bool dense;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final i = math.max(0, values.indexOf(selected));
    final n = values.length;
    final pad = dense ? 4.0 : 5.0;
    final row = Stack(
      children: [
        Positioned.fill(
          child: AnimatedAlign(
            duration: Motion.med,
            curve: Motion.emphasized,
            alignment: Alignment(n == 1 ? 0 : -1 + 2 * i / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: c.ink,
                  borderRadius: BorderRadius.circular(R.pill),
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            for (final v in values)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (v == selected) return;
                    HapticFeedback.selectionClick();
                    onChanged(v);
                  },
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: expand ? 4 : (dense ? 14 : 18),
                        vertical: dense ? 9 : 12),
                    child: Center(
                      // Shrinks the label instead of cutting it on narrow phones.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AnimatedDefaultTextStyle(
                          duration: Motion.fast,
                          style: T.body(v == selected ? c.inkInverse : c.muted,
                              size: dense ? 14 : 16, weight: FontWeight.w600),
                          child: Text(label(v), maxLines: 1, softWrap: false),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
    final box = Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: background ?? c.surface,
        borderRadius: BorderRadius.circular(R.pill),
      ),
      child: row,
    );
    return expand ? box : IntrinsicWidth(child: box);
  }
}

/// Money that counts up/down smoothly whenever the value changes.
class AmountText extends StatelessWidget {
  const AmountText(this.paise, {super.key, required this.style, this.sign = false});
  final int paise;
  final TextStyle style;
  final bool sign;

  @override
  Widget build(BuildContext context) {
    final hidden = MoneyScope.of(context).hideAmounts;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: paise.toDouble()),
      duration: Motion.slow,
      curve: Motion.out,
      builder: (_, v, __) =>
          Text(money(v.round(), sign: sign, hidden: hidden), style: style, maxLines: 1),
    );
  }
}

/// The giant hero number with a small raised ₹, like "₹0".
class HeroAmount extends StatelessWidget {
  const HeroAmount(this.paise, {super.key, this.size = 72});
  final int paise;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hidden = MoneyScope.of(context).hideAmounts;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: paise / 100),
      duration: const Duration(milliseconds: 900),
      curve: Motion.emphasized,
      builder: (_, v, __) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: size * 0.04, right: 2),
            child: Text('₹', style: T.number(c.muted, size: size * 0.42, weight: FontWeight.w500)),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                hidden ? '••••' : (v < 0 ? '−' : '') + plainNumber(v.abs()),
                style: T.display(c.ink, size: size),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small circle button (back, calendar, info).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.icon, this.onTap, this.size = 48});
  final IconData icon;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
        child: Icon(icon, size: size * 0.42, color: c.ink),
      ),
    );
  }
}

/// Grey full-width "+ Add an account" style button.
class SoftButton extends StatelessWidget {
  const SoftButton({super.key, required this.label, this.icon = Icons.add_rounded, this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      scale: 0.98,
      onTap: onTap,
      child: Container(
        height: 50,
        decoration: BoxDecoration(color: c.surfaceMuted, borderRadius: BorderRadius.circular(R.pill)),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: c.ink),
            const SizedBox(width: 8),
            Text(label, style: T.body(c.ink, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Big black primary button.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final enabled = onTap != null;
    return Pressable(
      scale: 0.98,
      onTap: onTap,
      child: AnimatedContainer(
        duration: Motion.med,
        curve: Motion.out,
        height: 58,
        decoration: BoxDecoration(
          color: enabled ? c.ink : c.surfaceMuted,
          borderRadius: BorderRadius.circular(R.pill),
        ),
        alignment: Alignment.center,
        child: AnimatedDefaultTextStyle(
          duration: Motion.med,
          style: T.body(enabled ? c.inkInverse : c.faint, size: 17, weight: FontWeight.w600),
          child: Text(label),
        ),
      ),
    );
  }
}

/// Black/white toggle like in the screenshots.
class SmoothSwitch extends StatelessWidget {
  const SmoothSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onChanged(!value);
      },
      child: AnimatedContainer(
        duration: Motion.med,
        curve: Motion.emphasized,
        width: 54,
        height: 32,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: value ? c.ink : c.surfaceMuted,
          borderRadius: BorderRadius.circular(R.pill),
        ),
        child: AnimatedAlign(
          duration: Motion.med,
          curve: Motion.emphasized,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: value ? c.inkInverse : c.surface,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 6, offset: const Offset(0, 2))],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades + lifts its child in once, with an optional stagger delay.
/// Use it on cards so screens "assemble" instead of popping in.
class EnterAnimation extends StatefulWidget {
  const EnterAnimation({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;

  @override
  State<EnterAnimation> createState() => _EnterAnimationState();
}

class _EnterAnimationState extends State<EnterAnimation> with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(vsync: this, duration: Motion.slow);
  late final _anim = CurvedAnimation(parent: _ctrl, curve: Motion.emphasized);

  @override
  void initState() {
    super.initState();
    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _anim,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(_anim),
        child: widget.child,
      ),
    );
  }
}

/// A themed bottom sheet container with a grabber.
Future<S?> showSmoothSheet<S>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<S>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    sheetAnimationStyle: AnimationStyle(
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 260),
    ),
    builder: (ctx) {
      final c = ctx.c;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(color: c.hairline, borderRadius: BorderRadius.circular(R.pill)),
                ),
                Flexible(child: builder(ctx)),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Pick one option from a list in a sheet. Returns the chosen value.
Future<V?> showPickerSheet<V>(
  BuildContext context, {
  required String title,
  required List<V> options,
  required V? selected,
  required String Function(V) label,
  Widget Function(V)? leading,
}) {
  return showSmoothSheet<V>(context, builder: (ctx) {
    final c = ctx.c;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      children: [
        Text(title, style: T.title(c.ink, size: 20)),
        const SizedBox(height: 12),
        for (final o in options)
          Pressable(
            scale: 0.98,
            onTap: () => Navigator.pop(ctx, o),
            child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: o == selected ? c.surfaceMuted : Colors.transparent,
                borderRadius: BorderRadius.circular(R.tile),
              ),
              child: Row(
                children: [
                  if (leading != null) ...[leading(o), const SizedBox(width: 12)],
                  Expanded(child: Text(label(o), style: T.body(c.ink, size: 16))),
                  AnimatedOpacity(
                    duration: Motion.fast,
                    opacity: o == selected ? 1 : 0,
                    child: Icon(Icons.check_rounded, color: c.ink, size: 20),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  });
}
