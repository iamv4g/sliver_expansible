// End-to-end verification of the example app on a real device (e.g. macOS):
//
//   flutter test integration_test -d macos
//
// Exercises expand/collapse animation, lazy reveal, pinned headers, and
// state restoration through PageStorage on the actual platform.

import 'package:example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sections expand and collapse with animation', (tester) async {
    await tester.pumpWidget(const SliverExpansionExampleApp());
    await tester.pumpAndSettle();

    expect(find.text('Section A'), findsOneWidget);
    expect(find.text('Item #0'), findsNothing);

    // Expand Section A: items revealed progressively by the animation.
    await tester.tap(find.text('Section A'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final midReveal = find.text('Item #0');
    expect(midReveal, findsOneWidget, reason: 'first item appears mid-animation');
    await tester.pumpAndSettle();
    expect(find.text('Item #3'), findsOneWidget);

    // The arrow rotated half a turn.
    final rotation = tester.widget<RotationTransition>(
      find
          .ancestor(
            of: find.byIcon(Icons.expand_more).first,
            matching: find.byType(RotationTransition),
          )
          .first,
    );
    expect(rotation.turns.value, 0.5);

    // Collapse again: items disappear.
    await tester.tap(find.text('Section A'));
    await tester.pumpAndSettle();
    expect(find.text('Item #0'), findsNothing);
  });

  testWidgets('multiple sections expand independently', (tester) async {
    await tester.pumpWidget(const SliverExpansionExampleApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Section A'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Section B'));
    await tester.pumpAndSettle();

    // Each expanded section shows its own 4 items (8 total).
    expect(find.text('Item #0'), findsNWidgets(2));
    expect(find.text('Item #3'), findsNWidgets(2));

    await tester.tap(find.text('Section A'));
    await tester.pumpAndSettle();
    expect(find.text('Item #0'), findsOneWidget);
  });

  testWidgets('expanded state survives scrolling out of view (PageStorage)',
      (tester) async {
    await tester.pumpWidget(const SliverExpansionExampleApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Section A'));
    await tester.pumpAndSettle();
    expect(find.text('Item #0'), findsOneWidget);

    // Scroll far down and back up.
    final scrollable = find.byType(CustomScrollView);
    await tester.drag(scrollable, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.drag(scrollable, const Offset(0, 2000));
    await tester.pumpAndSettle();

    expect(find.text('Item #0'), findsOneWidget,
        reason: 'Section A stays expanded after scrolling out of view');
  });
}
