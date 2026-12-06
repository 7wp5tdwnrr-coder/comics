import 'package:cached_network_image/cached_network_image.dart';
import 'package:comics/copy_manga/copy_manga.dart';
import 'package:comics/features/comic/presentation/comic_author_names.dart';
import 'package:comics/features/comic/presentation/comic_detail_page.dart';
import 'package:comics/features/ranking/presentation/comic_ranking_period.dart';
import 'package:comics/shared/presentation/theme/app_theme.dart';
import 'package:comics/shared/presentation/widgets/cached_image_feedback.dart';
import 'package:comics/shared/presentation/widgets/pane_grid.dart';
import 'package:dio/dio.dart';
import 'package:duo_kit/duo_kit.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import 'home_featured_ads.dart';

class HomeFeedContent extends StatelessWidget {
  const HomeFeedContent({
    required this.data,
    required this.onFinishedTap,
    required this.onNewReleaseTap,
    required this.onRankingPeriodSelected,
    super.key,
  });

  final HomeResultDto data;
  final VoidCallback onFinishedTap;
  final VoidCallback onNewReleaseTap;
  final ValueChanged<ComicRankingPeriod> onRankingPeriodSelected;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final safe = MediaQuery.paddingOf(context);
        final wide =
            constraints.crossAxisExtent - safe.horizontal >= 600 &&
            MediaQuery.sizeOf(context).shortestSide >= 600;
        final division = FoldGeometry.of(context).division;
        final fold = division?.axis == Axis.vertical ? division!.bounds : null;
        final featured = data.recommended.list
            .map((item) => item.comic)
            .toList(growable: false);
        return SliverSafeArea(
          top: wide || fold != null,
          bottom: false,
          sliver: fold == null
              ? buildFeed(wide: wide, featured: featured)
              : SliverCrossAxisGroup(
                  slivers: [
                    SliverConstrainedCrossAxis(
                      maxExtent: fold.left - safe.left,
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          HomeFeaturedAds(comics: featured, portrait: true),
                          ...browseSections(wide: true),
                          const SliverToBoxAdapter(child: SizedBox(height: 92)),
                        ],
                      ),
                    ),
                    if (fold.width > 0)
                      SliverConstrainedCrossAxis(
                        maxExtent: fold.width,
                        sliver: const SliverToBoxAdapter(
                          child: SizedBox.shrink(),
                        ),
                      ),
                    SliverCrossAxisExpanded(
                      flex: 1,
                      sliver: SliverMainAxisGroup(
                        slivers: [
                          hotSection(wide: true),
                          ...rankSections(wide: true),
                          const SliverToBoxAdapter(child: SizedBox(height: 92)),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget buildFeed({required bool wide, required List<HomeComicDto> featured}) {
    return SliverMainAxisGroup(
      slivers: [
        if (wide && featured.isNotEmpty && data.hot.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.only(
              left: PaneGrid.columnSpacing,
              top: PaneGrid.columnSpacing,
            ),
            sliver: SliverCrossAxisGroup(
              slivers: [
                SliverConstrainedCrossAxis(
                  maxExtent: 192,
                  sliver: HomeFeaturedAds(comics: featured, portrait: true),
                ),
                SliverCrossAxisExpanded(
                  flex: 1,
                  sliver: hotSection(wide: true),
                ),
              ],
            ),
          )
        else ...[
          HomeFeaturedAds(comics: featured, portrait: wide),
          hotSection(wide: wide),
        ],
        ...browseSections(wide: wide),
        ...rankSections(wide: wide),
        const SliverToBoxAdapter(child: SizedBox(height: 92)),
      ],
    );
  }

  List<Widget> browseSections({required bool wide}) => [
    HorizontalComicSection<HomeUpdateDto>(
      wide: wide,
      title: '全新上架',
      comics: data.latest,
      comicIdOf: (item) => item.comic.pathWord,
      comicNameOf: (item) => item.comic.name,
      comicCoverOf: (item) => item.comic.cover,
      comicAuthorsOf: (item) => item.comic.authors,
      onTitleTap: onNewReleaseTap,
    ),
    HorizontalComicSection<HomeComicDto>(
      wide: wide,
      title: '已完结',
      comics: data.finished.list,
      comicIdOf: (item) => item.pathWord,
      comicNameOf: (item) => item.name,
      comicCoverOf: (item) => item.cover,
      comicAuthorsOf: (item) => item.authors,
      onTitleTap: onFinishedTap,
    ),
  ];

  List<Widget> rankSections({required bool wide}) => [
    HorizontalComicSection<HomeRankItemDto>(
      wide: wide,
      title: '日榜',
      comics: data.rankDay.list,
      comicIdOf: (item) => item.comic.pathWord,
      comicNameOf: (item) => item.comic.name,
      comicCoverOf: (item) => item.comic.cover,
      comicAuthorsOf: (item) => item.comic.authors,
      badgeOf: (item) => '${item.sort}',
      onTitleTap: () => onRankingPeriodSelected(ComicRankingPeriod.day),
    ),
    HorizontalComicSection<HomeRankItemDto>(
      wide: wide,
      title: '周榜',
      comics: data.rankWeek.list,
      comicIdOf: (item) => item.comic.pathWord,
      comicNameOf: (item) => item.comic.name,
      comicCoverOf: (item) => item.comic.cover,
      comicAuthorsOf: (item) => item.comic.authors,
      badgeOf: (item) => '${item.sort}',
      onTitleTap: () => onRankingPeriodSelected(ComicRankingPeriod.week),
    ),
    HorizontalComicSection<HomeRankItemDto>(
      wide: wide,
      title: '月榜',
      comics: data.rankMonth.list,
      comicIdOf: (item) => item.comic.pathWord,
      comicNameOf: (item) => item.comic.name,
      comicCoverOf: (item) => item.comic.cover,
      comicAuthorsOf: (item) => item.comic.authors,
      badgeOf: (item) => '${item.sort}',
      onTitleTap: () => onRankingPeriodSelected(ComicRankingPeriod.month),
    ),
  ];

  Widget hotSection({required bool wide}) =>
      HorizontalComicSection<HomeUpdateDto>(
        wide: wide,
        title: '热门更新',
        comics: data.hot,
        comicIdOf: (item) => item.comic.pathWord,
        comicNameOf: (item) => item.comic.name,
        comicCoverOf: (item) => item.comic.cover,
        comicAuthorsOf: (item) => item.comic.authors,
      );
}

class HorizontalComicSection<T> extends HookWidget {
  const HorizontalComicSection({
    required this.title,
    required this.comics,
    required this.comicIdOf,
    required this.comicNameOf,
    required this.comicCoverOf,
    required this.comicAuthorsOf,
    super.key,
    this.badgeOf,
    this.onTitleTap,
    this.wide = false,
  });

  final String title;
  final List<T> comics;
  final String Function(T) comicIdOf;
  final String Function(T) comicNameOf;
  final String Function(T) comicCoverOf;
  final List<NamedPathDto> Function(T) comicAuthorsOf;
  final String? Function(T)? badgeOf;
  final VoidCallback? onTitleTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final pageController = usePageController(viewportFraction: .77);

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTitleTap,
            child: PanePadding(
              bottom: 8,
              top: 12,
              child: Row(
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: CupertinoColors.label.resolveFrom(context),
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (onTitleTap != null) ...[
                    const SizedBox(width: 6),
                    Icon(
                      CupertinoIcons.chevron_right,
                      color: CupertinoColors.secondaryLabel.resolveFrom(
                        context,
                      ),
                      size: 16,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: wide ? (comics.isEmpty ? 0 : 240) : 300,
            child: PanePadding(
              child: wide
                  ? ListView.separated(
                      key: PageStorageKey('home-shelf-$title'),
                      padding: EdgeInsets.zero,
                      scrollDirection: Axis.horizontal,
                      itemCount: comics.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: PaneGrid.columnSpacing),
                      itemBuilder: (context, index) {
                        final comic = comics[index];
                        return SizedBox(
                          width: 160,
                          child: ComicCoverCard(
                            cover: comicCoverOf(comic),
                            name: comicNameOf(comic),
                            author: comicAuthorNames(
                              authors: comicAuthorsOf(comic),
                            ),
                            badge: badgeOf?.call(comic),
                            onTap: (tag) => openComic(
                              context: context,
                              comic: comic,
                              heroTag: tag,
                            ),
                          ),
                        );
                      },
                    )
                  : PageView.builder(
                      key: PageStorageKey('PageView-$title'),
                      controller: pageController,
                      clipBehavior: Clip.hardEdge,
                      padEnds: false,
                      physics: const LeadingAlignedPagePhysics(
                        viewportFraction: .77,
                      ),
                      itemCount: comics.length + 1,
                      itemBuilder: (context, index) {
                        if (index == comics.length) {
                          if (onTitleTap == null) {
                            return const EndOfCarouselCard();
                          }
                          return MoreComicsCard(
                            sectionTitle: title,
                            onTap: onTitleTap!,
                          );
                        }

                        final comic = comics[index];
                        final comicName = comicNameOf(comic);
                        final comicCover = comicCoverOf(comic);
                        final authorText = comicAuthorNames(
                          authors: comicAuthorsOf(comic),
                        );

                        return AnimatedBuilder(
                          animation: pageController,
                          builder: (context, child) {
                            final page = pageController.hasClients
                                ? pageController.page ?? 0
                                : 0.0;
                            final distance = (page - index).abs().clamp(
                              0.0,
                              1.0,
                            );

                            return Padding(
                              padding: const EdgeInsets.only(
                                right: PaneGrid.columnSpacing,
                                bottom: 12,
                              ),
                              child: Transform.scale(
                                alignment: Alignment.centerLeft,
                                scale: 1 - distance * .1,
                                child: Opacity(
                                  opacity: 1 - distance * .18,
                                  child: child,
                                ),
                              ),
                            );
                          },
                          child: ComicCoverCard(
                            cover: comicCover,
                            name: comicName,
                            author: authorText,
                            badge: badgeOf?.call(comic),
                            onTap: (heroTag) async {
                              final page = pageController.hasClients
                                  ? pageController.page ?? 0
                                  : 0.0;
                              final isLeading = (page - index).abs() < .01;

                              if (!isLeading) {
                                await pageController.animateToPage(
                                  index,
                                  duration: const Duration(milliseconds: 350),
                                  curve: Curves.easeOutCubic,
                                );
                                return;
                              }

                              openComic(
                                context: context,
                                comic: comic,
                                heroTag: heroTag,
                              );
                            },
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  void openComic({
    required BuildContext context,
    required T comic,
    required Object heroTag,
  }) {
    final comicId = comicIdOf(comic);
    if (comicId.isEmpty) return;
    Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => ComicDetailPage(
          heroTag: heroTag,
          comicId: comicId,
          cover: comicCoverOf(comic),
        ),
      ),
    );
  }
}

class MoreComicsCard extends StatelessWidget {
  const MoreComicsCard({
    required this.sectionTitle,
    required this.onTap,
    super.key,
  });

  final String sectionTitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 12),
          child: SizedBox(
            width: 62,
            height: double.infinity,
            child: GlassContainer(
              padding: const EdgeInsets.all(12),
              shape: const LiquidRoundedSuperellipse(borderRadius: 26),
              alignment: .center,
              child: Icon(
                CupertinoIcons.chevron_forward,
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EndOfCarouselCard extends StatelessWidget {
  const EndOfCarouselCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 12),
        child: SizedBox(
          width: 62,
          height: double.infinity,
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            shape: const LiquidRoundedSuperellipse(borderRadius: 26),
            alignment: .center,
            child: Text(
              '没\n有\n更\n多\n了',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: CupertinoColors.secondaryLabel.resolveFrom(context),
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LeadingAlignedPagePhysics extends PageScrollPhysics {
  const LeadingAlignedPagePhysics({
    required this.viewportFraction,
    super.parent,
  });

  final double viewportFraction;

  @override
  LeadingAlignedPagePhysics applyTo(ScrollPhysics? ancestor) {
    return LeadingAlignedPagePhysics(
      viewportFraction: viewportFraction,
      parent: buildParent(ancestor),
    );
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final trailingPlaceholderExtent =
        position.viewportDimension * (2 * viewportFraction - 1);
    final maxLeadingOffset =
        position.maxScrollExtent - trailingPlaceholderExtent;

    if (value > maxLeadingOffset && position.pixels <= maxLeadingOffset) {
      return value - maxLeadingOffset;
    }
    if (position.pixels > maxLeadingOffset && value > position.pixels) {
      return value - position.pixels;
    }

    return super.applyBoundaryConditions(position, value);
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: PanePadding(
        child: Row(
          children: [
            Text(
              title,
              style: TextStyle(
                color: CupertinoColors.label.resolveFrom(context),
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ComicCoverCard extends HookWidget {
  const ComicCoverCard({
    required this.cover,
    required this.name,
    required this.author,
    required this.onTap,
    this.badge,
    super.key,
  });

  final String cover;
  final String name;
  final String author;
  final String? badge;
  final ValueChanged<Object> onTap;

  @override
  Widget build(BuildContext context) {
    final heroTag = useMemoized(Object.new);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(heroTag),
      child: Hero(
        tag: heroTag,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImage(
                imageUrl: cover,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                progressIndicatorBuilder: buildCachedImageLoading,
                errorWidget: buildCachedImageError,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [0, .1, .7, 1],
                    colors: [
                      Color(0x12000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0x5F000000),
                    ],
                  ),
                ),
              ),
              if (badge != null)
                Positioned(
                  top: 8,
                  right: 8,
                  child: GlassContainer(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    shape: const LiquidRoundedSuperellipse(borderRadius: 26),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Color.fromARGB(255, 255, 255, 255),
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 4,
                right: 4,
                bottom: 4,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.coverCaption,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.coverTitle,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.coverAuthor,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef ErrorPresentation = (IconData icon, String title, String message);

class ContentStateSliver extends StatelessWidget {
  const ContentStateSliver.loading({super.key})
    : icon = CupertinoIcons.circle,
      title = '正在加载',
      message = '正在获取内容，请稍候',
      iconColor = AppTheme.vermilion,
      loading = true,
      onRetry = null;

  factory ContentStateSliver.error({
    required Object error,
    VoidCallback? onRetry,
    Key? key,
  }) {
    final presentation = errorPresentation(error: error);
    return ContentStateSliver.internal(
      key: key,
      icon: presentation.$1,
      title: presentation.$2,
      message: presentation.$3,
      iconColor: AppTheme.vermilion,
      loading: false,
      onRetry: onRetry,
    );
  }

  const ContentStateSliver.internal({
    required this.icon,
    required this.title,
    required this.message,
    required this.iconColor,
    required this.loading,
    this.onRetry,
    super.key,
  });

  const ContentStateSliver.empty({
    required this.icon,
    required this.title,
    required this.message,
    super.key,
  }) : iconColor = AppTheme.vermilion,
       loading = false,
       onRetry = null;

  final IconData icon;
  final String title;
  final String message;
  final Color iconColor;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              loading
                  ? Center(
                      child: GlassProgressIndicator.circular(
                        size: 40,
                        color: CupertinoTheme.of(context).primaryColor,
                      ),
                    )
                  : Icon(
                      icon,
                      size: 48,
                      color: CupertinoDynamicColor.resolve(iconColor, context),
                    ),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: CupertinoColors.label.resolveFrom(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: CupertinoColors.secondaryLabel.resolveFrom(context),
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 20),
                GlassButton.custom(
                  width: 132,
                  height: 44,
                  shape: const LiquidRoundedSuperellipse(borderRadius: 44),
                  onTap: onRetry!,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(CupertinoIcons.refresh, size: 18),
                      SizedBox(width: 8),
                      Text(
                        '重新加载',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static ErrorPresentation errorPresentation({required Object error}) {
    if (error is DioException) {
      final message = responsePayloadMessage(error: error);

      if (error.type == DioExceptionType.badResponse) {
        return switch (error.response?.statusCode) {
          210 => (CupertinoIcons.shield_fill, '访问受限', message),
          400 => (
            CupertinoIcons.exclamationmark_triangle_fill,
            '请求有误',
            message,
          ),
          401 => (
            CupertinoIcons.person_crop_circle_badge_exclam,
            '登录已失效',
            message,
          ),
          403 => (CupertinoIcons.lock_shield_fill, '无权访问', message),
          404 => (CupertinoIcons.search_circle, '内容不存在', message),
          405 => (
            CupertinoIcons.exclamationmark_triangle_fill,
            '请求不受支持',
            message,
          ),
          408 => (CupertinoIcons.clock_fill, '请求超时', message),
          409 => (
            CupertinoIcons.exclamationmark_triangle_fill,
            '请求冲突',
            message,
          ),
          422 => (CupertinoIcons.doc_text_search, '内容无法处理', message),
          429 => (CupertinoIcons.hourglass, '请求过于频繁', message),
          final int code when code >= 500 => (
            CupertinoIcons.exclamationmark_triangle_fill,
            '服务异常',
            message,
          ),
          _ => (CupertinoIcons.exclamationmark_triangle_fill, '加载失败', message),
        };
      }

      return switch (error.type) {
        DioExceptionType.connectionTimeout => (
          CupertinoIcons.clock_fill,
          '连接超时',
          message,
        ),
        DioExceptionType.sendTimeout => (
          CupertinoIcons.arrow_up_circle_fill,
          '发送超时',
          message,
        ),
        DioExceptionType.receiveTimeout => (
          CupertinoIcons.arrow_down_circle_fill,
          '响应超时',
          message,
        ),
        DioExceptionType.connectionError => (
          CupertinoIcons.wifi_exclamationmark,
          '网络不可用',
          message,
        ),
        DioExceptionType.badCertificate => (
          CupertinoIcons.lock_shield_fill,
          '安全连接失败',
          message,
        ),
        DioExceptionType.cancel => (
          CupertinoIcons.xmark_circle_fill,
          '请求已取消',
          message,
        ),
        DioExceptionType.transformTimeout => (
          CupertinoIcons.clock_fill,
          '数据处理超时',
          message,
        ),
        DioExceptionType.badResponse => (
          CupertinoIcons.exclamationmark_triangle_fill,
          '加载失败',
          message,
        ),
        DioExceptionType.unknown => (
          error.error is FormatException || error.error is TypeError
              ? CupertinoIcons.doc_text_search
              : CupertinoIcons.exclamationmark_triangle_fill,
          error.error is FormatException || error.error is TypeError
              ? '数据异常'
              : '网络异常',
          message,
        ),
      };
    }

    return switch (error) {
      FormatException() ||
      TypeError() => (CupertinoIcons.doc_text_search, '数据异常', ''),
      StateError() => (
        CupertinoIcons.exclamationmark_triangle_fill,
        '状态异常',
        '',
      ),
      _ => (CupertinoIcons.exclamationmark_triangle_fill, '出现问题', ''),
    };
  }

  static String responsePayloadMessage({required DioException error}) {
    final data = error.response?.data;
    if (data is Map) {
      for (final key in const ['message', 'detail', 'error']) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
    }

    final statusMessage = error.response?.statusMessage?.trim();
    if (statusMessage != null && statusMessage.isNotEmpty) {
      return statusMessage;
    }

    return '';
  }
}
