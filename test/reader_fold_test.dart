import 'package:comics/copy_manga/copy_manga.dart';
import 'package:comics/features/library/data/library_database.dart';
import 'package:comics/features/reader/application/reader_settings_provider.dart';
import 'package:comics/features/reader/presentation/chapter_reader_page.dart';
import 'package:comics/features/reader/presentation/reader_settings_page.dart';
import 'package:comics/shared/application/shared_preferences_provider.dart';
import 'package:duo_kit/testing.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProgressStore extends Fake implements LibraryDatabase {
  final pageIndices = <int>[];

  @override
  Future<void> recordReading({
    required ComicMetadata comic,
    required String chapterId,
    required String chapterName,
    required String groupName,
    required String groupPathWord,
    required int pageIndex,
  }) async {
    pageIndices.add(pageIndex);
  }
}

String imageUrl({required int page}) => 'https://example.invalid/$page';

Finder readerImage({required int page}) => find.byWidgetPredicate(
  (widget) =>
      widget is ZoomableChapterImage && widget.imageUrl == imageUrl(page: page),
);

Future<void> changePose({
  required WidgetTester tester,
  required ValueNotifier<FoldTestPose> pose,
  required FoldTestPose next,
}) async {
  tester.view.physicalSize = next.data.size;
  pose.value = next;
  await tester.pump();
  await tester.pump();
}

Future<ProgressStore> openReader({
  required WidgetTester tester,
  required ValueNotifier<FoldTestPose> pose,
  required ReaderMode mode,
  bool isLong = false,
  int initialPageIndex = 0,
}) async {
  SharedPreferences.setMockInitialValues({
    ReaderSettingsNotifier.modeKey: mode.name,
  });
  final preferences = await SharedPreferences.getInstance();
  final store = ProgressStore();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = pose.value.data.size;
  addTearDown(tester.view.reset);
  addTearDown(pose.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        libraryDatabaseProvider.overrideWithValue(store),
        chapterReaderProvider((comicId: 'book', chapterId: 'one')).overrideWith(
          (ref) async => ChapterContentResultDto(
            chapter: ChapterContentDto(
              isLong: isLong,
              contents: [
                for (var page = 1; page <= 5; page++)
                  ChapterImageDto(url: imageUrl(page: page)),
              ],
            ),
          ),
        ),
      ],
      child: CupertinoApp(
        builder: (context, child) => ValueListenableBuilder(
          valueListenable: pose,
          builder: (context, pose, _) =>
              MediaQuery(data: pose.data, child: child!),
        ),
        home: ChapterReaderPage(
          comicId: 'book',
          comicName: 'Book',
          comicCover: '',
          comicAuthor: '',
          groupName: 'Group',
          groupPathWord: 'group',
          chapterId: 'one',
          chapterName: 'One',
          initialPageIndex: initialPageIndex,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  final menu = find.byIcon(CupertinoIcons.slider_horizontal_3);
  final content = find.byType(ContinuousReader).evaluate().isEmpty
      ? find.byType(PagedReader)
      : find.byType(ContinuousReader);
  final rect = tester.getRect(content);
  expect(menu, findsNothing);
  await tester.tapAt(Offset(rect.center.dx, rect.top + 10));
  await tester.pump();
  expect(menu, findsNothing);
  await tester.tapAt(rect.center.translate(-rect.width / 12, 0));
  await tester.pump();
  expect(menu, findsOneWidget);
  expect(tester.getRect(content), rect);
  return store;
}

void main() {
  testWidgets('continuous reader restores the position within an image', (
    tester,
  ) async {
    final pose = ValueNotifier(FoldTestPose.duoHalfOpenedPortrait);
    final store = await openReader(
      tester: tester,
      pose: pose,
      mode: ReaderMode.continuous,
      initialPageIndex: 1,
    );
    final list = find.byType(ScrollablePositionedList);
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    tester.state<ScrollableState>(scrollable).position.jumpTo(120);
    await tester.pump();

    double imageFraction() {
      final page = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is ChapterImage && widget.imageUrl == imageUrl(page: 2),
        ),
      );
      return (tester.getTopLeft(list).dy - page.top) / page.height;
    }

    final before = imageFraction();
    expect(before, greaterThan(0.2));
    for (final next in [
      FoldTestPose.duoInnerPortrait,
      FoldTestPose.duoHalfOpenedLandscape,
      FoldTestPose.duoHalfOpenedPortrait,
    ]) {
      await changePose(tester: tester, pose: pose, next: next);
      expect(imageFraction(), closeTo(before, 0.01));
      expect(find.text('2 / 5'), findsOneWidget);
    }
    await tester.pump(const Duration(milliseconds: 650));
    expect(store.pageIndices, [1]);
  });

  testWidgets('open reader settings follow the active pane', (tester) async {
    final pose = ValueNotifier(FoldTestPose.duoHalfOpenedLandscape);
    await openReader(tester: tester, pose: pose, mode: ReaderMode.paged);
    await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final settings = find.byType(ReaderSettingsPage);
    expect(tester.getRect(settings).right, 455.5);

    await changePose(
      tester: tester,
      pose: pose,
      next: FoldTestPose.duoHalfOpenedPortrait,
    );
    expect(tester.getRect(settings).top, 495.5);
    await changePose(
      tester: tester,
      pose: pose,
      next: FoldTestPose.duoInnerPortrait,
    );
    expect(tester.getRect(settings).height, pose.value.data.size.height);
    await changePose(
      tester: tester,
      pose: pose,
      next: FoldTestPose.duoHalfOpenedLandscape,
    );
    expect(tester.getRect(settings).right, 455.5);
  });

  testWidgets('paging stays locked until both spread images are unzoomed', (
    tester,
  ) async {
    final pose = ValueNotifier(FoldTestPose.duoHalfOpenedLandscape);
    await openReader(tester: tester, pose: pose, mode: ReaderMode.paged);

    InteractiveViewer viewer({required int page}) =>
        tester.widget<InteractiveViewer>(
          find.descendant(
            of: readerImage(page: page),
            matching: find.byType(InteractiveViewer),
          ),
        );
    Future<void> setZoom({required int page, required double scale}) async {
      final image = viewer(page: page);
      final transform = Matrix4.identity()..scaleByDouble(scale, scale, 1, 1);
      image.transformationController!.value = transform;
      image.onInteractionEnd!(ScaleEndDetails());
      await tester.pump();
    }

    final pageView = find.byType(PageView);
    await setZoom(page: 1, scale: 2);
    await setZoom(page: 2, scale: 2);
    await setZoom(page: 1, scale: 1);
    expect(
      tester.widget<PageView>(pageView).physics,
      isA<NeverScrollableScrollPhysics>(),
    );
    await tester.tapAt(const Offset(810, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('1 / 5'), findsOneWidget);

    await setZoom(page: 2, scale: 1);
    expect(tester.widget<PageView>(pageView).physics, isNull);
    await tester.tapAt(const Offset(810, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('3 / 5'), findsOneWidget);
  });

  testWidgets('continuous reader stays in one pane across folds', (
    tester,
  ) async {
    final pose = ValueNotifier(FoldTestPose.duoInnerLandscape);
    final store = await openReader(
      tester: tester,
      pose: pose,
      mode: ReaderMode.continuous,
      initialPageIndex: 2,
    );
    for (final next in [
      FoldTestPose.duoHalfOpenedLandscape,
      FoldTestPose.duoHalfOpenedPortrait,
      FoldTestPose.duoInnerPortrait,
    ]) {
      await changePose(tester: tester, pose: pose, next: next);
      final rect = tester.getRect(find.byType(ContinuousReader));
      switch (next) {
        case FoldTestPose.duoHalfOpenedLandscape:
          expect(rect.left, greaterThanOrEqualTo(495.5));
        case FoldTestPose.duoHalfOpenedPortrait:
          expect(rect.bottom, lessThanOrEqualTo(455.5));
        default:
          expect(rect.height, next.data.size.height);
      }
      expect(rect.shortestSide, greaterThan(250));
      expect(find.text('3 / 5'), findsOneWidget);
    }
    expect(store.pageIndices, [2]);
  });

  for (final mode in [ReaderMode.paged, ReaderMode.manga]) {
    final reverse = mode == ReaderMode.manga;
    testWidgets('long chapter uses one continuous pane in ${mode.name}', (
      tester,
    ) async {
      final pose = ValueNotifier(FoldTestPose.duoHalfOpenedLandscape);
      await openReader(tester: tester, pose: pose, mode: mode, isLong: true);
      final pane = tester.getRect(find.byType(ContinuousReader));
      expect(pane.left, 495.5);
      expect(find.byType(PagedReader), findsNothing);
      await tester.tap(find.byIcon(CupertinoIcons.slider_horizontal_3));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getRect(find.byType(ReaderSettingsPage)).left, pane.left);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(ReaderSettingsNotifier.modeKey), mode.name);
    });

    testWidgets('${mode.name} places and turns spreads in reading order', (
      tester,
    ) async {
      final pose = ValueNotifier(FoldTestPose.duoHalfOpenedLandscape);
      final store = await openReader(tester: tester, pose: pose, mode: mode);

      final leftPage = reverse ? 2 : 1;
      final rightPage = reverse ? 1 : 2;
      expect(tester.getRect(readerImage(page: leftPage)).right, 455.5);
      final rightRect = tester.getRect(readerImage(page: rightPage));
      expect(rightRect.left, 495.5);
      expect(rightRect.right, pose.value.data.size.width);
      expect(find.text('1 / 5'), findsOneWidget);
      Rect buttonBounds(IconData icon) => tester.getRect(
        find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(GlassIconButton),
        ),
      );
      final back = buttonBounds(CupertinoIcons.chevron_back);
      final settings = buttonBounds(CupertinoIcons.slider_horizontal_3);
      expect(back.left, greaterThanOrEqualTo((reverse ? 495.5 : 0) + 16));
      expect(settings.right, lessThanOrEqualTo((reverse ? 867 : 455.5) - 16));
      expect(back.top, greaterThanOrEqualTo(36));
      expect(settings.top, greaterThanOrEqualTo(36));
      expect(find.byType(ReaderMenuLabel), findsNWidgets(2));
      final settingsRect = tester.getRect(
        find.byIcon(CupertinoIcons.slider_horizontal_3),
      );
      if (reverse) {
        expect(settingsRect.left, greaterThan(495.5));
        expect(settingsRect.right, lessThan(867));
      } else {
        expect(settingsRect.right, lessThan(455.5));
      }

      await tester.tapAt(Offset(reverse ? 100 : 810, 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.text('3 / 5'), findsOneWidget);
      expect(store.pageIndices.last, 2);

      await tester.timedDrag(
        find.byType(PageView),
        Offset(reverse ? 650 : -650, 0),
        const Duration(milliseconds: 160),
      );
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      expect(find.text('5 / 5'), findsOneWidget);
      expect(store.pageIndices.last, 4);
      expect(find.byType(ZoomableChapterImage), findsOneWidget);
      final last = tester.getRect(readerImage(page: 5));
      expect(reverse ? last.left : last.right, reverse ? 495.5 : 455.5);
    });
  }

  testWidgets('resuming the second image preserves its physical page', (
    tester,
  ) async {
    final pose = ValueNotifier(FoldTestPose.duoCover);
    final store = await openReader(
      tester: tester,
      pose: pose,
      mode: ReaderMode.paged,
      initialPageIndex: 3,
    );
    expect(readerImage(page: 4), findsOneWidget);

    await changePose(
      tester: tester,
      pose: pose,
      next: FoldTestPose.duoInnerLandscape,
    );
    expect(readerImage(page: 3), findsOneWidget);
    expect(readerImage(page: 4), findsOneWidget);
    expect(
      tester.getRect(readerImage(page: 3)).right,
      tester.getRect(readerImage(page: 4)).left,
    );

    await changePose(
      tester: tester,
      pose: pose,
      next: FoldTestPose.duoHalfOpenedLandscape,
    );
    expect(tester.getRect(readerImage(page: 3)).right, 455.5);
    expect(tester.getRect(readerImage(page: 4)).left, 495.5);
    expect(find.text('4 / 5'), findsOneWidget);

    await changePose(
      tester: tester,
      pose: pose,
      next: FoldTestPose.duoHalfOpenedPortrait,
    );
    expect(readerImage(page: 3), findsNothing);
    expect(tester.getRect(readerImage(page: 4)).bottom, 455.5);
    expect(tester.getRect(find.text('4 / 5')).top, greaterThan(495.5));
    final settings = find.byIcon(CupertinoIcons.slider_horizontal_3);
    final readerCenter = tester.getCenter(readerImage(page: 4));
    await tester.tapAt(readerCenter);
    await tester.pump();
    expect(settings, findsNothing);
    await tester.tapAt(readerCenter);
    await tester.pump();
    expect(tester.getRect(settings).top, greaterThan(495.5));
    await tester.tap(settings);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getRect(find.byType(ReaderSettingsPage)).top, 495.5);
    expect(store.pageIndices, [3]);
  });
}
