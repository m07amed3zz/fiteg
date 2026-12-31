import 'package:material_ui/material_ui.dart';

import '../../core/motion_flag.dart';
import '../../core/theme/tokens.dart';

/// Bottom navigation with a pill that glides between the selected item.
///
/// Material's NavigationBar only fades its indicator in place; this one moves,
/// which is what makes a tab tap feel like travel instead of a swap.
class AppNavBar extends StatelessWidget {
  const AppNavBar({super.key, required this.index, required this.onSelect, required this.items});

  final int index;
  final ValueChanged<int> onSelect;
  final List<AppNavItem> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 280);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: 0.96),
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: LayoutBuilder(builder: (context, constraints) {
            final itemWidth = constraints.maxWidth / items.length;
            // The pill is positioned in physical coordinates, so the index has
            // to be mirrored in RTL or it slides to the wrong end of the bar.
            final rtl = Directionality.of(context) == TextDirection.rtl;
            final slot = rtl ? items.length - 1 - index : index;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  left: slot * itemWidth + 6,
                  top: 6,
                  width: itemWidth - 12,
                  height: 52,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Brand.amber.withValues(alpha: 0.20), Brand.amber.withValues(alpha: 0.06)],
                      ),
                      borderRadius: BorderRadius.circular(Radii.pill),
                      border: Border.all(color: Brand.amber.withValues(alpha: 0.35)),
                    ),
                  ),
                ),
                Row(
                  children: [
                    for (var i = 0; i < items.length; i++)
                      SizedBox(
                        width: itemWidth,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelect(i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedScale(
                                scale: i == index ? 1.10 : 1.0,
                                duration: reduce ? Duration.zero : Motion.fast,
                                curve: Motion.curve,
                                child: Icon(
                                  items[i].icon,
                                  size: 22,
                                  color: i == index ? Brand.amber : scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 3),
                              AnimatedDefaultTextStyle(
                                duration: reduce ? Duration.zero : Motion.fast,
                                curve: Motion.curve,
                                style: TextStyle(
                                  fontFamily: 'NotoSansArabic',
                                  fontSize: 11,
                                  height: 1.2,
                                  fontWeight: i == index ? FontWeight.w600 : FontWeight.w400,
                                  color: i == index ? Brand.amber : scheme.onSurfaceVariant,
                                ),
                                child: Text(items[i].label),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class AppNavItem {
  const AppNavItem({required this.icon, required this.label});
  final IconData icon;
  final String label;
}

/// Keeps every tab alive (so scroll positions survive) but only ever paints
/// the selected one: the previous page is hidden the instant you tap, and the
/// new one slides and fades in. A cross-fade of two dense pages reads as
/// doubled text on a phone, which is exactly what it looked like.
class AnimatedTabView extends StatelessWidget {
  const AnimatedTabView({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        for (var i = 0; i < children.length; i++)
          Positioned.fill(
            child: Visibility(
              visible: i == index,
              maintainState: true,
              maintainAnimation: false,
              maintainSize: false,
              maintainSemantics: false,
              maintainInteractivity: false,
              child: TickerMode(
                enabled: i == index,
                child: _EnterPage(active: i == index, child: children[i]),
              ),
            ),
          ),
      ],
    );
  }
}

class _EnterPage extends StatefulWidget {
  const _EnterPage({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<_EnterPage> createState() => _EnterPageState();
}

class _EnterPageState extends State<_EnterPage> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.base, value: 1);

  @override
  void didUpdateWidget(_EnterPage old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MotionFlag.freeze || (MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (reduce) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_c.value);
        return Opacity(
          opacity: 0.35 + 0.65 * t,
          child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
        );
      },
      child: widget.child,
    );
  }
}
