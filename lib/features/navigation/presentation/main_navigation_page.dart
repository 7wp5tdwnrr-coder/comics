import 'package:comics/features/discovery/presentation/home_page.dart';
import 'package:comics/features/library/data/library_database.dart';
import 'package:comics/features/library/presentation/comic_library_page.dart';
import 'package:comics/features/ranking/presentation/comic_ranking_period.dart';
import 'package:comics/features/ranking/presentation/comic_ranking_page.dart';
import 'package:comics/features/search/presentation/search_category_page.dart';
import 'package:comics/features/search/presentation/search_history_page.dart';
import 'package:comics/features/search/presentation/search_results_page.dart';
import 'package:comics/shared/presentation/hooks/glass_large_title_hook.dart';
import 'package:comics/shared/presentation/widgets/pane_grid.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class MainNavigationPage extends HookConsumerWidget {
  const MainNavigationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = useState(0);
    final lastContentIndex = useState(0);
    final rankingPeriod = useState(ComicRankingPeriod.day);
    final rankingScrollResetToken = useState(0);
    final searchController = useTextEditingController();
    final searchTitleController = useGlassLargeTitleController();
    final usesSideBar = GlassVerticalBar.maybeOf(context) != null;
    return Stack(
      children: [
        switch (selectedIndex.value) {
          0 => HomePage(
            onRankingPeriodSelected: (period) {
              rankingScrollResetToken.value++;
              rankingPeriod.value = period;
              selectedIndex.value = 1;
              lastContentIndex.value = 1;
            },
          ),
          1 => ComicRankingPage(
            initialPeriod: rankingPeriod.value,
            scrollResetToken: rankingScrollResetToken.value,
            onPeriodChanged: (period) {
              rankingPeriod.value = period;
              selectedIndex.value = 1;
              lastContentIndex.value = 1;
            },
          ),
          2 => const ComicLibraryPage(),
          4 => SearchCategoryPage(
            titleController: searchTitleController,
            onDismiss: () {
              FocusManager.instance.primaryFocus?.unfocus();
              selectedIndex.value = lastContentIndex.value;
            },
          ),
          5 => SearchHistoryPage(
            titleController: searchTitleController,
            onDismiss: () {
              FocusManager.instance.primaryFocus?.unfocus();
              selectedIndex.value = lastContentIndex.value;
            },
          ),
          _ => const SizedBox.shrink(),
        },
        if (ModalRoute.of(context)?.impliesAppBarDismissal != true)
          Positioned(
            top: usesSideBar ? 0 : null,
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              left: !usesSideBar,
              right: !usesSideBar,
              bottom: !usesSideBar,
              child: LayoutBuilder(
                builder: (context, constraints) => GlassTabBar.searchable(
                  selectedIndex: lastContentIndex.value,
                  isSearchActive:
                      selectedIndex.value == 4 || selectedIndex.value == 5,
                  onTabSelected: (value) {
                    selectedIndex.value = value;
                    lastContentIndex.value = value;
                  },
                  searchConfig: GlassSearchBarConfig(
                    controller: searchController,
                    hintText: '搜索漫画',
                    autoFocusOnExpand: false,
                    showsCancelButton: true,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (value) {
                      final query = value.trim();
                      if (query.isEmpty) {
                        return;
                      }
                      ref
                          .read(libraryDatabaseProvider)
                          .recordSearch(query: query);
                      searchController.clear();
                      FocusManager.instance.primaryFocus?.unfocus();
                      Navigator.of(context).push(
                        CupertinoPageRoute(
                          builder: (routeContext) =>
                              SearchResultsPage(query: query),
                        ),
                      );
                    },
                    onSearchToggle: (active) {
                      if (active) {
                        if (selectedIndex.value < 3) {
                          lastContentIndex.value = selectedIndex.value;
                        }
                        selectedIndex.value = 4;
                      } else {
                        selectedIndex.value = lastContentIndex.value;
                      }
                    },
                    onSearchFocusChanged: (focused) {
                      if (selectedIndex.value == 4 ||
                          selectedIndex.value == 5) {
                        selectedIndex.value = focused ? 5 : 4;
                      }
                    },
                  ),
                  barHeight: 64,
                  searchBarHeight: 52,
                  verticalPadding: 12,
                  horizontalPadding: PaneGrid.gutter(
                    safeWidth: constraints.maxWidth,
                  ),
                  indicatorColor: CupertinoTheme.of(
                    context,
                  ).primaryColor.withValues(alpha: .18),
                  interactionGlowColor: CupertinoTheme.of(context).primaryColor,
                  selectedIconColor: CupertinoColors.label.resolveFrom(context),
                  unselectedIconColor: CupertinoColors.label.resolveFrom(
                    context,
                  ),
                  tabs: [
                    GlassTab(
                      icon: const Icon(CupertinoIcons.house),
                      activeIcon: const Icon(CupertinoIcons.house_fill),
                      label: '首页',
                      glowColor: CupertinoTheme.of(context).primaryColor,
                    ),
                    GlassTab(
                      icon: const Icon(CupertinoIcons.chart_bar),
                      activeIcon: const Icon(CupertinoIcons.chart_bar_fill),
                      label: '排行',
                      glowColor: CupertinoTheme.of(context).primaryColor,
                    ),
                    GlassTab(
                      icon: const Icon(CupertinoIcons.book),
                      activeIcon: const Icon(CupertinoIcons.book_fill),
                      label: '书架',
                      glowColor: CupertinoTheme.of(context).primaryColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
