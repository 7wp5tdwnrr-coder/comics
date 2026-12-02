import 'package:comics/features/search/presentation/search_category_page.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

void main() {
  for (final width in [390.0, 615.0, 640.0]) {
    for (final brightness in Brightness.values) {
      testWidgets('search category edges at $width with $brightness', (
        tester,
      ) async {
        final controller = GlassLargeTitleController();
        addTearDown(controller.dispose);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 850);
        addTearDown(tester.view.reset);
        const safe = EdgeInsets.only(left: 16, right: 8);
        final data = MediaQueryData(
          size: tester.view.physicalSize,
          padding: safe,
          viewPadding: safe,
          textScaler: const TextScaler.linear(1.6),
          platformBrightness: brightness,
        );
        await tester.pumpWidget(
          CupertinoApp(
            theme: CupertinoThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(data: data, child: child!),
            home: SearchCategoryPage(
              titleController: controller,
              onDismiss: () {},
            ),
          ),
        );
        await tester.pump();
        final cards = find.byType(ComicCategoryCard);
        final first = tester.getRect(cards.first);
        final row = cards
            .evaluate()
            .map((element) => tester.getRect(find.byWidget(element.widget)))
            .takeWhile((rect) => rect.top == first.top)
            .toList();
        final gutter = width == 640 ? 24.0 : 16.0;
        expect(tester.getTopLeft(find.text('搜索')).dx, safe.left + gutter);
        expect(first.left, safe.left + gutter);
        expect(row[1].left - first.right, closeTo(12, .001));
        expect(row.last.right, closeTo(width - safe.right - gutter, .001));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
