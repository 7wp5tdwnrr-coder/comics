import 'package:comics/copy_manga/copy_manga.dart';
import 'package:comics/features/discovery/presentation/home_feed_widgets.dart';
import 'package:comics/features/discovery/presentation/home_page.dart';
import 'package:comics/features/ranking/presentation/comic_ranking_period.dart';
import 'package:duo_kit/testing.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

void main() {
  const book = HomeComicDto(name: '精选作品', cover: 'https://example.invalid/1');
  const hot = HomeUpdateDto(
    comic: HomeComicDto(name: '热门作品', cover: 'https://example.invalid/2'),
  );
  const feed = HomeResultDto(
    recommended: HomeRecommendedSectionDto(
      list: [HomeRecommendedItemDto(comic: book)],
    ),
    hot: [hot, hot, hot],
    latest: [hot],
    rankDay: HomeRankSectionDto(list: [HomeRankItemDto(comic: book, sort: 1)]),
  );

  testWidgets('首页滚动后排行榜入口仍位于折痕与侧栏之间', (tester) async {
    final data = FoldTestPose.duoHalfOpenedLandscape.data;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = data.size;
    addTearDown(tester.view.reset);
    ComicRankingPeriod? selected;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [homeProvider.overrideWith((ref) async => feed)],
        child: CupertinoApp(
          builder: (context, child) => MediaQuery(data: data, child: child!),
          home: HomePage(
            onRankingPeriodSelected: (period) => selected = period,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    final scroll = find.byKey(const PageStorageKey('home-scroll'));
    await tester.drag(scroll, const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 350));
    final month = find.text('月榜');
    final bounds = tester.getRect(month);
    expect(
      bounds.left,
      greaterThanOrEqualTo(data.displayFeatures.last.bounds.right),
    );
    expect(
      bounds.right,
      lessThanOrEqualTo(data.size.width - data.padding.right),
    );
    await tester.tap(month);
    expect(selected, ComicRankingPeriod.month);
    expect(tester.takeException(), isNull);
  });

  for (final pose in [
    FoldTestPose.duoInnerLandscape,
    FoldTestPose.duoInnerPortrait,
    FoldTestPose.duoHalfOpenedLandscape,
    FoldTestPose.duoCover,
    FoldTestPose.duoInnerSplitViewLeft,
  ]) {
    testWidgets('首页推荐布局 ${pose.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = pose.data.size;
      addTearDown(tester.view.reset);
      var openedReleases = 0;
      await tester.pumpWidget(
        CupertinoApp(
          builder: (context, child) =>
              MediaQuery(data: pose.data, child: child!),
          home: CustomScrollView(
            slivers: [
              HomeFeedContent(
                data: feed,
                onFinishedTap: () {},
                onNewReleaseTap: () => openedReleases++,
                onRankingPeriodSelected: (_) {},
              ),
            ],
          ),
        ),
      );

      final featured = tester.getRect(
        find.byKey(const PageStorageKey('home-featured-ads')),
      );
      final heading = tester.getRect(find.text('热门更新'));
      if (pose == FoldTestPose.duoCover ||
          pose == FoldTestPose.duoInnerSplitViewLeft) {
        expect(heading.top, greaterThanOrEqualTo(featured.bottom));
        expect(
          featured.width,
          pose.data.size.width - pose.data.padding.horizontal,
        );
        expect(
          find.byKey(const PageStorageKey('PageView-热门更新')),
          findsOneWidget,
        );
      } else {
        expect(heading.left, greaterThan(featured.right));
        expect(heading.top, lessThan(featured.bottom));
        expect(featured.width / featured.height, closeTo(2 / 3, .001));
        final shelf = find.byKey(const PageStorageKey('home-shelf-热门更新'));
        final cards = find.descendant(
          of: shelf,
          matching: find.byType(ComicCoverCard),
        );
        final first = tester.getRect(cards.first);
        final second = tester.getRect(cards.at(1));
        expect(first.width / first.height, closeTo(2 / 3, .001));
        expect(second.left, greaterThan(first.right));
        expect(second.right, lessThanOrEqualTo(tester.getRect(shelf).right));
        expect(
          tester.getRect(shelf).right,
          lessThanOrEqualTo(pose.data.size.width - pose.data.padding.right),
        );
        if (pose == FoldTestPose.duoHalfOpenedLandscape) {
          final fold = pose.data.displayFeatures.last.bounds;
          expect(featured.right, lessThanOrEqualTo(fold.left));
          expect(
            tester.getRect(find.text('全新上架')).right,
            lessThanOrEqualTo(fold.left),
          );
          expect(
            tester
                .getRect(find.byKey(const PageStorageKey('home-shelf-全新上架')))
                .right,
            lessThanOrEqualTo(fold.left),
          );
          expect(heading.left, greaterThanOrEqualTo(fold.right));
          expect(tester.getRect(shelf).left, greaterThanOrEqualTo(fold.right));
          expect(
            tester.getRect(find.text('日榜')).left,
            greaterThanOrEqualTo(fold.right),
          );
        }
        await tester.tap(find.text('全新上架'));
        expect(openedReleases, 1);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
