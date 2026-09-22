import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/widgets/motion.dart';

void main() {
  testWidgets('entrance skips its delay with reduced motion enabled', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: const Scaffold(
              body: EntranceFadeSlide(
                delay: Duration(seconds: 1),
                child: Text('ready'),
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );
    expect(
      tester.widget<AnimatedSlide>(find.byType(AnimatedSlide)).offset,
      Offset.zero,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('enabling reduced motion cancels a pending entrance delay', (
    tester,
  ) async {
    var reduced = false;
    late StateSetter update;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: const Scaffold(
                body: EntranceFadeSlide(
                  delay: Duration(seconds: 1),
                  child: Text('ready'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      0,
    );

    update(() => reduced = true);
    await tester.pump();
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );

    // Once entered, turning reduced motion off must not replay the entrance.
    update(() => reduced = false);
    await tester.pump();
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      1,
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('disposing an entrance cancels its pending delay', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: EntranceFadeSlide(
            delay: Duration(seconds: 1),
            child: Text('temporary'),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));

    expect(tester.takeException(), isNull);
  });

  testWidgets('motion duration respects the platform reduced-motion setting', (
    tester,
  ) async {
    Duration? duration;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (context) {
            duration = motionDuration(context, MotionDurations.standard);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(duration, Duration.zero);
  });

  testWidgets('progress indicator is static with reduced motion', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var reduced = true;
    late StateSetter update;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: const Scaffold(
                body: MotionProgressIndicator(
                  semanticsLabel: 'در حال بارگذاری',
                ),
              ),
            );
          },
        ),
      ),
    );

    expect(find.byIcon(Icons.hourglass_empty_rounded), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.bySemanticsLabel('در حال بارگذاری'), findsOneWidget);

    update(() => reduced = false);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.hourglass_empty_rounded), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
  });

  testWidgets('hidden motion chrome fades but is not interactive or exposed', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var visible = false;
    var taps = 0;
    late StateSetter update;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return Scaffold(
              body: MotionChrome(
                visible: visible,
                child: TextButton(
                  onPressed: () => taps++,
                  child: const Text('Control'),
                ),
              ),
            );
          },
        ),
      ),
    );

    expect(
      tester
          .widget<IgnorePointer>(
            find.descendant(
              of: find.byType(MotionChrome),
              matching: find.byType(IgnorePointer),
            ),
          )
          .ignoring,
      isTrue,
    );
    expect(
      tester
          .widget<ExcludeFocus>(
            find.descendant(
              of: find.byType(MotionChrome),
              matching: find.byType(ExcludeFocus),
            ),
          )
          .excluding,
      isTrue,
    );
    expect(
      tester
          .widget<ExcludeSemantics>(
            find.descendant(
              of: find.byType(MotionChrome),
              matching: find.byType(ExcludeSemantics),
            ),
          )
          .excluding,
      isTrue,
    );
    expect(find.bySemanticsLabel('Control'), findsNothing);
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).opacity,
      0,
    );

    update(() => visible = true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value,
      greaterThan(0),
    );
    expect(
      tester.widget<FadeTransition>(find.byType(FadeTransition)).opacity.value,
      lessThan(1),
    );
    expect(find.bySemanticsLabel('Control'), findsOneWidget);

    await tester.tap(find.text('Control'));
    expect(taps, 1);

    await tester.pumpWidget(const SizedBox.shrink());
    semantics.dispose();
  });

  testWidgets('animated number reaches a changed target', (tester) async {
    var target = 0.0;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          return MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  AnimatedNumber(
                    value: target,
                    builder: (_, value) => Text(value.toStringAsFixed(0)),
                  ),
                  TextButton(
                    onPressed: () => setState(() => target = 100),
                    child: const Text('change'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.text('change'));
    await tester.pumpAndSettle();

    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('fade and scale can render immediately with reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: const MaterialApp(
          home: Scaffold(
            body: AnimatedFadeScale(visible: true, child: Text('ready')),
          ),
        ),
      ),
    );

    expect(find.text('ready'), findsOneWidget);
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
  });
}
