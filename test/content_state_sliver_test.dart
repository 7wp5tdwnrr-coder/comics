import 'package:comics/features/discovery/presentation/home_feed_widgets.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'short panes can scroll through loading, empty and retry states',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(951, 169);
      addTearDown(tester.view.reset);
      var retries = 0;
      for (final state in [
        const ContentStateSliver.loading(),
        const ContentStateSliver.empty(
          icon: CupertinoIcons.book,
          title: '书架为空',
          message: '收藏的漫画会显示在这里',
        ),
        ContentStateSliver.error(error: Exception(), onRetry: () => retries++),
      ]) {
        await tester.pumpWidget(
          CupertinoApp(home: CustomScrollView(slivers: [state])),
        );
        expect(tester.takeException(), isNull);
        expect(find.text(state.title), findsOneWidget);
      }
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
      await tester.pumpAndSettle();
      await tester.tap(find.text('重新加载'));
      expect(retries, 1);
    },
  );
}
