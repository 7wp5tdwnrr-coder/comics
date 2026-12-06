import 'package:flutter/widgets.dart';

abstract final class PaneGrid {
  static const columnSpacing = 12.0;

  static double gutter({required double safeWidth}) =>
      safeWidth >= 600 ? 24 : 16;

  static EdgeInsets insets(BuildContext context, {required double width}) {
    final safe = MediaQuery.paddingOf(context);
    final margin = gutter(safeWidth: width - safe.horizontal);
    return EdgeInsets.only(
      left: safe.left + margin,
      right: safe.right + margin,
    );
  }
}

class PanePadding extends StatelessWidget {
  const PanePadding({
    required this.child,
    this.top = 0,
    this.bottom = 0,
    super.key,
  });

  final Widget child;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Padding(
      padding: PaneGrid.insets(
        context,
        width: constraints.maxWidth,
      ).copyWith(top: top, bottom: bottom),
      child: child,
    ),
  );
}

class PaneScrollView extends StatelessWidget {
  const PaneScrollView({
    required this.controller,
    required this.slivers,
    super.key,
  });

  final ScrollController controller;
  final List<Widget> slivers;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      slivers: [
        SliverLayoutBuilder(
          builder: (context, constraints) => SliverPadding(
            padding: PaneGrid.insets(
              context,
              width: constraints.crossAxisExtent,
            ),
            sliver: SliverMainAxisGroup(slivers: slivers),
          ),
        ),
      ],
    );
  }
}
