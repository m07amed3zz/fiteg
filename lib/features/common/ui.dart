import 'dart:math' as math;

import 'package:flutter_animate/flutter_animate.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/app_localizations.dart';

/// Rounded surface used for every block on a screen.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(Insets.l), this.gradient, this.color, this.onTap, this.glow = false, this.border = true});
  final Widget child;
  final EdgeInsets padding;
  final Gradient? gradient;
  final Color? color;
  final VoidCallback? onTap;
  final bool glow;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(Radii.card);
    return AnimatedContainer(
      duration: Motion.base,
      curve: Motion.curve,
      decoration: BoxDecoration(
        color: gradient == null && color != null ? color : null,
        gradient: gradient ??
            (color != null
                ? null
                : LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: scheme.brightness == Brightness.light
                        // White card on the warm field: the separation is the
                        // point of the light theme, not a tinted sheet.
                        ? const [Color(0xFFFFFFFF), Color(0xFFFFFBF5)]
                        : [
                            Color.alphaBlend(scheme.primary.withValues(alpha: 0.05), scheme.surfaceContainerHigh),
                            scheme.surfaceContainerLow,
                          ],
                  )),
        borderRadius: radius,
        border: border
            ? Border.all(
                color: glow
                    ? scheme.primary.withValues(alpha: 0.28)
                    : (scheme.brightness == Brightness.light ? const Color(0xFFE4D7C6) : scheme.outlineVariant),
              )
            : null,
        boxShadow: glow ? [...Shadows.card(scheme.brightness), ...Shadows.glow(scheme.brightness)] : Shadows.card(scheme.brightness),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Small tracked label used above headings and inside cards.
class MicroLabel extends StatelessWidget {
  const MicroLabel(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
              letterSpacing: 1.6,
            ),
      );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Insets.s, top: Insets.xs),
      child: Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          ?action,
        ],
      ),
    );
  }
}

/// Big number + caption, the reference style for stats.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label, this.unit, this.color, this.alignment = CrossAxisAlignment.start});
  final String value;
  final String label;
  final String? unit;
  final Color? color;
  final CrossAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: alignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: text.displaySmall?.copyWith(color: color ?? scheme.onSurface)),
            if (unit != null) ...[
              const SizedBox(width: 4),
              Text(unit!, style: text.labelSmall),
            ],
          ],
        ),
        const SizedBox(height: 2),
        MicroLabel(label),
      ],
    );
  }
}

/// Circular progress with a warm gradient arc.
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.value, required this.child, this.size = 168, this.stroke = 14, this.colors});
  final double value;
  final Widget child;
  final double size;
  final double stroke;
  final List<Color>? colors;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: Motion.slow,
        curve: Motion.curve,
        builder: (context, v, _) => CustomPaint(
          painter: _RingPainter(
            value: v,
            stroke: stroke,
            track: (colors?.first ?? scheme.primary).withValues(alpha: 0.16),
            colors: colors ?? const [Color(0xFFFFC06A), Color(0xFFF0812E)],
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.stroke, required this.track, required this.colors});
  final double value;
  final double stroke;
  final Color track;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = track,
    );
    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(startAngle: -math.pi / 2, endAngle: 3 * math.pi / 2, colors: colors)
          .createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -math.pi / 2, 2 * math.pi * value, false, progressPaint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.track != track;
}

class MacroBar extends StatelessWidget {
  const MacroBar({super.key, required this.label, required this.value, required this.target, required this.color, required this.unit});
  final String label;
  final double value;
  final double target;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ratio = target <= 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            const Spacer(),
            Text(
              target <= 0 ? '${value.round()} $unit' : '${value.round()} ${L.of(context).ofTarget} ${target.round()} $unit',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.pill),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio),
            duration: Motion.base,
            curve: Motion.curve,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 6,
              backgroundColor: scheme.outlineVariant.withValues(alpha: 0.6),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }
}

class IconBadge extends StatelessWidget {
  const IconBadge({super.key, required this.icon, this.color, this.size = 44});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: c.withValues(alpha: 0.22)),
      ),
      child: Icon(icon, size: size * 0.46, color: c),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body, this.action});
  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Insets.xxl),
        // Scaled down rather than overflowing when it is given a short box:
        // the weekly chart's empty state sits in a fixed 168 px band.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(icon: icon, size: 64),
            const SizedBox(height: Insets.l),
            Text(title, style: Theme.of(context).textTheme.titleMedium, textAlign: TextAlign.center),
            if (body.isNotEmpty) ...[
              const SizedBox(height: Insets.s),
              Text(body, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: Insets.l), action!],
          ],
          ),
        ),
      ),
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});
  @override
  Widget build(BuildContext context) => const Center(
        child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2.4)),
      );
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.title, this.onRetry, this.retryLabel});
  final String title;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.cloud_off_rounded,
        title: title,
        body: '',
        action: onRetry == null ? null : OutlinedButton(onPressed: onRetry, child: Text(retryLabel ?? '')),
      );
}


/// Subtle entrance used on cards so screens feel alive without noise.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.delay = 0, this.animate = true});
  final Widget child;
  final int delay;

  /// Set to false for long lists, where only the first rows should animate.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    // Respect the system "remove animations" setting, and the screenshot
    // freeze switch.
    final reduceMotion = MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (reduceMotion || !animate) return child;
    return child
        .animate()
        .fadeIn(duration: 300.ms, delay: delay.ms, curve: Curves.easeOut)
        .slideY(begin: 0.04, end: 0, duration: 300.ms, delay: delay.ms, curve: Curves.easeOutCubic);
  }
}

/// A button whose label always fits.
///
/// One line, icon and text side by side, scaled down to the width it is given
/// instead of cut with an ellipsis: a shortened "إضافة بالـ..." is a label he
/// cannot read, and a label that wraps onto a second line makes one button
/// taller than the one beside it. Two of them go in a [FitButtonRow], so a pair
/// always comes out the same width and the same height.
class FitButton extends StatelessWidget {
  const FitButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.filled = true,
    this.baseHeight = 46,
    this.iconSize = 18,
    this.textStyle,
    this.height,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;

  /// The height before the phone's text scale is applied to it.
  final double baseHeight;
  final double iconSize;
  final TextStyle? textStyle;

  /// Set by [FitButtonRow], so both buttons take the taller of the two.
  final double? height;

  /// The height this button takes on this screen: its base, grown with the
  /// phone's text scale so larger text is not clipped.
  double heightFor(BuildContext context) {
    final double scaled = MediaQuery.textScalerOf(context).scale(baseHeight);
    return height ?? scaled.clamp(baseHeight, baseHeight * 1.5).toDouble();
  }

  FitButton atHeight(double value) => FitButton(
        label: label,
        onPressed: onPressed,
        icon: icon,
        filled: filled,
        baseHeight: baseHeight,
        iconSize: iconSize,
        textStyle: textStyle,
        height: value,
      );

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final double h = heightFor(context);
    final Color labelColor = filled ? scheme.onPrimary : scheme.primary;
    final Widget content = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: iconSize, color: labelColor),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            style: (textStyle ?? theme.textTheme.labelLarge)?.copyWith(color: labelColor),
          ),
        ],
      ),
    );
    final ButtonStyle style = ButtonStyle(
      padding: const WidgetStatePropertyAll<EdgeInsets>(EdgeInsets.symmetric(horizontal: 10)),
      minimumSize: WidgetStatePropertyAll<Size>(Size(0, h)),
      maximumSize: WidgetStatePropertyAll<Size>(Size(double.infinity, h)),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return SizedBox(
      height: h,
      child: filled
          ? FilledButton(style: style, onPressed: onPressed, child: content)
          : OutlinedButton(style: style, onPressed: onPressed, child: content),
    );
  }
}

/// Two [FitButton]s side by side in equal halves, at one height.
class FitButtonRow extends StatelessWidget {
  const FitButtonRow({super.key, required this.first, required this.second, this.gap = Insets.s});

  final FitButton first;
  final FitButton second;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final double h = math.max(first.heightFor(context), second.heightFor(context));
    return Row(
      children: <Widget>[
        Expanded(child: first.atHeight(h)),
        SizedBox(width: gap),
        Expanded(child: second.atHeight(h)),
      ],
    );
  }
}
