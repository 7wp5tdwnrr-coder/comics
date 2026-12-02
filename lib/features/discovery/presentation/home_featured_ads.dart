import 'package:cached_network_image/cached_network_image.dart';
import 'package:comics/copy_manga/copy_manga_dto.dart';
import 'package:comics/features/comic/presentation/comic_author_names.dart';
import 'package:comics/features/comic/presentation/comic_detail_page.dart';
import 'package:comics/shared/presentation/widgets/cached_image_feedback.dart';
import 'package:comics/shared/presentation/widgets/pane_grid.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

class HomeFeaturedAds extends HookWidget {
  const HomeFeaturedAds({
    required this.comics,
    this.portrait = false,
    super.key,
  });

  final List<HomeComicDto> comics;
  final bool portrait;

  @override
  Widget build(BuildContext context) {
    final pageController = usePageController();
    final selectedIndex = useState(0);
    final heroTags = useMemoized(
      () => List.generate(comics.length, (index) => Object()),
      [comics],
    );
    final height = portrait ? 288.0 : MediaQuery.sizeOf(context).height * .56;
    final captionInsets = portrait
        ? const EdgeInsets.symmetric(horizontal: PaneGrid.columnSpacing)
        : PaneGrid.insets(context, width: MediaQuery.sizeOf(context).width);

    if (comics.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverToBoxAdapter(
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: portrait ? 192 : double.infinity,
          height: height,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(portrait ? 26 : 0),
            child: Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  key: const PageStorageKey('home-featured-ads'),
                  controller: pageController,
                  itemCount: comics.length,
                  onPageChanged: (index) => selectedIndex.value = index,
                  itemBuilder: (context, index) {
                    final comic = comics[index];
                    final comicName = comic.name;
                    final comicId = comic.pathWord;
                    final authors = comicAuthorNames(authors: comic.authors);

                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: comicId.isEmpty
                          ? null
                          : () {
                              Navigator.of(context).push(
                                CupertinoPageRoute(
                                  builder: (_) => ComicDetailPage(
                                    heroTag: heroTags[index],
                                    comicId: comicId,
                                    cover: comic.cover,
                                  ),
                                ),
                              );
                            },
                      child: Hero(
                        tag: heroTags[index],
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CachedNetworkImage(
                              imageUrl: comic.cover,
                              fit: BoxFit.cover,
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
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 48,
                              child: Padding(
                                padding: captionInsets,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      '编辑精选',
                                      style: TextStyle(
                                        color: Color.fromARGB(
                                          255,
                                          255,
                                          255,
                                          255,
                                        ),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                    if (comicName.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        comicName,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color.fromARGB(
                                            255,
                                            255,
                                            255,
                                            255,
                                          ),
                                          fontSize: 30,
                                          fontWeight: FontWeight.w800,
                                          height: 1.08,
                                        ),
                                      ),
                                    ],
                                    if (authors.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        authors,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color.fromARGB(
                                            255,
                                            255,
                                            255,
                                            255,
                                          ),
                                          fontSize: 15,
                                          fontWeight: FontWeight.w500,
                                          height: 1.3,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (comics.length > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 20,
                    child: Padding(
                      padding: captionInsets,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            for (var index = 0; index < comics.length; index++)
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOutCubic,
                                width: selectedIndex.value == index ? 24 : 8,
                                height: 8,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: selectedIndex.value == index
                                      ? CupertinoColors.white
                                      : const Color(0x73FFFFFF),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
