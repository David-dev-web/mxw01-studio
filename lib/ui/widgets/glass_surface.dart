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
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: Container(
          padding: padding,
          decoration: AppTheme.glassCard(context, borderRadius: radius),
          child: child,
        ),
      ),
    );
  }
}
