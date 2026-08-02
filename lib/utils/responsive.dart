import 'package:flutter/widgets.dart';

/// Responsive breakpoints — Material Design 3 standard.
class Bp {
  Bp._();
  static const double compact = 600; // phone
  static const double medium = 840; // small tablet
  static const double expanded = 1200; // large tablet / desktop
}

enum Layout { compact, medium, expanded }

extension LayoutContext on BuildContext {
  Layout get layout {
    final w = MediaQuery.sizeOf(this).width;
    if (w >= Bp.expanded) return Layout.expanded;
    if (w >= Bp.medium) return Layout.medium;
    return Layout.compact;
  }

  bool get isCompact => layout == Layout.compact;
  bool get isTabletOrLarger => layout != Layout.compact;

  /// Horizontal page padding — scales with width.
  double get hPad {
    final w = MediaQuery.sizeOf(this).width;
    if (w >= Bp.expanded) return 40;
    if (w >= Bp.medium) return 32;
    return 20;
  }

  /// Maximum readable content width — content centers within this on tablets+.
  double get maxContent {
    switch (layout) {
      case Layout.compact:
        return double.infinity;
      case Layout.medium:
        return 640;
      case Layout.expanded:
        return 880;
    }
  }
}

/// Centred max-width container — wraps page content on tablets so it doesn't
/// stretch edge-to-edge on a 13" iPad.
class PageContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  const PageContainer({super.key, required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.maxContent),
        child: Padding(
          padding: padding ??
              EdgeInsets.symmetric(horizontal: context.hPad),
          child: child,
        ),
      ),
    );
  }
}
