import 'package:comics/features/comic/presentation/comic_list_detail_page.dart';
import 'package:duo_kit/testing.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('selection and list position survive Duo posture changes', (
    tester,
  ) async {
    final pose = ValueNotifier(FoldTestPose.duoCover);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = pose.value.data.size;
    addTearDown(tester.view.reset);
    addTearDown(pose.dispose);

    Future<void> changePose(FoldTestPose next) async {
      tester.view.physicalSize = next.data.size;
      pose.value = next;
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(
      CupertinoApp(
        builder: (context, child) => ValueListenableBuilder(
          valueListenable: pose,
          builder: (context, pose, _) =>
              MediaQuery(data: pose.data, child: child!),
        ),
        home: FoldListDetailView<int>(
          listBuilder: (context, select) => ListView.builder(
            itemCount: 100,
            itemExtent: 64,
            itemBuilder: (context, index) => CupertinoButton(
              onPressed: () => select(index),
              child: Text('漫画 $index'),
            ),
          ),
          detailBuilder: (context, index) => CupertinoButton(
            onPressed: () => Navigator.of(context).push<void>(
              CupertinoPageRoute(
                builder: (_) => const CupertinoPageScaffold(
                  child: Center(child: Text('阅读器')),
                ),
              ),
            ),
            child: Text('阅读 $index'),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -640));
    await tester.pumpAndSettle();
    final list = tester.state<ScrollableState>(find.byType(Scrollable));
    final offset = list.position.pixels;
    final index = (offset / 64).ceil() + 1;
    await tester.tap(find.text('漫画 $index'));
    await tester.pumpAndSettle();
    expect(find.text('漫画 $index').hitTestable(), findsNothing);
    expect(find.text('阅读 $index').hitTestable(), findsOneWidget);

    for (final next in [
      FoldTestPose.duoInnerLandscape,
      FoldTestPose.duoHalfOpenedLandscape,
      FoldTestPose.duoHalfOpenedPortrait,
    ]) {
      await changePose(next);
      final first = tester.getRect(find.byType(ListView));
      final second = tester.getRect(find.text('阅读 $index'));
      if (next == FoldTestPose.duoHalfOpenedPortrait) {
        expect(first.bottom, lessThan(second.top));
      } else {
        expect(first.right, lessThan(second.left));
      }
      expect(list.position.pixels, offset);
    }

    await tester.tap(find.text('漫画 ${index + 1}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('阅读 ${index + 1}'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(CupertinoPageScaffold)),
      pose.value.data.size,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('阅读 ${index + 1}').hitTestable(), findsOneWidget);

    await changePose(FoldTestPose.duoCover);
    expect(find.text('阅读 ${index + 1}').hitTestable(), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('漫画 $index').hitTestable(), findsOneWidget);
    expect(list.position.pixels, offset);
    expect(find.text('阅读 ${index + 1}'), findsNothing);
  });
}
