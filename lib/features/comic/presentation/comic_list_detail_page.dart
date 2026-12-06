import 'package:duo_kit/duo_kit.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'comic_detail_page.dart';

typedef ComicSelection = ({String comicId, String cover, Object heroTag});

abstract class ComicListDetailPage extends HookConsumerWidget {
  const ComicListDetailPage({super.key});

  Widget buildList(
    BuildContext context,
    WidgetRef ref,
    ValueChanged<ComicSelection> select,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FoldListDetailView<ComicSelection>(
      listBuilder: (context, select) => HookConsumer(
        builder: (context, ref, _) => buildList(context, ref, select),
      ),
      detailBuilder: (context, comic) => HeroMode(
        enabled: false,
        child: ComicDetailPage(
          key: ValueKey(comic.comicId),
          comicId: comic.comicId,
          cover: comic.cover,
          heroTag: comic.heroTag,
        ),
      ),
    );
  }
}

class FoldListDetailView<T extends Object> extends HookWidget {
  const FoldListDetailView({
    required this.listBuilder,
    required this.detailBuilder,
    super.key,
  });

  final Widget Function(BuildContext, ValueChanged<T>) listBuilder;
  final Widget Function(BuildContext, T) detailBuilder;

  @override
  Widget build(BuildContext context) {
    final selected = useState<T?>(null);
    final history = useRef<LocalHistoryEntry?>(null);
    useEffect(() {
      return () {
        final entry = history.value;
        history.value = null;
        entry?.remove();
      };
    }, const []);

    void select(T value) {
      if (history.value == null) {
        final entry = LocalHistoryEntry(
          onRemove: () {
            if (history.value == null) return;
            history.value = null;
            selected.value = null;
          },
        );
        history.value = entry;
        ModalRoute.of(context)!.addLocalHistoryEntry(entry);
      }
      selected.value = value;
    }

    return FoldSplitView(
      first: Builder(builder: (context) => listBuilder(context, select)),
      second: Builder(
        builder: (context) => switch (selected.value) {
          final comic? => detailBuilder(context, comic),
          null => const CupertinoPageScaffold(
            child: Center(child: Text('选择漫画查看详情')),
          ),
        },
      ),
      unfoldedBuilder: (context, first, second) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 720) {
            final rtl = Directionality.of(context) == TextDirection.rtl;
            return Row(
              children: [
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: rtl,
                    removeRight: !rtl,
                    child: first,
                  ),
                ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeLeft: !rtl,
                    removeRight: rtl,
                    child: second,
                  ),
                ),
              ],
            );
          }
          return IndexedStack(
            sizing: StackFit.expand,
            index: selected.value == null ? 0 : 1,
            children: [
              first,
              CompactDetailBackGesture(
                onBack: () => history.value?.remove(),
                child: second,
              ),
            ],
          );
        },
      ),
    );
  }
}

class CompactDetailBackGesture extends StatelessWidget {
  const CompactDetailBackGesture({
    required this.onBack,
    required this.child,
    super.key,
  });

  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, constraints) => RawGestureDetector(
        gestures: {
          DetailEdgeDrag: GestureRecognizerFactoryWithHandlers<DetailEdgeDrag>(
            DetailEdgeDrag.new,
            (drag) {
              var distance = 0.0;
              final sign = rtl ? -1.0 : 1.0;
              drag.startsAtEdge = (x) =>
                  (rtl ? constraints.maxWidth - x : x) <= 24;
              drag.onStart = (_) => distance = 0;
              drag.onUpdate = (details) => distance += details.delta.dx * sign;
              drag.onEnd = (details) {
                if (distance > constraints.maxWidth / 3 ||
                    (details.primaryVelocity ?? 0) * sign > 700) {
                  onBack();
                }
              };
            },
          ),
        },
        child: child,
      ),
    );
  }
}

class DetailEdgeDrag extends HorizontalDragGestureRecognizer {
  late bool Function(double x) startsAtEdge;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      startsAtEdge(event.localPosition.dx) && super.isPointerAllowed(event);
}
