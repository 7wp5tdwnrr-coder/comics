import 'package:comics/copy_manga/copy_manga.dart';
import 'package:comics/features/comic/presentation/comic_chapter_list_page.dart';
import 'package:comics/features/comic/presentation/comic_detail_page.dart';
import 'package:comics/features/comic/presentation/comic_list_detail_page.dart';
import 'package:comics/features/discovery/presentation/home_feed_widgets.dart';
import 'package:comics/features/library/data/library_database.dart';
import 'package:comics/features/library/presentation/comic_library_page.dart';
import 'package:comics/features/reader/presentation/chapter_reader_page.dart';
import 'package:comics/shared/application/shared_preferences_provider.dart';
import 'package:duo_kit/testing.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reader_fold_test.dart' show ProgressStore;

class ChapterListApi extends Fake implements CopyMangaApi {
  @override
  Future<ChapterListResultDto> chapters({
    required String comicId,
    required String groupId,
    required int limit,
    required int offset,
    bool inMainland = false,
    String requestId = '',
    int platform = 3,
  }) async {
    expect((comicId, groupId), ('one', 'main'));
    return const ChapterListResultDto(
      total: 1,
      list: [ChapterDto(uuid: 'first', name: '第一章')],
    );
  }
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'bookshelf opens the selected comic beside its cover in $brightness',
      (tester) async {
        const book = ComicMetadata(
          pathWord: 'one',
          name: '山海',
          author: '作者',
          cover: 'https://example.invalid/cover',
        );
        final data = FoldTestPose.duoHalfOpenedLandscape.data.copyWith(
          platformBrightness: brightness,
          textScaler: const TextScaler.linear(1.6),
        );
        SharedPreferences.setMockInitialValues({});
        final preferences = await SharedPreferences.getInstance();
        const group = (comicPathWord: 'one', groupPathWord: 'main');
        final progress = ComicReadingProgress(
          chapterId: 'first',
          chapterName: '第一章',
          groupName: '正篇',
          groupPathWord: 'main',
          pageIndex: 1,
          updatedAt: DateTime(2026),
        );
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = data.size;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(preferences),
              libraryDatabaseProvider.overrideWithValue(ProgressStore()),
              comicsApiProvider.overrideWithValue(ChapterListApi()),
              comicGroupProgressProvider(
                group,
              ).overrideWith((ref) => Stream.value(progress)),
              comicChapterProgressesProvider(
                group,
              ).overrideWith((ref) => Stream.value({})),
              chapterReaderProvider((
                comicId: 'one',
                chapterId: 'first',
              )).overrideWith(
                (ref) async => const ChapterContentResultDto(
                  chapter: ChapterContentDto(
                    contents: [
                      ChapterImageDto(url: 'https://example.invalid/1'),
                      ChapterImageDto(url: 'https://example.invalid/2'),
                      ChapterImageDto(url: 'https://example.invalid/3'),
                      ChapterImageDto(url: 'https://example.invalid/4'),
                      ChapterImageDto(url: 'https://example.invalid/5'),
                    ],
                  ),
                ),
              ),
              favoriteComicsProvider.overrideWith(
                (ref) => Stream.value(const [
                  ComicLibraryItem(comic: book, isFavorite: true),
                ]),
              ),
              comicInfoProvider(book.pathWord).overrideWith(
                (ref) async => ComicInfoResultDto(
                  comic: ComicInfoDto(
                    pathWord: 'one',
                    name: '山海',
                    brief: '山海简介',
                    themes: brightness == Brightness.light
                        ? const [NamedPathDto(name: '條漫')]
                        : const [NamedPathDto(pathWord: 'tiaoman')],
                  ),
                  groups: const {
                    'main': ChapterGroupDto(
                      name: '正篇',
                      pathWord: 'main',
                      count: 1,
                    ),
                  },
                ),
              ),
              comicLibraryItemProvider(
                book.pathWord,
              ).overrideWith((ref) => Stream.value(null)),
              comicLatestProgressProvider(
                book.pathWord,
              ).overrideWith((ref) => Stream.value(progress)),
              comicDetailToolbarIconColorProvider(
                book.cover,
              ).overrideWith((ref) async => null),
            ],
            child: CupertinoApp(
              theme: CupertinoThemeData(brightness: brightness),
              builder: (context, child) =>
                  MediaQuery(data: data, child: child!),
              home: const ComicLibraryPage(),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(tester.getTopLeft(find.byType(ComicCoverCard)).dx, 16);
        expect(tester.getTopLeft(find.text('书架')).dx, 16);
        await tester.tap(find.text(book.name));
        await tester.pump();
        await tester.pump();
        expect(find.text('山海简介'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('山海简介')).dx,
          tester.getRect(find.byType(ComicDetailPage)).left + 16,
        );
        expect(
          tester.getRect(find.byType(ComicDetailPage)).left,
          greaterThan(tester.getRect(find.text('作者')).right),
        );
        await tester.tap(find.text('继续上次阅读'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(tester.getSize(find.byType(ChapterReaderPage)), data.size);
        expect(find.byType(ContinuousReader), findsOneWidget);
        await tester.tap(find.byType(ContinuousReader));
        await tester.pump();
        expect(find.text('2 / 5'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('山海简介'), findsOneWidget);
        await Scrollable.ensureVisible(
          tester.element(find.text('正篇')),
          alignment: 0.5,
        );
        await tester.pump();
        await tester.tap(find.text('正篇'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        for (final entry in ['第一章', '继续本分组上次阅读']) {
          await tester.tap(find.text(entry));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expect(find.byType(ContinuousReader), findsOneWidget);
          await tester.tap(find.byType(ContinuousReader));
          await tester.pump();
          expect(find.text(entry == '第一章' ? '1 / 5' : '2 / 5'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
        }
      },
    );
  }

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
    await tester.dragFrom(const Offset(2, 240), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('漫画 $index').hitTestable(), findsOneWidget);
    expect(list.position.pixels, offset);
    expect(find.text('阅读 ${index + 1}'), findsNothing);
  });
}
