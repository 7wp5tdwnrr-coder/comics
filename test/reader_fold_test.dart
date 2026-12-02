import 'package:comics/copy_manga/copy_manga.dart';
import 'package:comics/features/library/data/library_database.dart';
import 'package:comics/features/reader/application/reader_settings_provider.dart';
import 'package:comics/features/reader/presentation/chapter_reader_page.dart';
import 'package:comics/shared/application/shared_preferences_provider.dart';
import 'package:duo_kit/testing.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProgressStore extends Fake implements LibraryDatabase {
  @override
  Future<void> recordReading({
    required ComicMetadata comic,
    required String chapterId,
    required String chapterName,
    required String groupName,
    required String groupPathWord,
    required int pageIndex,
  }) async {}
}

void main() {
  for (final mode in ReaderMode.values) {
    testWidgets(
      '${mode.name} reader fits the pane as the Duo folds and opens',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          ReaderSettingsNotifier.modeKey: mode.name,
        });
        final preferences = await SharedPreferences.getInstance();
        final store = ProgressStore();
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final pose = ValueNotifier(FoldTestPose.duoInnerLandscape);
        addTearDown(pose.dispose);
        tester.view.physicalSize = pose.value.data.size;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(preferences),
              libraryDatabaseProvider.overrideWithValue(store),
              chapterReaderProvider((
                comicId: 'book',
                chapterId: 'one',
              )).overrideWith(
                (ref) async => const ChapterContentResultDto(
                  chapter: ChapterContentDto(
                    contents: [
                      ChapterImageDto(url: 'https://example.invalid/1'),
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
              home: const ChapterReaderPage(
                comicId: 'book',
                comicName: 'Book',
                comicCover: '',
                comicAuthor: '',
                groupName: '',
                groupPathWord: '',
                chapterId: 'one',
                chapterName: 'One',
              ),
            ),
          ),
        );
        await tester.pump();
        for (final next in [
          FoldTestPose.duoHalfOpenedLandscape,
          FoldTestPose.duoHalfOpenedPortrait,
          FoldTestPose.duoInnerPortrait,
        ]) {
          tester.view.physicalSize = next.data.size;
          pose.value = next;
          await tester.pump();
          final rect = tester.getRect(
            find.byType(
              mode == ReaderMode.continuous ? ContinuousReader : PagedReader,
            ),
          );
          switch (next) {
            case FoldTestPose.duoHalfOpenedLandscape:
              expect(rect.left, greaterThanOrEqualTo(495.5));
            case FoldTestPose.duoHalfOpenedPortrait:
              expect(rect.bottom, lessThanOrEqualTo(455.5));
            default:
              expect(rect.height, next.data.size.height);
          }
          expect(rect.shortestSide, greaterThan(250));
        }
      },
    );
  }
}
