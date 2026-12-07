import 'dart:async';
import 'package:flutter/material.dart';
import '../config/theme.dart';

/// BDTuition premium UI kit — "The Academy", elevated.
///
/// A small set of reusable building blocks so every screen shares the same
/// rhythm, structural devices and voice. Nothing here changes app logic; these
/// are presentation-only widgets that lean on the tokens in [AppTheme].
///
/// Design notes:
///  • Signature device: a gold dot + uppercase "eyebrow" label above section
///    titles ([Eyebrow] / [SectionHeader]).
///  • Motion is deliberately minimal — a single restrained fade+rise on mount
///    ([FadeIn]), which also respects the OS "reduce motion" setting.
///  • Empty and error states give direction, never just a mood ([EmptyState],
///    [ErrorStateView]).

// ─────────────────────────────────────────────────────────────────────────
// Motion: one restrained reveal, reused everywhere.
// ─────────────────────────────────────────────────────────────────────────

/// Fades a child in with a small upward rise, once, on mount. Optional [delay]
/// lets a few elements enter in sequence without feeling animated. Honours the
/// platform "reduce motion" accessibility setting.
class FadeIn extends StatefulWidget {
  final Widget child;
  final Duration duration;
  final Duration delay;
  final double offsetY;

  const FadeIn({
    super.key,
    required this.child,
    this.duration = AppTheme.motionMed,
    this.delay = Duration.zero,
    this.offsetY = 12,
  });

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _anim;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: widget.duration);
    _anim = CurvedAnimation(parent: _controller, curve: AppTheme.motionCurve);
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Respect the OS "reduce motion" preference — show content immediately.
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) return widget.child;

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) => Opacity(
        opacity: _anim.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - _anim.value) * widget.offsetY),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Structural devices: eyebrow + section header.
// ─────────────────────────────────────────────────────────────────────────

/// The signature motif: a small gold dot followed by an uppercase label.
class Eyebrow extends StatelessWidget {
  final String label;
  final Color? dotColor;

  const Eyebrow(this.label, {super.key, this.dotColor});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(
            color: dotColor ?? AppTheme.gold,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label.toUpperCase(),
            style: AppTheme.eyebrow,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// A section heading: eyebrow + title, with an optional subtitle and a trailing
/// action (e.g. a "See all" text button).
class SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? action;

  const SectionHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(eyebrow),
              const SizedBox(height: AppTheme.gapSm),
              Text(title, style: textTheme.headlineSmall),
              if (subtitle != null) ...[
                const SizedBox(height: AppTheme.gapXs),
                Text(subtitle!, style: textTheme.bodyMedium),
              ],
            ],
          ),
        ),
        if (action != null) ...[
          const SizedBox(width: AppTheme.gapMd),
          action!,
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Surfaces.
// ─────────────────────────────────────────────────────────────────────────

/// A consistent content surface: rounded, hairline-bordered, white by default.
/// Set [elevated] for the soft shadow, or pass a [gradient] for a hero surface
/// (border is dropped automatically when a gradient is used).
class PremiumCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;
  final Gradient? gradient;
  final bool elevated;
  final bool hero;
  final double radius;
  final Border? border;

  const PremiumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTheme.gapLg),
    this.onTap,
    this.onLongPress,
    this.color,
    this.gradient,
    this.elevated = false,
    this.hero = false,
    this.radius = AppTheme.radiusLg,
    this.border,
  });

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    final content = AnimatedContainer(
      duration: AppTheme.motionFast,
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AppTheme.cardColor) : null,
        gradient: gradient,
        borderRadius: borderRadius,
        border: gradient == null
            ? (border ?? Border.all(color: AppTheme.line))
            : null,
        boxShadow: hero
            ? AppTheme.heroShadow
            : (elevated ? AppTheme.softShadow : null),
      ),
      child: child,
    );

    if (onTap == null && onLongPress == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: borderRadius,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: borderRadius,
        splashColor: AppTheme.forest.withOpacity(0.06),
        highlightColor: AppTheme.forest.withOpacity(0.03),
        child: content,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Status pills / badges.
// ─────────────────────────────────────────────────────────────────────────

enum PillTone { sage, gold, neutral, success, warning, danger }

/// A compact status pill. Tone drives the colour; keep gold for genuinely
/// positive/prestige states so it stays meaningful.
class Pill extends StatelessWidget {
  final String label;
  final PillTone tone;
  final IconData? icon;

  const Pill(this.label, {super.key, this.tone = PillTone.sage, this.icon});

  @override
  Widget build(BuildContext context) {
    late Color bg;
    late Color fg;
    switch (tone) {
      case PillTone.sage:
        bg = AppTheme.sageSoft;
        fg = AppTheme.forest;
        break;
      case PillTone.gold:
        bg = AppTheme.goldSoft;
        fg = AppTheme.goldDeep;
        break;
      case PillTone.neutral:
        bg = AppTheme.mist;
        fg = AppTheme.slate;
        break;
      case PillTone.success:
        bg = AppTheme.successColor.withOpacity(0.12);
        fg = AppTheme.successColor;
        break;
      case PillTone.warning:
        bg = AppTheme.warningColor.withOpacity(0.14);
        fg = AppTheme.warningColor;
        break;
      case PillTone.danger:
        bg = AppTheme.errorColor.withOpacity(0.10);
        fg = AppTheme.errorColor;
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Buttons.
// ─────────────────────────────────────────────────────────────────────────

/// A full-width primary button that shows a spinner while [loading] and
/// disables itself so an action can't be double-fired.
class LoadingButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  final IconData? icon;

  const LoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        child: loading
            ? const SizedBox(
                height: 22,
                width: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19),
                    const SizedBox(width: AppTheme.gapSm),
                  ],
                  Text(label),
                ],
              ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Empty & error states — moments for direction, not decoration.
// ─────────────────────────────────────────────────────────────────────────

/// A friendly empty state: a soft circular icon, a title, an optional line of
/// guidance, and an optional call to action.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.padding = const EdgeInsets.all(AppTheme.gapXl),
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: AppTheme.sageSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: AppTheme.forest),
            ),
            const SizedBox(height: AppTheme.gapLg),
            Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            if (message != null) ...[
              const SizedBox(height: AppTheme.gapSm),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppTheme.gapXl),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// An error state that explains what happened and offers a way forward. Pass
/// the already-friendly message from a provider (they run every error through
/// [ApiErrorHandler]) plus an [onRetry] to show a Try again button.
class ErrorStateView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  final IconData icon;
  final String title;

  const ErrorStateView({
    super.key,
    required this.message,
    this.onRetry,
    this.icon = Icons.cloud_off_rounded,
    this.title = 'Something went wrong',
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTheme.gapXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppTheme.errorColor.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 34, color: AppTheme.errorColor),
            ),
            const SizedBox(height: AppTheme.gapLg),
            Text(title, textAlign: TextAlign.center, style: textTheme.titleMedium),
            const SizedBox(height: AppTheme.gapSm),
            Text(message, textAlign: TextAlign.center, style: textTheme.bodyMedium),
            if (onRetry != null) ...[
              const SizedBox(height: AppTheme.gapXl),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Try again'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────
// Small helpers.
// ─────────────────────────────────────────────────────────────────────────

/// A subtle hairline divider matching the theme's [AppTheme.line].
class HairlineDivider extends StatelessWidget {
  final double height;
  const HairlineDivider({super.key, this.height = 1});

  @override
  Widget build(BuildContext context) =>
      Container(height: height, color: AppTheme.line);
}
