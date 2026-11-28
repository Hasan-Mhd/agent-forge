import 'package:flutter/material.dart';

/// Window-size breakpoints (Material 3 window size classes).
abstract final class Breakpoints {
  /// From here up the shell swaps the bottom bar for a navigation rail.
  static const rail = 840.0;

  /// From here up the rail shows labels and the brand header.
  static const extendedRail = 1200.0;

  /// Maximum width of the tab pages (dashboard, grids).
  static const tabContent = 1240.0;

  /// Comfortable reading width for detail pages (lessons, labs, cases).
  static const reading = 880.0;

  static bool useRail(BuildContext context) => MediaQuery.sizeOf(context).width >= rail;
}

/// Centres [child] in a column of at most [maxWidth] on wide windows, painting
/// the page background around it. On phones it returns [child] untouched.
class ReadableWidth extends StatelessWidget {
  const ReadableWidth({super.key, this.maxWidth = Breakpoints.reading, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth <= maxWidth + 32) return child;
      return ColoredBox(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(width: maxWidth, child: child),
        ),
      );
    });
  }
}

/// Lays [children] out in as many equal columns as fit (each at least
/// [minTileWidth] wide). One column on phones, so mobile layout is unchanged.
/// Tiles in the same row share the row's height.
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({
    super.key,
    required this.children,
    this.minTileWidth = 340,
    this.maxColumns = 3,
    this.spacing = 12,
    this.padding = const EdgeInsets.fromLTRB(20, 0, 20, 0),
  });

  final List<Widget> children;
  final double minTileWidth;
  final int maxColumns;
  final double spacing;
  final EdgeInsets padding;

  static int columnsFor(double width, {double minTileWidth = 340, int maxColumns = 3, double spacing = 12}) =>
      ((width + spacing) / (minTileWidth + spacing)).floor().clamp(1, maxColumns);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: LayoutBuilder(builder: (context, c) {
        final cols = columnsFor(c.maxWidth, minTileWidth: minTileWidth, maxColumns: maxColumns, spacing: spacing);
        if (cols == 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final w in children) Padding(padding: EdgeInsets.only(bottom: spacing), child: w),
            ],
          );
        }
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          final cells = <Widget>[];
          for (var j = 0; j < cols; j++) {
            if (j > 0) cells.add(SizedBox(width: spacing));
            final k = i + j;
            cells.add(Expanded(child: k < children.length ? children[k] : const SizedBox.shrink()));
          }
          rows.add(Padding(
            padding: EdgeInsets.only(bottom: spacing),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells),
            ),
          ));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
      }),
    );
  }
}
