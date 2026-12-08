// Tests verifying that SliverExpansible / SliverExpansionTile behave and
// animate like their box-based counterparts (Expansible / ExpansionTile),
// while keeping the lazy nature of slivers.

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sliver_expansion/sliver_expansion.dart';

const Key _markerKey = Key('after-tile-marker');

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Pumps a [SliverExpansionTile] (eager or builder mode) followed by a marker
/// sliver whose vertical position tracks the revealed extent of the tile.
Widget _sliverTileHarness({
  Widget? tile,
  List<Widget> children = const <Widget>[],
  IndexedWidgetBuilder? itemBuilder,
  int? itemCount,
  ThemeData? theme,
}) {
  final Widget effectiveTile = tile ??
      (itemBuilder != null
          ? SliverExpansionTile.builder(
              title: const Text('Tile'),
              itemBuilder: itemBuilder,
              itemCount: itemCount!,
            )
          : SliverExpansionTile(
              title: const Text('Tile'),
              children: children,
            ));

  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: CustomScrollView(
        slivers: [
          effectiveTile,
          const SliverToBoxAdapter(
            child: SizedBox(key: _markerKey, height: 10),
          ),
        ],
      ),
    ),
  );
}

double _markerDy(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(_markerKey)).dy;

/// One-shot sliver that can request a scroll offset correction on demand.
class _CorrectionSliver extends LeafRenderObjectWidget {
  const _CorrectionSliver({required this.handle});

  final _CorrectionHandle handle;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCorrectionSliver(handle);
  }
}

class _CorrectionHandle {
  bool correctionPending = false;
  _RenderCorrectionSliver? renderObject;

  void requestCorrection() {
    correctionPending = true;
    renderObject!.markNeedsLayout();
  }
}

class _RenderCorrectionSliver extends RenderSliver {
  _RenderCorrectionSliver(this.handle) {
    handle.renderObject = this;
  }

  static const double extent = 400;
  static const double correction = 100;

  final _CorrectionHandle handle;

  @override
  void performLayout() {
    if (handle.correctionPending) {
      handle.correctionPending = false;
      geometry = const SliverGeometry(scrollOffsetCorrection: correction);
      return;
    }
    final paintExtent = calculatePaintOffset(constraints, from: 0, to: extent);
    final cacheExtent = calculateCacheOffset(constraints, from: 0, to: extent);
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: paintExtent,
      maxPaintExtent: extent,
      cacheExtent: cacheExtent,
    );
  }
}

void main() {
  // ---------------------------------------------------------------------------
  // Animation parity with ExpansionTile
  // ---------------------------------------------------------------------------

  testWidgets(
    'eager children reveal matches ExpansionTile frame by frame',
    (tester) async {
      const childHeight = 300.0;
      final child = SizedBox(height: childHeight, width: double.infinity);

      // Reference: the real ExpansionTile.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: ExpansionTile(
                title: const Text('Tile'),
                children: [child],
              ),
            ),
          ),
        ),
      );
      final referenceCollapsed =
          tester.getSize(find.byType(ExpansionTile)).height;

      final referenceRevealed = <double>[];
      await tester.tap(find.text('Tile'));
      await tester.pump(); // Start the animation ticker.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        referenceRevealed.add(
          tester.getSize(find.byType(ExpansionTile)).height -
              referenceCollapsed,
        );
      }
      await tester.pumpAndSettle();

      // Subject: SliverExpansionTile with the same eager children.
      await tester.pumpWidget(_sliverTileHarness(children: [child]));
      final sliverCollapsed = _markerDy(tester);

      final sliverRevealed = <double>[];
      await tester.tap(find.text('Tile'));
      await tester.pump(); // Start the animation ticker.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        sliverRevealed.add(_markerDy(tester) - sliverCollapsed);
      }

      for (var i = 0; i < 4; i++) {
        expect(
          sliverRevealed[i],
          moreOrLessEquals(referenceRevealed[i], epsilon: 1.0),
          reason: 'revealed extent at ${(i + 1) * 50}ms should match '
              'ExpansionTile (${referenceRevealed[i]})',
        );
      }
      await tester.pumpAndSettle();
      expect(
        _markerDy(tester) - sliverCollapsed,
        moreOrLessEquals(childHeight, epsilon: 1.0),
      );
    },
  );

  testWidgets(
    'lazy builder mode animates identically to eager children mode',
    (tester) async {
      const itemHeight = 60.0;
      const itemCount = 5;

      Future<List<double>> measure(Widget harness) async {
        await tester.pumpWidget(harness);
        final collapsed = _markerDy(tester);
        final revealed = <double>[];
        await tester.tap(find.text('Tile'));
        await tester.pump(); // Start the animation ticker.
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          revealed.add(_markerDy(tester) - collapsed);
        }
        await tester.pumpAndSettle();
        revealed.add(_markerDy(tester) - collapsed);
        return revealed;
      }

      final eager = await measure(
        _sliverTileHarness(
          children: [
            for (var i = 0; i < itemCount; i++)
              const SizedBox(height: itemHeight, width: double.infinity),
          ],
        ),
      );

      // Reset the tree so the second tile starts collapsed.
      await tester.pumpWidget(const SizedBox());

      final lazy = await measure(
        _sliverTileHarness(
          itemCount: itemCount,
          itemBuilder: (context, index) =>
              const SizedBox(height: itemHeight, width: double.infinity),
        ),
      );

      for (var i = 0; i < eager.length; i++) {
        expect(
          lazy[i],
          moreOrLessEquals(eager[i], epsilon: 1.0),
          reason: 'lazy reveal at sample $i should match eager (${eager[i]})',
        );
      }
      expect(lazy.last, moreOrLessEquals(itemHeight * itemCount, epsilon: 1.0));
    },
  );

  testWidgets('expansion arrow rotates 0 -> 0.5 turns like ExpansionTile',
      (tester) async {
    await tester.pumpWidget(
      _sliverTileHarness(children: const [SizedBox(height: 100)]),
    );

    RotationTransition rotation() => tester.widget<RotationTransition>(
          find.ancestor(
            of: find.byIcon(Icons.expand_more),
            matching: find.byType(RotationTransition),
          ),
        );

    expect(rotation().turns.value, 0.0);

    await tester.tap(find.text('Tile'));
    await tester.pump(); // Start the animation ticker.
    await tester.pump(const Duration(milliseconds: 100));
    // Same tween as ExpansionTile: halfTween chained with easeIn on the raw
    // (linear) controller value.
    final expectedMid = 0.5 * Curves.easeIn.transform(0.5);
    expect(rotation().turns.value, moreOrLessEquals(expectedMid, epsilon: 0.01));

    await tester.pumpAndSettle();
    expect(rotation().turns.value, 0.5);

    await tester.tap(find.text('Tile'));
    await tester.pumpAndSettle();
    expect(rotation().turns.value, 0.0);
  });

  testWidgets('M3 icon color animates collapsed -> expanded defaults',
      (tester) async {
    final theme = ThemeData(useMaterial3: true);
    await tester.pumpWidget(
      _sliverTileHarness(
        theme: theme,
        children: const [SizedBox(height: 100)],
      ),
    );

    Color iconColor() => IconTheme.of(
          tester.element(find.byIcon(Icons.expand_more)),
        ).color!;

    expect(iconColor(), theme.colorScheme.onSurfaceVariant);

    await tester.tap(find.text('Tile'));
    await tester.pumpAndSettle();
    expect(iconColor(), theme.colorScheme.primary);
  });

  // ---------------------------------------------------------------------------
  // Behavioral parity
  // ---------------------------------------------------------------------------

  testWidgets('onExpansionChanged fires at the start of the transition',
      (tester) async {
    final log = <bool>[];
    await tester.pumpWidget(
      _sliverTileHarness(
        tile: SliverExpansionTile(
          title: const Text('Tile'),
          onExpansionChanged: log.add,
          children: const [SizedBox(height: 100)],
        ),
      ),
    );

    await tester.tap(find.text('Tile'));
    await tester.pump();
    expect(log, [true], reason: 'fires before the animation completes');

    await tester.pumpAndSettle();
    await tester.tap(find.text('Tile'));
    await tester.pump();
    expect(log, [true, false]);
    await tester.pumpAndSettle();
  });

  testWidgets('enabled=false ignores taps but controller still toggles',
      (tester) async {
    final controller = SliverExpansibleController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _sliverTileHarness(
        tile: SliverExpansionTile(
          title: const Text('Tile'),
          controller: controller,
          enabled: false,
          children: const [SizedBox(height: 100)],
        ),
      ),
    );
    final collapsed = _markerDy(tester);

    await tester.tap(find.text('Tile'));
    await tester.pumpAndSettle();
    expect(controller.isExpanded, isFalse);
    expect(_markerDy(tester), collapsed);

    controller.expand();
    await tester.pumpAndSettle();
    expect(_markerDy(tester), moreOrLessEquals(collapsed + 100, epsilon: 1.0));
  });

  testWidgets('controlAffinity.leading places the arrow before the title',
      (tester) async {
    await tester.pumpWidget(
      _sliverTileHarness(
        tile: SliverExpansionTile(
          title: const Text('Tile'),
          controlAffinity: ListTileControlAffinity.leading,
          children: const [SizedBox(height: 100)],
        ),
      ),
    );

    final iconDx = tester.getCenter(find.byIcon(Icons.expand_more)).dx;
    final titleDx = tester.getCenter(find.text('Tile')).dx;
    expect(iconDx, lessThan(titleDx));
  });

  testWidgets('ExpansionTileTheme expansionAnimationStyle is honored',
      (tester) async {
    const total = 200.0;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          expansionTileTheme: ExpansionTileThemeData(
            expansionAnimationStyle: AnimationStyle(
              duration: const Duration(milliseconds: 400),
              curve: Curves.linear,
            ),
          ),
        ),
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              const SliverExpansionTile(
                title: Text('Tile'),
                children: [SizedBox(height: total, width: double.infinity)],
              ),
              const SliverToBoxAdapter(
                child: SizedBox(key: _markerKey, height: 10),
              ),
            ],
          ),
        ),
      ),
    );
    final collapsed = _markerDy(tester);

    await tester.tap(find.text('Tile'));
    await tester.pump(); // Start the animation ticker.
    await tester.pump(const Duration(milliseconds: 200));
    // Halfway through the themed 400ms linear animation.
    expect(
      _markerDy(tester) - collapsed,
      moreOrLessEquals(total / 2, epsilon: 1.0),
    );

    await tester.pumpAndSettle();
    expect(_markerDy(tester) - collapsed, moreOrLessEquals(total, epsilon: 1));
  });

  // ---------------------------------------------------------------------------
  // Resource management
  // ---------------------------------------------------------------------------

  testWidgets('rebuilds do not leak CurvedAnimation instances',
      (tester) async {
    final created = <Object>{};
    final disposed = <Object>{};
    void onEvent(ObjectEvent event) {
      if (event.object is CurvedAnimation) {
        switch (event) {
          case ObjectCreated():
            created.add(event.object);
          case ObjectDisposed():
            disposed.add(event.object);
        }
      }
    }

    FlutterMemoryAllocations.instance.addListener(onEvent);
    addTearDown(() => FlutterMemoryAllocations.instance.removeListener(onEvent));

    EdgeInsets padding = EdgeInsets.zero;
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return CustomScrollView(
                slivers: [
                  SliverExpansionTile(
                    title: const Text('Tile'),
                    tilePadding: padding,
                    children: const [SizedBox(height: 100)],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );

    // Force many rebuilds of the tile (each one rebuilds the body) and a few
    // expand/collapse cycles.
    for (var i = 1; i <= 20; i++) {
      rebuild(() => padding = EdgeInsets.symmetric(horizontal: i.toDouble()));
      await tester.pump();
    }
    await tester.tap(find.text('Tile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tile'));
    await tester.pumpAndSettle();

    // Tear the tree down; every animation created along the way must have
    // been disposed.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    final leaked = created.difference(disposed);
    expect(leaked, isEmpty, reason: '${leaked.length} CurvedAnimation leaked');
  });

  // ---------------------------------------------------------------------------
  // Sliver-specific correctness
  // ---------------------------------------------------------------------------

  testWidgets(
    'scroll offset correction from a lazy body is propagated mid-animation',
    (tester) async {
      final handle = _CorrectionHandle();
      final controller = SliverExpansibleController();
      addTearDown(controller.dispose);
      final scrollController = ScrollController();
      addTearDown(scrollController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomScrollView(
              controller: scrollController,
              slivers: [
                SliverExpansible(
                  controller: controller,
                  sliverHeaderBuilder: (context, animation) =>
                      const SliverToBoxAdapter(child: SizedBox(height: 56)),
                  sliverBodyBuilder: (context, animation) =>
                      _CorrectionSliver(handle: handle),
                ),
              ],
            ),
          ),
        ),
      );

      controller.expand();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Mid-animation, the body requests a +100 scroll offset correction.
      handle.requestCorrection();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        scrollController.offset,
        _RenderCorrectionSliver.correction,
        reason: 'the viewport must apply the correction requested by the body',
      );

      // Also after the animation completes (geometry pass-through). The
      // overscrolled position settles back to 0 first because the content is
      // shorter than the viewport.
      await tester.pumpAndSettle();
      final settledOffset = scrollController.offset;
      handle.requestCorrection();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(
        scrollController.offset,
        settledOffset + _RenderCorrectionSliver.correction,
      );
    },
  );

  testWidgets('fully expanded geometry passes through the child geometry',
      (tester) async {
    final controller = SliverExpansibleController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverExpansible(
                controller: controller,
                sliverHeaderBuilder: (context, animation) =>
                    const SliverToBoxAdapter(child: SizedBox(height: 56)),
                sliverBodyBuilder: (context, animation) => SliverFixedExtentList(
                  itemExtent: 100,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => Text('Item $index'),
                    childCount: 3,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    controller.expand();
    await tester.pumpAndSettle();

    final list = tester.renderObject<RenderSliver>(
      find.byType(SliverFixedExtentList),
    );
    final body = list.parent! as RenderSliver;
    expect(body.geometry!.scrollExtent, 300);
    expect(body.geometry!.maxPaintExtent, list.geometry!.maxPaintExtent);
    expect(body.geometry!.hasVisualOverflow, list.geometry!.hasVisualOverflow);
  });
}
