import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppMotion {
  static const instant = Duration.zero;
  static const press = Duration(milliseconds: 120);
  static const fast = Duration(milliseconds: 180);
  static const normal = Duration(milliseconds: 250);
  static const emphasis = Duration(milliseconds: 350);
  static const progress = Duration(milliseconds: 450);
  static const chart = Duration(milliseconds: 600);
  static const standard = normal;
  static const slow = emphasis;

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);
  static Duration duration(BuildContext context, [Duration value = normal]) =>
      reduced(context) ? instant : value;

  static void feedback(BuildContext context, {bool confirm = false}) {
    if (kIsWeb ||
        reduced(context) ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }
    unawaited(
      confirm ? HapticFeedback.lightImpact() : HapticFeedback.selectionClick(),
    );
  }

  static const enter = Curves.easeOutCubic;
  static const change = Curves.easeInOutCubic;
  static const exit = Curves.easeOut;

  static AnimationStyle overlay(BuildContext context) => reduced(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: standard,
          reverseDuration: fast,
          curve: enter,
          reverseCurve: exit,
        );

  // Seul le contenu bouge. La cible tactile et le focus restent fixes.
  static Widget buttonContent(
    BuildContext context,
    Set<WidgetState> states,
    Widget? child,
  ) {
    final pressed =
        states.contains(WidgetState.pressed) &&
        !states.contains(WidgetState.disabled) &&
        !reduced(context);
    return AnimatedScale(
      scale: pressed ? .96 : 1,
      duration: duration(context, press),
      curve: enter,
      child: child,
    );
  }
}

/// Les deux couleurs d'une paire changent ensemble. Seul le voile de
/// transition varie, pour éviter le gris sur gris à mi-parcours.
class ThemeTransition extends StatelessWidget {
  const ThemeTransition({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final reduced = AppMotion.reduced(context);
    return TweenAnimationBuilder<double>(
      duration: AppMotion.duration(context, AppMotion.fast),
      tween: Tween(end: colors.brightness == Brightness.dark ? 1 : 0),
      curve: AppMotion.change,
      child: child,
      builder: (_, t, content) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          color: colors.surface.withValues(
            alpha: reduced ? 0 : .04 * (1 - (2 * t - 1).abs()),
          ),
        ),
        child: content,
      ),
    );
  }
}

/// Anime uniquement la nouvelle valeur, sans conserver de copie sortante.
class Reveal extends StatelessWidget {
  const Reveal({
    super.key,
    required this.child,
    this.duration = AppMotion.standard,
    this.distance = 6,
    this.enabled = true,
  });
  final Widget child;
  final Duration duration;
  final double distance;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final animate = enabled && !AppMotion.reduced(context);
    return TweenAnimationBuilder<double>(
      duration: animate ? duration : Duration.zero,
      tween: Tween(begin: 0, end: 1),
      curve: AppMotion.enter,
      child: child,
      builder: (_, value, content) {
        final t = animate ? value : 1.0;
        return Opacity(
          opacity: .8 + .2 * t,
          child: Transform.translate(
            offset: Offset(0, distance * (1 - t)),
            child: content,
          ),
        );
      },
    );
  }
}
