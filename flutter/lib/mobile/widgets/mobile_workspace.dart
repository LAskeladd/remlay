import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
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
  bool _dragging = false;
  int _dragHoverIndex = -1;
  double _dragDelta = 0.0;

  void _animateTo(int targetIndex, {double velocity = 0.0}) {
    final target = targetIndex.toDouble();
    if (targetIndex < 0 || MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target;
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        _spring,
        _controller.value,
        target,
        velocity,
        tolerance: _tolerance,
      ),
    );
  }

  double _dxToPosition(double dx, double slotW, int count) {
    final maxPos = (count - 1).toDouble();
    final raw = (dx / slotW) - 0.5;
    if (raw < 0.0) return (raw * 0.25).clamp(-0.12, 0.0);
    if (raw > maxPos) return maxPos + ((raw - maxPos) * 0.25).clamp(0.0, 0.12);
    return raw;
  }

  @override
  void didUpdateWidget(MobileNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_dragging && widget.currentIndex != oldWidget.currentIndex) {
      if (widget.currentIndex < 0 || oldWidget.currentIndex < 0) {
        _controller.value = widget.currentIndex.toDouble();
      } else {
        _animateTo(widget.currentIndex, velocity: _controller.velocity);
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
              return GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (details) {
                  if (slotW <= 0) return;
                  _controller.stop();
                  final pos = _dxToPosition(details.localPosition.dx, slotW, count);
                  final idx = pos.round().clamp(0, count - 1);
                  setState(() {
                    _dragging = true;
                    _dragHoverIndex = idx;
                    _dragDelta = 0.0;
                  });
                  _controller.value = pos;
                },
                onHorizontalDragUpdate: (details) {
                  if (!_dragging || slotW <= 0) return;
                  final pos = _dxToPosition(details.localPosition.dx, slotW, count);
                  final idx = pos.round().clamp(0, count - 1);
                  _dragDelta = details.primaryDelta ?? 0.0;
                  _controller.value = pos;
                  if (idx != _dragHoverIndex) {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _dragHoverIndex = idx;
                    });
                  }
                },
                onHorizontalDragEnd: (details) {
                  if (!_dragging) return;
                  final targetIndex =
                      _controller.value.round().clamp(0, count - 1);
                  final velocity = slotW > 0
                      ? ((details.primaryVelocity ?? 0.0) / slotW)
                          .clamp(-12.0, 12.0)
                      : 0.0;
                  setState(() {
                    _dragging = false;
                    _dragHoverIndex = -1;
                    _dragDelta = 0.0;
                  });
                  _animateTo(targetIndex, velocity: velocity);
                  if (targetIndex != widget.currentIndex) {
                    widget.onTap(targetIndex);
                  }
                },
                onHorizontalDragCancel: () {
                  if (!_dragging) return;
                  setState(() {
                    _dragging = false;
                    _dragHoverIndex = -1;
                    _dragDelta = 0.0;
                  });
                  _animateTo(widget.currentIndex);
                },
                child: Stack(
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
                              final speed = _dragging
                                  ? (_dragDelta.abs() * 0.45)
                                  : _controller.velocity.abs();
                              final stretch =
                                  1.0 + (speed * 0.008).clamp(0.0, 0.06);
                              final sy = _dragging
                                  ? 0.94
                                  : (1.0 / (1.0 + (stretch - 1.0) * 0.45));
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
                        final activeIndex =
                            _dragging && _dragHoverIndex >= 0
                                ? _dragHoverIndex
                                : widget.currentIndex;
                        final selected = i == activeIndex;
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
                ),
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
