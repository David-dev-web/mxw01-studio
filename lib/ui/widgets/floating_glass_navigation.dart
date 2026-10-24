import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../providers/app_navigation_provider.dart';

class FloatingGlassNavigation extends StatefulWidget {
  const FloatingGlassNavigation({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final AppTab selected;
  final ValueChanged<AppTab> onSelected;

  @override
  State<FloatingGlassNavigation> createState() =>
      _FloatingGlassNavigationState();
}

class _FloatingGlassNavigationState extends State<FloatingGlassNavigation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isDraggingPill = false;
  double? _dragItemWidth;
  AppTab? _pendingDragSelection;

  static const _items = [
    (AppTab.overview, Icons.space_dashboard_outlined, 'Übersicht'),
    (AppTab.studio, Icons.image_outlined, 'Studio'),
    (AppTab.devices, Icons.bluetooth, 'Geräte'),
    (AppTab.settings, Icons.tune, 'Einstellungen'),
  ];

  int get _index => widget.selected.index;

  void _preparePillDrag(double itemWidth) {
    _dragItemWidth = itemWidth;
  }

  void _startPillDrag(DragStartDetails _) {
    _controller.stop();
    _isDraggingPill = true;
  }

  void _updatePillDrag(double deltaX) {
    final itemWidth = _dragItemWidth;
    if (!_isDraggingPill || itemWidth == null || itemWidth <= 0) return;

    _setPillPosition(_controller.value + deltaX / itemWidth);
  }

  void _setPillPosition(double value) {
    _controller.value = value
        .clamp(0, (_items.length - 1).toDouble())
        .toDouble();
  }

  void _finishPillDrag(double velocityX) {
    final itemWidth = _dragItemWidth;
    if (!_isDraggingPill || itemWidth == null || itemWidth <= 0) return;

    _isDraggingPill = false;
    _dragItemWidth = null;
    final targetIndex = _controller.value
        .round()
        .clamp(0, _items.length - 1)
        .toInt();
    final velocity = (velocityX / itemWidth).clamp(-8.0, 8.0).toDouble();
    _snapToIndex(targetIndex, velocity);

    if (targetIndex != _index) {
      final targetTab = _items[targetIndex].$1;
      _pendingDragSelection = targetTab;
      widget.onSelected(targetTab);
    }
  }

  void _cancelPillDrag() {
    final wasDragging = _isDraggingPill;
    _isDraggingPill = false;
    _dragItemWidth = null;
    if (wasDragging) _snapToIndex(_index, 0);
  }

  void _snapToIndex(int index, double velocity) {
    final target = index.toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target;
      return;
    }

    _controller.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 320, damping: 28),
        _controller.value,
        target,
        velocity,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      value: _index.toDouble(),
      lowerBound: 0,
      upperBound: (_items.length - 1).toDouble(),
    );
  }

  @override
  void didUpdateWidget(covariant FloatingGlassNavigation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      if (_pendingDragSelection == widget.selected) {
        _pendingDragSelection = null;
        return;
      }
      _pendingDragSelection = null;
      _isDraggingPill = false;
      _dragItemWidth = null;
      _snapToIndex(_index, _controller.velocity);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final compact = MediaQuery.sizeOf(context).width < 400;
    final barHeight = compact ? 68.0 : 72.0;
    return SizedBox(
      height: barHeight + 12,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 8 : 16,
              0,
              compact ? 8 : 16,
              12,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  height: barHeight,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: isDark ? 0.04 : 0.14),
                        scheme.surface.withValues(alpha: isDark ? 0.16 : 0.28),
                        scheme.surfaceContainerHigh.withValues(
                          alpha: isDark ? 0.21 : 0.34,
                        ),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: scheme.onSurface.withValues(
                        alpha: isDark ? 0.16 : 0.12,
                      ),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.shadow.withValues(alpha: 0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final itemWidth = constraints.maxWidth / _items.length;
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          AnimatedBuilder(
                            animation: _controller,
                            builder: (context, child) => Positioned(
                              left: _controller.value * itemWidth,
                              top: 0,
                              bottom: 0,
                              width: itemWidth,
                              child: child!,
                            ),
                            child: Container(
                              key: const ValueKey('navigation-indicator'),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Colors.white.withValues(
                                      alpha: isDark ? 0.05 : 0.14,
                                    ),
                                    scheme.primaryContainer.withValues(
                                      alpha: isDark ? 0.38 : 0.52,
                                    ),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(26),
                                border: Border.all(
                                  color: scheme.onPrimaryContainer.withValues(
                                    alpha: 0.07,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned.fill(
                            child: Row(
                              children: [
                                for (final item in _items)
                                  Expanded(
                                    child: Semantics(
                                      button: true,
                                      selected: widget.selected == item.$1,
                                      label: item.$3,
                                      child: Tooltip(
                                        message: item.$3,
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              26,
                                            ),
                                            onTap: () =>
                                                widget.onSelected(item.$1),
                                            child: AnimatedBuilder(
                                              animation: _controller,
                                              builder: (context, _) {
                                                final active =
                                                    widget.selected == item.$1;
                                                return SizedBox.expand(
                                                  child: GestureDetector(
                                                    behavior: HitTestBehavior
                                                        .translucent,
                                                    dragStartBehavior:
                                                        DragStartBehavior.down,
                                                    onHorizontalDragDown: active
                                                        ? (details) =>
                                                              _preparePillDrag(
                                                                itemWidth,
                                                              )
                                                        : null,
                                                    onHorizontalDragStart:
                                                        active
                                                        ? _startPillDrag
                                                        : null,
                                                    onHorizontalDragUpdate:
                                                        active
                                                        ? (
                                                            details,
                                                          ) => _updatePillDrag(
                                                            details.delta.dx,
                                                          )
                                                        : null,
                                                    onHorizontalDragEnd: active
                                                        ? (
                                                            details,
                                                          ) => _finishPillDrag(
                                                            details
                                                                .velocity
                                                                .pixelsPerSecond
                                                                .dx,
                                                          )
                                                        : null,
                                                    onHorizontalDragCancel:
                                                        active
                                                        ? _cancelPillDrag
                                                        : null,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 6,
                                                          ),
                                                      child: Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          Icon(
                                                            item.$2,
                                                            size: compact
                                                                ? 19
                                                                : 21,
                                                            color: active
                                                                ? scheme
                                                                      .onPrimaryContainer
                                                                : scheme
                                                                      .onSurfaceVariant,
                                                          ),
                                                          const SizedBox(
                                                            height: 2,
                                                          ),
                                                          Text(
                                                            item.$3,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: Theme.of(context)
                                                                .textTheme
                                                                .labelSmall
                                                                ?.copyWith(
                                                                  fontSize:
                                                                      compact
                                                                      ? 9.5
                                                                      : null,
                                                                  color: active
                                                                      ? scheme
                                                                            .onPrimaryContainer
                                                                      : scheme
                                                                            .onSurfaceVariant,
                                                                  fontWeight:
                                                                      active
                                                                      ? FontWeight
                                                                            .w700
                                                                      : FontWeight
                                                                            .w500,
                                                                ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
