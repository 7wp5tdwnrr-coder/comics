import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:comics/copy_manga/copy_manga.dart';
import 'package:comics/features/discovery/presentation/home_feed_widgets.dart';
import 'package:comics/features/library/data/library_database.dart';
import 'package:comics/features/reader/presentation/reader_settings_page.dart';
import 'package:comics/shared/presentation/widgets/cached_image_feedback.dart';
import 'package:duo_kit/duo_kit.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../application/reader_settings_provider.dart';

typedef ChapterReaderQuery = ({String comicId, String chapterId});

final chapterReaderProvider =
    FutureProvider.family<ChapterContentResultDto, ChapterReaderQuery>(
      (ref, args) => ref
          .watch(comicsApiProvider)
          .chapter(comicId: args.comicId, chapterId: args.chapterId),
    );

class ChapterReaderPage extends HookConsumerWidget {
  const ChapterReaderPage({
    required this.comicId,
    required this.comicName,
    required this.comicCover,
    required this.comicAuthor,
    required this.groupName,
    required this.groupPathWord,
    required this.chapterId,
    required this.chapterName,
    this.hasStripTheme = false,
    this.initialPageIndex = 0,
    super.key,
  });

  final String comicId;
  final String comicName;
  final String comicCover;
  final String comicAuthor;
  final String groupName;
  final String groupPathWord;
  final String chapterId;
  final String chapterName;
  final bool hasStripTheme;
  final int initialPageIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = chapterReaderProvider((
      comicId: comicId,
      chapterId: chapterId,
    ));
    final chapter = ref.watch(provider);
    final resolvedChapterName = chapter.when(
      data: (data) => data.chapter.name.isNotEmpty
          ? data.chapter.name
          : chapterName,
      loading: () => chapterName,
      error: (_, _) => chapterName,
    );
    final nextChapterId = chapter.when(
      data: (data) => data.chapter.next,
      loading: () => '',
      error: (_, _) => '',
    );
    final chapterImages =
        useRef<({ChapterContentDto chapter, List<String> urls})?>(null);
    final settings = ref.watch(readerSettingsProvider);
    final background = settings.background;
    final geometry = FoldGeometry.of(context);
    final division = geometry.division;
    ReaderMode effectiveMode({
      required AsyncValue<ChapterContentResultDto> content,
      required ReaderMode preference,
    }) {
      final isStrip =
          hasStripTheme ||
          content.when(
            data: (data) => data.chapter.isLong,
            loading: () => false,
            error: (_, _) => false,
          );
      return isStrip ? ReaderMode.continuous : preference;
    }

    final mode = effectiveMode(content: chapter, preference: settings.mode);
    final isManga = mode == ReaderMode.manga;
    final showSpread = readerShowsSpread(geometry: geometry, mode: mode);
    final database = ref.read(libraryDatabaseProvider);
    final currentPageIndex = useRef(initialPageIndex);
    final continuousPosition = useRef<({int index, double fraction})?>(null);
    final displayedPageIndex = useState(initialPageIndex);
    final controlsVisible = useState(false);
    final saveTimer = useRef<Timer?>(null);

    useEffect(() {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      return () {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      };
    }, const []);

    Future<void> saveProgress({required int pageIndex}) {
      return database.recordReading(
        comic: ComicMetadata(
          pathWord: comicId,
          name: comicName,
          cover: comicCover,
          author: comicAuthor,
        ),
        chapterId: chapterId,
        chapterName: resolvedChapterName,
        groupName: groupName,
        groupPathWord: groupPathWord,
        pageIndex: pageIndex,
      );
    }

    void onPageChanged(int pageIndex) {
      if (currentPageIndex.value == pageIndex) {
        return;
      }
      currentPageIndex.value = pageIndex;
      displayedPageIndex.value = pageIndex;
      saveTimer.value?.cancel();
      saveTimer.value = Timer(const Duration(milliseconds: 600), () {
        saveProgress(pageIndex: pageIndex);
      });
    }

    useEffect(() {
      saveProgress(pageIndex: initialPageIndex);
      return () {
        saveTimer.value?.cancel();
        saveProgress(pageIndex: currentPageIndex.value);
      };
    }, [comicId, chapterId, initialPageIndex]);

    useEffect(() {
      continuousPosition.value = null;
      return null;
    }, [comicId, chapterId, mode]);

    return CupertinoTheme(
      data: CupertinoTheme.of(
        context,
      ).copyWith(brightness: background.brightness),
      child: ColoredBox(
        color: background.color,
        child: Stack(
          children: [
            Positioned.fill(
              child: chapter.when(
                loading: () => const CustomScrollView(
                  slivers: [ContentStateSliver.loading()],
                ),
                error: (error, stackTrace) => CustomScrollView(
                  slivers: [
                    ContentStateSliver.error(
                      error: error,
                      onRetry: () => ref.invalidate(
                        chapterReaderProvider((
                          comicId: comicId,
                          chapterId: chapterId,
                        )),
                      ),
                    ),
                  ],
                ),
                data: (data) {
                  var cached = chapterImages.value;
                  if (cached == null ||
                      !identical(cached.chapter, data.chapter)) {
                    cached = (
                      chapter: data.chapter,
                      urls: chapterImageUrls(chapter: data.chapter),
                    );
                    chapterImages.value = cached;
                  }
                  final images = cached.urls;
                  if (images.isEmpty) {
                    return const CustomScrollView(
                      slivers: [
                        ContentStateSliver.empty(
                          icon: CupertinoIcons.photo,
                          title: '暂无图片',
                          message: '这一章节暂时没有可显示的图片',
                        ),
                      ],
                    );
                  }

                  final restoredPageIndex = currentPageIndex.value
                      .clamp(0, images.length - 1)
                      .toInt();
                  final position = continuousPosition.value;
                  final visiblePageNumber =
                      displayedPageIndex.value.clamp(0, images.length - 1) + 1;
                  void toggleControls() {
                    controlsVisible.value = !controlsVisible.value;
                  }

                  void openNextChapter() {
                    Navigator.of(context).pushReplacement(
                      CupertinoPageRoute<void>(
                        builder: (_) => ChapterReaderPage(
                          comicId: comicId,
                          comicName: comicName,
                          comicCover: comicCover,
                          comicAuthor: comicAuthor,
                          groupName: groupName,
                          groupPathWord: groupPathWord,
                          chapterId: nextChapterId,
                          chapterName: '',
                          hasStripTheme: hasStripTheme,
                        ),
                      ),
                    );
                  }

                  final requestNextChapter = nextChapterId.isEmpty
                      ? null
                      : openNextChapter;

                  return Stack(
                    children: [
                      Positioned.fill(
                        child: ReaderContentPane(
                          split: division != null && !showSpread,
                          child: switch (mode) {
                            ReaderMode.continuous => ContinuousReader(
                              key: ValueKey((geometry.size, division?.bounds)),
                              images: images,
                              initialPageIndex: restoredPageIndex,
                              initialImageFraction:
                                  position != null &&
                                      position.index == restoredPageIndex
                                  ? position.fraction
                                  : 0,
                              onImagePositionChanged: (position) {
                                continuousPosition.value = position;
                              },
                              onPageChanged: onPageChanged,
                              onToggleControls: toggleControls,
                              onRequestNextChapter: requestNextChapter,
                            ),
                            ReaderMode.paged || ReaderMode.manga => PagedReader(
                              key: ValueKey((mode, showSpread)),
                              images: images,
                              initialPageIndex: restoredPageIndex,
                              onPageChanged: onPageChanged,
                              onToggleControls: toggleControls,
                              onRequestNextChapter: requestNextChapter,
                              reverse: isManga,
                              showSpread: showSpread,
                            ),
                          },
                        ),
                      ),
                      if (controlsVisible.value)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DisplayFeatureSubScreen(
                              anchorPoint: FoldAnchor.controls.resolvePoint(
                                context,
                              ),
                              child: SafeArea(
                                top: false,
                                minimum: const EdgeInsets.all(12),
                                child: Align(
                                  alignment: AlignmentDirectional.bottomEnd,
                                  child: ReaderMenuLabel(
                                    child: Text(
                                      '$visiblePageNumber / ${images.length}',
                                      style: const TextStyle(
                                        color: CupertinoColors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            if (controlsVisible.value)
              Positioned.fill(
                child: DisplayFeatureSubScreen(
                  anchorPoint: readerToolsAnchor(context: context, mode: mode),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 36),
                      child: GlassAppBar(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        title: ReaderMenuLabel(
                          child: Text(
                            '$comicName · $groupName · $resolvedChapterName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: CupertinoColors.white,
                            ),
                          ),
                        ),
                        centerTitle: false,
                        leading: GlassIconButton(
                          icon: const Icon(CupertinoIcons.chevron_back),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        actions: [
                          GlassIconButton(
                            icon: const Icon(
                              CupertinoIcons.slider_horizontal_3,
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                CupertinoPageRoute(
                                  builder: (context) => Consumer(
                                    builder: (context, ref, child) =>
                                        DisplayFeatureSubScreen(
                                          anchorPoint: readerToolsAnchor(
                                            context: context,
                                            mode: effectiveMode(
                                              content: ref.watch(provider),
                                              preference: ref
                                                  .watch(readerSettingsProvider)
                                                  .mode,
                                            ),
                                          ),
                                          child: child!,
                                        ),
                                    child: const ReaderSettingsPage(),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ReaderMenuLabel extends StatelessWidget {
  const ReaderMenuLabel({required this.child, super.key});

  final Text child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: const BoxDecoration(
      color: Color(0xDB171717),
      borderRadius: BorderRadius.all(Radius.circular(16)),
    ),
    child: child,
  );
}

bool readerShowsSpread({
  required FoldGeometry geometry,
  required ReaderMode mode,
}) {
  return mode != ReaderMode.continuous &&
      (geometry.division?.axis == Axis.vertical ||
          (geometry.division == null &&
              geometry.availableWidth >= 760 &&
              geometry.size.height >= 500 &&
              geometry.size.aspectRatio > 1));
}

Offset readerToolsAnchor({
  required BuildContext context,
  required ReaderMode mode,
}) {
  final geometry = FoldGeometry.of(context);
  if (geometry.division?.axis == Axis.horizontal) {
    return FoldAnchor.controls.resolvePoint(context);
  }
  if (readerShowsSpread(geometry: geometry, mode: mode)) {
    return Offset(mode == ReaderMode.manga ? double.maxFinite : 0, 0);
  }
  return FoldAnchor.content.resolvePoint(context);
}

class ReaderContentPane extends StatelessWidget {
  const ReaderContentPane({
    required this.split,
    required this.child,
    super.key,
  });

  final bool split;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return split
        ? DisplayFeatureSubScreen(
            anchorPoint: FoldAnchor.content.resolvePoint(context),
            child: child,
          )
        : child;
  }
}

const pullNextChapterThreshold = 120.0;

class NextChapterPullHint extends StatelessWidget {
  const NextChapterPullHint({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 168,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              CupertinoIcons.chevron_up,
              size: 18,
              color: CupertinoColors.systemGrey,
            ),
            const SizedBox(height: 8),
            Text(
              '继续上拉进入下一话',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: CupertinoColors.systemGrey.resolveFrom(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ContinuousReader extends HookWidget {
  const ContinuousReader({
    required this.images,
    required this.initialPageIndex,
    required this.initialImageFraction,
    required this.onImagePositionChanged,
    required this.onPageChanged,
    required this.onToggleControls,
    this.onRequestNextChapter,
    super.key,
  });

  final List<String> images;
  final int initialPageIndex;
  final double initialImageFraction;
  final ValueChanged<({int index, double fraction})> onImagePositionChanged;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onToggleControls;
  final VoidCallback? onRequestNextChapter;

  @override
  Widget build(BuildContext context) {
    final positionsListener = useMemoized(ItemPositionsListener.create);
    final scrollController = useMemoized(ItemScrollController.new);
    final pendingFraction = useRef(initialImageFraction);
    final lastReportedPage = useRef(initialPageIndex);
    final pullOverscroll = useRef(0.0);
    final pullConsumed = useRef(false);

    useEffect(() {
      void reportVisiblePage() {
        final visible =
            positionsListener.itemPositions.value
                .where(
                  (position) =>
                      position.index < images.length &&
                      position.itemTrailingEdge > 0 &&
                      position.itemLeadingEdge < 1,
                )
                .toList()
              ..sort(
                (first, second) =>
                    first.itemLeadingEdge.compareTo(second.itemLeadingEdge),
              );
        if (visible.isEmpty) {
          return;
        }

        final position =
            visible
                .where((position) => position.itemLeadingEdge <= 0)
                .fold<ItemPosition?>(
                  null,
                  (current, position) =>
                      current == null ||
                          position.itemLeadingEdge > current.itemLeadingEdge
                      ? position
                      : current,
                ) ??
            visible.first;
        final imageExtent =
            position.itemTrailingEdge - position.itemLeadingEdge;
        if (pendingFraction.value > 0) {
          if (position.index != lastReportedPage.value || imageExtent <= 0) {
            return;
          }
          final alignment = -pendingFraction.value * imageExtent;
          pendingFraction.value = 0;
          scrollController.jumpTo(index: position.index, alignment: alignment);
          return;
        }
        final page = position.index;
        onImagePositionChanged((
          index: page,
          fraction: imageExtent > 0
              ? (-position.itemLeadingEdge / imageExtent).clamp(0.0, 1.0)
              : 0,
        ));
        if (page == lastReportedPage.value) {
          return;
        }
        lastReportedPage.value = page;
        onPageChanged(page);
        preloadFollowing(context: context, images: images, index: page);
      }

      positionsListener.itemPositions.addListener(reportVisiblePage);
      return () {
        positionsListener.itemPositions.removeListener(reportVisiblePage);
      };
    }, [images, positionsListener]);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: (details) {
        if (readerCenterContains(context.size!, details.localPosition)) {
          onToggleControls();
        }
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          final requestNext = onRequestNextChapter;
          if (requestNext == null) {
            return false;
          }
          if (notification is ScrollStartNotification) {
            pullOverscroll.value = 0;
            pullConsumed.value = false;
          } else if (notification is ScrollUpdateNotification) {
            final metrics = notification.metrics;
            final beyond = metrics.pixels - metrics.maxScrollExtent;
            if (beyond <= 0) {
              pullOverscroll.value = 0;
              pullConsumed.value = false;
            } else {
              pullOverscroll.value = beyond;
              if (!pullConsumed.value &&
                  beyond >= pullNextChapterThreshold) {
                pullConsumed.value = true;
                pullOverscroll.value = 0;
                requestNext();
              }
            }
          } else if (notification is OverscrollNotification) {
            if (notification.metrics.extentAfter > 0 ||
                notification.overscroll <= 0) {
              return false;
            }
            pullOverscroll.value += notification.overscroll;
            if (!pullConsumed.value &&
                pullOverscroll.value >= pullNextChapterThreshold) {
              pullConsumed.value = true;
              pullOverscroll.value = 0;
              requestNext();
            }
          }
          return false;
        },
        child: ScrollablePositionedList.builder(
          padding: EdgeInsets.zero,
          initialScrollIndex: initialPageIndex,
          itemScrollController: scrollController,
          itemPositionsListener: positionsListener,
          itemCount: images.length + (onRequestNextChapter == null ? 0 : 1),
          itemBuilder: (context, index) {
            if (index >= images.length) {
              return const NextChapterPullHint();
            }
            return ChapterImage(
              imageUrl: images[index],
              onBuilt: () => preloadFollowing(
                context: context,
                images: images,
                index: index,
              ),
            );
          },
        ),
      ),
    );
  }
}

bool readerCenterContains(Size size, Offset point) =>
    (point.dx - size.width / 2).abs() <= size.width / 6 &&
    (point.dy - size.height / 2).abs() <= size.height / 6;

class PagedReader extends HookWidget {
  const PagedReader({
    required this.images,
    required this.initialPageIndex,
    required this.onPageChanged,
    required this.onToggleControls,
    required this.reverse,
    required this.showSpread,
    this.onRequestNextChapter,
    super.key,
  });

  final List<String> images;
  final int initialPageIndex;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onToggleControls;
  final bool reverse;
  final bool showSpread;
  final VoidCallback? onRequestNextChapter;

  @override
  Widget build(BuildContext context) {
    final pagingLocked = useState(false);
    final pagingLocks = useRef(<Object>{});
    final pagesPerSlot = showSpread ? 2 : 1;
    final slotCount = (images.length + pagesPerSlot - 1) ~/ pagesPerSlot;
    final initialSlot = initialPageIndex ~/ pagesPerSlot;
    final currentSlot = useRef(initialSlot);
    final pageController = usePageController(
      initialPage: initialSlot,
      keepPage: false,
    );
    final reversed =
        reverse != (Directionality.of(context) == TextDirection.rtl);
    final pullOverscroll = useRef(0.0);
    final pullConsumed = useRef(false);

    void moveToSlot({required int slot}) {
      if (pagingLocked.value ||
          !pageController.hasClients ||
          slot < 0 ||
          slot >= slotCount) {
        return;
      }
      pageController.animateToPage(
        slot,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    }

    void handleTap(TapUpDetails details) {
      final width = context.size!.width;
      final horizontalPosition = details.localPosition.dx;
      if (horizontalPosition < width / 3) {
        moveToSlot(slot: currentSlot.value + (reverse ? 1 : -1));
      } else if (horizontalPosition > width * 2 / 3) {
        moveToSlot(slot: currentSlot.value + (reverse ? -1 : 1));
      } else if (readerCenterContains(context.size!, details.localPosition)) {
        onToggleControls();
      }
    }

    void setPagingLocked(Object image, bool locked) {
      if (!context.mounted) return;
      if (locked) {
        pagingLocks.value.add(image);
      } else {
        pagingLocks.value.remove(image);
      }
      final value = pagingLocks.value.isNotEmpty;
      if (pagingLocked.value == value) return;
      pagingLocked.value = value;
      if (value) return;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted ||
            pagingLocked.value ||
            !pageController.hasClients) {
          return;
        }
        pageController.animateToPage(
          currentSlot.value,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
        );
      });
    }

    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        preloadFollowing(
          context: context,
          images: images,
          index: initialPageIndex,
        );
      });
      return null;
    }, [images]);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: handleTap,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          final requestNext = onRequestNextChapter;
          if (requestNext == null ||
              pullConsumed.value ||
              currentSlot.value != slotCount - 1) {
            return false;
          }
          if (notification is ScrollUpdateNotification) {
            final metrics = notification.metrics;
            final beyond = reversed
                ? metrics.minScrollExtent - metrics.pixels
                : metrics.pixels - metrics.maxScrollExtent;
            if (beyond <= 0) {
              pullOverscroll.value = 0;
            } else {
              pullOverscroll.value = beyond;
              if (beyond >= pullNextChapterThreshold) {
                pullConsumed.value = true;
                pullOverscroll.value = 0;
                requestNext();
              }
            }
          } else if (notification is OverscrollNotification) {
            final beyond = reversed
                ? -notification.overscroll
                : notification.overscroll;
            if (beyond <= 0) {
              return false;
            }
            pullOverscroll.value += beyond;
            if (pullOverscroll.value >= pullNextChapterThreshold) {
              pullConsumed.value = true;
              pullOverscroll.value = 0;
              requestNext();
            }
          }
          return false;
        },
        child: PageView.builder(
          controller: pageController,
          reverse: reversed,
          physics: pagingLocked.value
              ? const NeverScrollableScrollPhysics()
              : null,
          itemCount: slotCount,
          onPageChanged: (slot) {
            if (slot == currentSlot.value) return;
            currentSlot.value = slot;
            final pageIndex = slot * pagesPerSlot;
            onPageChanged(pageIndex);
            preloadFollowing(
              context: context,
              images: images,
              index: pageIndex,
            );
          },
          itemBuilder: (context, slot) {
            final firstPage = slot * pagesPerSlot;
            if (!showSpread) {
              return ZoomableChapterImage(
                imageUrl: images[firstPage],
                onPagingLockChanged: setPagingLocked,
              );
            }

            final secondPage = firstPage + 1;
            return Directionality(
              textDirection: reverse ? TextDirection.rtl : TextDirection.ltr,
              child: FoldSplitView(
                first: ZoomableChapterImage(
                  imageUrl: images[firstPage],
                  onPagingLockChanged: setPagingLocked,
                ),
                second: secondPage < images.length
                    ? ZoomableChapterImage(
                        imageUrl: images[secondPage],
                        onPagingLockChanged: setPagingLocked,
                      )
                    : const SizedBox.expand(),
                unfoldedBuilder: (context, first, second) => Row(
                  children: [
                    Expanded(child: first),
                    Expanded(child: second),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ZoomableChapterImage extends HookWidget {
  const ZoomableChapterImage({
    required this.imageUrl,
    required this.onPagingLockChanged,
    super.key,
  });

  final String imageUrl;
  final void Function(Object image, bool locked) onPagingLockChanged;

  @override
  Widget build(BuildContext context) {
    final controller = useMemoized(TransformationController.new);
    final isZoomed = useState(false);
    final activePointers = useRef(<int>{});
    final lockOwner = useMemoized(Object.new);
    final holdsPagingLock = useRef(false);

    void setPagingLock({required bool locked}) {
      if (holdsPagingLock.value == locked) return;
      holdsPagingLock.value = locked;
      onPagingLockChanged(lockOwner, locked);
    }

    useEffect(() {
      return () {
        controller.dispose();
        if (holdsPagingLock.value) {
          scheduleMicrotask(() => setPagingLock(locked: false));
        }
      };
    }, [controller]);

    void updateZoomState() {
      final zoomed = controller.value.getMaxScaleOnAxis() > 1.01;
      if (isZoomed.value != zoomed) isZoomed.value = zoomed;
    }

    void removePointer({required int pointer}) {
      activePointers.value.remove(pointer);
      if (activePointers.value.isEmpty && !isZoomed.value) {
        setPagingLock(locked: false);
      }
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        activePointers.value.add(event.pointer);
        if (activePointers.value.length >= 2) setPagingLock(locked: true);
      },
      onPointerUp: (event) => removePointer(pointer: event.pointer),
      onPointerCancel: (event) => removePointer(pointer: event.pointer),
      child: InteractiveViewer(
        transformationController: controller,
        minScale: 1,
        maxScale: 4,
        panEnabled: isZoomed.value,
        scaleEnabled: true,
        clipBehavior: Clip.hardEdge,
        onInteractionStart: (details) {
          if (details.pointerCount >= 2 || isZoomed.value) {
            setPagingLock(locked: true);
          }
        },
        onInteractionUpdate: (details) {
          updateZoomState();
          if (details.pointerCount >= 2 || isZoomed.value) {
            setPagingLock(locked: true);
          }
        },
        onInteractionEnd: (_) {
          updateZoomState();
          setPagingLock(
            locked: isZoomed.value || activePointers.value.isNotEmpty,
          );
          if (!isZoomed.value) controller.value = Matrix4.identity();
        },
        child: SizedBox.expand(
          child: ChapterImage(imageUrl: imageUrl, expand: true),
        ),
      ),
    );
  }
}

class ChapterImage extends HookWidget {
  const ChapterImage({
    required this.imageUrl,
    super.key,
    this.onBuilt,
    this.expand = false,
  });

  final String imageUrl;
  final VoidCallback? onBuilt;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    useEffect(() {
      onBuilt?.call();
      return null;
    }, [imageUrl]);

    return CachedNetworkImage(
      imageUrl: imageUrl,
      width: double.infinity,
      height: expand ? double.infinity : null,
      fit: expand ? BoxFit.cover : BoxFit.fitWidth,
      progressIndicatorBuilder: (context, url, progress) => expand
          ? SizedBox.expand(
              child: CachedImageLoading(progress: progress.progress),
            )
          : SizedBox(
              height: 320,
              child: CachedImageLoading(progress: progress.progress),
            ),
      errorWidget: (context, url, error) => expand
          ? const SizedBox.expand(child: CachedImageError())
          : const SizedBox(height: 320, child: CachedImageError()),
    );
  }
}

void preloadFollowing({
  required BuildContext context,
  required List<String> images,
  required int index,
}) {
  final end = (index + 5).clamp(0, images.length);
  for (var next = index + 1; next < end; next++) {
    precacheImage(
      CachedNetworkImageProvider(images[next]),
      context,
    ).catchError((_) {});
  }
}

List<String> chapterImageUrls({required ChapterContentDto chapter}) {
  final imageUrls = chapter.contents
      .map((image) => image.url)
      .toList(growable: false);
  final words = chapter.words;
  final hasValidOrder =
      words.length == imageUrls.length &&
      words.toSet().length == imageUrls.length &&
      words.every((index) => index >= 0 && index < imageUrls.length);
  if (!hasValidOrder) {
    return imageUrls.where((url) => url.isNotEmpty).toList(growable: false);
  }

  final orderedImageUrls = List.filled(imageUrls.length, '');
  for (var index = 0; index < imageUrls.length; index++) {
    orderedImageUrls[words[index]] = imageUrls[index];
  }
  return orderedImageUrls
      .where((url) => url.isNotEmpty)
      .toList(growable: false);
}
