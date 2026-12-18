import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aegis/components.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const double kHeight = 70;
  const double kWidth = 300;
  const double kMax = kWidth - kHeight; // 230

  Widget buildButton({
    VoidCallback? onConfirmation,
    VoidCallback? onTapDown,
    VoidCallback? onTapUp,
    bool stickToEnd = false,
    double innerPadding = 5,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SkSliderButton(
            width: kWidth,
            height: kHeight,
            innerPadding: innerPadding,
            onConfirmation: onConfirmation ?? () {},
            onTapDown: onTapDown,
            onTapUp: onTapUp,
            stickToEnd: stickToEnd,
          ),
        ),
      ),
    );
  }

  /// The progress bar is the first [Positioned] (left: 0); the thumb is
  /// the second. The thumb's left offset includes innerPadding.
  ({Positioned progress, Positioned thumb}) layers(WidgetTester tester) {
    final positions = tester.widgetList<Positioned>(find.byType(Positioned));
    expect(positions.length, 2);
    final list = positions.toList();
    return (progress: list[0], thumb: list[1]);
  }

  double thumbLeft(WidgetTester tester, {double innerPadding = 5}) {
    return layers(tester).thumb.left! - innerPadding;
  }

  double progressHeight(WidgetTester tester) {
    final container = layers(tester).progress.child as Container;
    return container.constraints!.minHeight;
  }

  Future<TestGesture> startDrag(WidgetTester tester) async {
    final center = tester.getCenter(find.text('Slide to confirm'));
    return tester.startGesture(center);
  }

  /// Drags in small steps until the thumb reaches [target] (or [maxSteps]).
  Future<void> dragTo(
    WidgetTester tester,
    TestGesture gesture,
    double target, {
    int maxSteps = 60,
  }) async {
    for (var i = 0; i < maxSteps && thumbLeft(tester) < target; i++) {
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump();
    }
  }

  group('SkSliderButton', () {
    testWidgets('drag past end confirms once', (tester) async {
      int confirmed = 0;
      await tester.pumpWidget(buildButton(onConfirmation: () => confirmed++));

      final gesture = await startDrag(tester);
      await dragTo(tester, gesture, kMax);
      await gesture.moveBy(const Offset(50, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(confirmed, 1);
    });

    testWidgets('drag stopping exactly at end confirms', (tester) async {
      int confirmed = 0;
      await tester.pumpWidget(buildButton(onConfirmation: () => confirmed++));

      final gesture = await startDrag(tester);
      await dragTo(tester, gesture, kMax);
      await gesture.up();
      await tester.pump();

      expect(confirmed, 1);
    });

    testWidgets('partial drag returns to start', (tester) async {
      int confirmed = 0;
      await tester.pumpWidget(buildButton(onConfirmation: () => confirmed++));

      final gesture = await startDrag(tester);
      await dragTo(tester, gesture, 100);
      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(confirmed, 0);
      expect(thumbLeft(tester), 0);
    });

    testWidgets('stickToEnd keeps thumb at end', (tester) async {
      await tester.pumpWidget(buildButton(stickToEnd: true));

      final gesture = await startDrag(tester);
      await dragTo(tester, gesture, kMax);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(thumbLeft(tester), kMax);
    });

    testWidgets('onTapDown and onTapUp fire', (tester) async {
      bool tapDown = false;
      bool tapUp = false;
      await tester.pumpWidget(buildButton(
        onTapDown: () => tapDown = true,
        onTapUp: () => tapUp = true,
      ));

      final gesture = await startDrag(tester);
      await gesture.moveBy(const Offset(5, 0));
      await gesture.up();
      await tester.pump();

      expect(tapDown, true);
      expect(tapUp, true);
    });

    testWidgets('pan cancel resets position', (tester) async {
      await tester.pumpWidget(buildButton());

      final gesture = await startDrag(tester);
      await dragTo(tester, gesture, 120);
      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(thumbLeft(tester), 0);
    });
  });

  group('progress is independent of innerPadding', () {
    testWidgets('progress height stays at button height', (tester) async {
      for (final padding in <double>[0, 5, 10]) {
        await tester.pumpWidget(buildButton(innerPadding: padding));
        expect(progressHeight(tester), kHeight,
            reason: 'innerPadding=$padding');
      }
    });

    testWidgets('progress width at same position ignores padding',
        (tester) async {
      // At rest: position 0, thumbSize = kHeight - 2*p
      // width = p + 0 + thumbSize = kHeight - p
      // For p=5 -> 65, p=10 -> 60: only the p offset at the right edge
      // changes, never the (position + height) right edge of the bar:
      // right edge = width = position + kHeight - p ... measured here
      // we assert the bar's right edge minus the thumb's right edge is 0
      // for all paddings, and that height never shrinks.
      for (final padding in <double>[0, 5, 10]) {
        await tester.pumpWidget(buildButton(innerPadding: padding));
        final l = layers(tester);
        final barContainer = l.progress.child as Container;

        final barRight = barContainer.constraints!.minWidth;
        expect(l.thumb.left, isNotNull);
        final thumbRight = l.thumb.left! + (kHeight - 2 * padding);

        expect(barRight, thumbRight,
            reason: 'padding=$padding bar ends exactly at thumb right edge');
        expect(progressHeight(tester), kHeight,
            reason: 'padding=$padding bar is full height');
      }
    });

    testWidgets('thumb inset follows innerPadding, travel does not',
        (tester) async {
      await tester.pumpWidget(buildButton(innerPadding: 10, stickToEnd: true));

      final gesture = await startDrag(tester);
      await dragTo(tester, gesture, kMax);
      await gesture.up();
      await tester.pumpAndSettle();

      final l = layers(tester);
      // At end: thumb should sit at left = padding + max, right edge flush
      // with button right edge minus padding.
      expect(l.thumb.left, 10 + kMax);
      expect(l.thumb.left, isNotNull);
      expect(l.thumb.left! + (kHeight - 2 * 10), kWidth - 10);
      expect(thumbLeft(tester, innerPadding: 10), kMax);
      expect(progressHeight(tester), kHeight);
    });
  });
}
