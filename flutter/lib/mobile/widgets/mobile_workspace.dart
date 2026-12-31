import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_hbb/desktop/widgets/home_colors.dart';
import 'package:flutter_hbb/desktop/widgets/workspace.dart';

class MobileNavBarItem {
  final String label;
  final Widget icon;

  const MobileNavBarItem({
    required this.label,
    required this.icon,
  });
}

/// Spring-driven bottom navigation bar matching the desktop WorkspaceSlidingPill
/// language: monochrome surface, sliding selection pill with velocity stretch,
/// and tactile press squash feedback.
class MobileNavBar extends StatefulWidget {
  final List<MobileNavBarItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  const MobileNavBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  State<MobileNavBar> createState() => _MobileNavBarState();
}

class _MobileNavBarState extends State<MobileNavBar>
    with SingleTickerProviderStateMixin {
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 420.0,
    ratio: 0.82,
  );
  static const _tolerance = Tolerance(distance: 0.004, velocity: 0.02);

  late final _controller = AnimationController.unbounded(
    vsync: this,
    value: widget.currentIndex.toDouble(),
  );

  @override
  void didUpdateWidget(MobileNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      final target = widget.currentIndex.toDouble();
      if (widget.currentIndex < 0 ||
          oldWidget.currentIndex < 0 ||
          MediaQuery.disableAnimationsOf(context)) {
        _controller.value = target;
      } else {
        _controller.animateWith(
          SpringSimulation(
            _spring,
            _controller.value,
            target,
            _controller.velocity,
            tolerance: _tolerance,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = HomeColors.of(context);
    final count = widget.items.length;
    if (count == 0) return const SizedBox.shrink();
    final valid = widget.currentIndex >= 0 && widget.currentIndex < count;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 160);

    return Material(
      color: colors.canvas,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Container(
            height: 60,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: colors.line, width: 0.8),
            ),
            child: LayoutBuilder(builder: (context, box) {
              final slotW = box.maxWidth / count;
              final pill = RepaintBoundary(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: colors.selection,
                  ),
                ),
              );
              return Stack(
                children: [
                  if (valid)
                    Positioned(
                      top: 0,
                      bottom: 0,
                      left: 0,
                      width: slotW,
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, child) {
                            final dx = _controller.value * slotW;
                            final stretch = 1.0 +
                                (_controller.velocity.abs() * 0.008)
                                    .clamp(0.0, 0.06);
                            final sy = 1.0 / (1.0 + (stretch - 1.0) * 0.45);
                            final matrix = Matrix4.identity()
                              ..translate(dx, 0.0)
                              ..scale(stretch, sy, 1.0);
                            return Transform(
                              alignment: Alignment.center,
                              transform: matrix,
                              child: child,
                            );
                          },
                          child: pill,
                        ),
                      ),
                    ),
                  Row(
                    children: List.generate(count, (i) {
                      final item = widget.items[i];
                      final selected = i == widget.currentIndex;
                      final fg = selected ? colors.text : colors.muted;
                      return Expanded(
                        child: Semantics(
                          selected: selected,
                          button: true,
                          label: item.label,
                          child: PressScale(
                            pressedScaleX: 1.03,
                            pressedScaleY: 0.92,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(24),
                              splashColor: Colors.transparent,
                              highlightColor: colors.pill,
                              onTap: () => widget.onTap(i),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AnimatedScale(
                                      scale: selected ? 1.08 : 1.0,
                                      duration: duration,
                                      curve: Curves.easeOutCubic,
                                      child: IconTheme(
                                        data: IconThemeData(
                                          color: fg,
                                          size: 20,
                                        ),
                                        child: item.icon,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        height: 1.15,
                                        fontWeight: selected
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: fg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Shared rounded monochrome surface card for mobile pages, aligned with
/// desktop's 20px card geometry.
class MobileSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;

  const MobileSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
    this.margin = const EdgeInsets.fromLTRB(12, 10, 12, 0),
    this.borderRadius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final colors = HomeColors.of(context);
    return Container(
      width: double.infinity,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: colors.line, width: 0.6),
      ),
      child: child,
    );
  }
}

/// Floating dark capsule toolbar for mobile remote sessions, mirroring the
/// desktop RemoteToolbarStrip surface (#262629, StadiumBorder, white12 edge).
class MobileRemoteToolbarStrip extends StatelessWidget {
  final Widget close;
  final List<Widget> actions;
  final Widget collapse;

  const MobileRemoteToolbarStrip({
    super.key,
    required this.close,
    required this.actions,
    required this.collapse,
  });

  @override
  Widget build(BuildContext context) {
    final divider = SizedBox(
      width: 10,
      height: 20,
      child: Center(
        child: Container(
          width: 1,
          height: 20,
          color: Colors.white24,
        ),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: ScalePopIn(
          alignment: Alignment.bottomCenter,
          beginScaleX: 0.94,
          beginScaleY: 0.86,
          child: Material(
            color: const Color(0xFF262629),
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.black54,
            elevation: 6,
            shape: const StadiumBorder(side: BorderSide(color: Colors.white12)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  close,
                  divider,
                  Flexible(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: actions,
                      ),
                    ),
                  ),
                  divider,
                  collapse,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
