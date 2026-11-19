import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Shared, restrained glass treatment for cards and floating controls.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = 24,
    this.blurSigma = 8,
    this.surfaceOpacity,
    this.showHighlight = false,
    this.enableBlur = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blurSigma;
  final double? surfaceOpacity;
  final bool showHighlight;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    Widget surface = Container(
      padding: padding,
      decoration: AppTheme.glassCard(
        context,
        borderRadius: radius,
        opacity: surfaceOpacity,
        showHighlight: showHighlight,
      ),
      child: child,
    );
    if (enableBlur && blurSigma > 0) {
      surface = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: surface,
      );
    }
    return ClipRRect(borderRadius: radius, child: surface);
  }
}
