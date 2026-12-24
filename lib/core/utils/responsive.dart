import 'package:flutter/material.dart';

/// Shared breakpoints and layout helpers for making the app adapt cleanly
/// across small phones, regular phones, foldables/tablets, and desktop screens.
class Responsive {
  Responsive._();

  static const double smallPhone = 360;
  static const double compact = 600;
  static const double medium = 900;
  static const double expanded = 1200;

  static double widthOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  static bool isSmallPhone(BuildContext context) =>
      widthOf(context) < smallPhone;

  static bool isCompact(BuildContext context) => widthOf(context) < compact;

  static bool isMedium(BuildContext context) {
    final w = widthOf(context);
    return w >= compact && w < medium;
  }

  static bool isExpanded(BuildContext context) => widthOf(context) >= medium;

  static double pagePadding(BuildContext context) {
    final w = widthOf(context);
    if (w < smallPhone) return 10;
    if (w < compact) return 14;
    if (w < medium) return 18;
    return 24;
  }

  static double gap(BuildContext context) =>
      isSmallPhone(context) ? 8 : (isCompact(context) ? 10 : 14);

  static int gridColumns(
    BuildContext context, {
    int compactCols = 1,
    int mediumCols = 2,
    int expandedCols = 3,
  }) {
    final w = widthOf(context);
    if (w >= medium) return expandedCols;
    if (w >= compact) return mediumCols;
    return compactCols;
  }

  static int kpiColumns(BuildContext context) {
    final w = widthOf(context);
    if (w >= 980) return 4;
    if (w >= 620) return 3;
    return 2;
  }

  static double kpiTileHeight(BuildContext context) =>
      isSmallPhone(context) ? 62 : 66;

  static double kpiAspectRatio(BuildContext context) {
    final w = widthOf(context);
    if (w < smallPhone) return 2.2;
    if (w < compact) return 2.55;
    if (w < 980) return 2.55;
    return 2.5;
  }
}

/// Centers content on larger screens while letting it stay full-width on phones.
class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry alignment;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = Responsive.expanded,
    this.padding,
    this.alignment = Alignment.topCenter,
  });

  @override
  Widget build(BuildContext context) {
    final content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: content,
      ),
    );
  }
}

/// Constrains dialogs nicely on tablets/desktop while staying wide on phones.
double responsiveDialogMaxWidth(BuildContext context, {double max = 640}) {
  final w = MediaQuery.sizeOf(context).width;
  final available = w - 28;
  if (available < max) return available;
  return max;
}
