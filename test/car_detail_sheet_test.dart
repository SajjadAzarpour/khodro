import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/widgets/car_detail_sheet.dart';

/// Renders the whole sheet without going through showModalBottomSheet, so the
/// test drives the widget tree directly. The price/intro sections crawl the
/// network in initState; in the test environment those futures simply fail
/// and the sections fall back to their offline states.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final car = Car.fromJson({
    'id': 'Iran_Khodro_Tara',
    'name': 'ایران‌خودرو تارا',
    'brand': 'Iran Khodro',
    'brandRaw': 'ایران‌خودرو',
    'body': 'sedan',
    'bodyRaw': 'سدان خانوادگی کلاس C',
    'market': 'domestic',
    'statusRaw': 'تولید و عرضه داخلی',
    'fuel': 'petrol',
    'description': 'تارا سدان خانوادگی ایران‌خودرو با فضای کابین مناسب است.',
    'note': 'تجهیزات بین تیپ‌ها متفاوت است.',
    'sources': ['https://car.ir/prices'],
    'image': null,
  });

  testWidgets('detail sheet leads with the buy decision blocks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: CarDetailSheet(car: car)),
      ),
    );
    // Let the DraggableScrollableSheet and section state settle one frame
    // each without waiting on the (failing) network futures.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);

    // The sheet opens at 82% height: the buy summary must already be visible
    // near the top, while the spec table sits far below the fold.
    final summary = find.text('جمع‌بندی خرید');
    final suits = find.text('مناسب چه کسی است؟');
    expect(find.text(car.name), findsOneWidget);
    expect(find.text(car.brandRawFaName), findsOneWidget);
    expect(find.text(car.market.label), findsOneWidget);
    expect(find.text(car.fuel.label), findsOneWidget);
    expect(summary, findsOneWidget);
    expect(find.text('مشخصات'), findsNothing);
    // Summary above the suits block in the on-screen order.
    expect(
      tester.getTopLeft(summary).dy,
      lessThan(tester.getTopLeft(suits).dy),
    );

    // Once the sheet has moved, the image remains in the Hero but gains a
    // bounded scale so its parallax translation cannot expose a blank edge.
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(120);
    await tester.pump();
    final hero = find.byType(Hero).first;
    final transforms = tester
        .widgetList<Transform>(
          find.descendant(of: hero, matching: find.byType(Transform)),
        )
        .toList();
    expect(transforms, hasLength(2));
    expect(transforms.first.transform.getMaxScaleOnAxis(), greaterThan(1));

    // Scroll the sheet content until the spec table appears — it must be
    // reachable after the decision blocks and price, never above them.
    await tester.scrollUntilVisible(
      find.text('مشخصات'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('مشخصات'), findsOneWidget);
  });

  testWidgets('detail hero disables parallax when motion is reduced', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: Scaffold(body: CarDetailSheet(car: car)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(120);
    await tester.pump();

    final hero = find.byType(Hero).first;
    final transforms = tester
        .widgetList<Transform>(
          find.descendant(of: hero, matching: find.byType(Transform)),
        )
        .toList();
    expect(transforms, hasLength(2));
    expect(transforms.first.transform.getMaxScaleOnAxis(), closeTo(1, 0.0001));
  });

  testWidgets('modal detail opens immediately and animates in smoothly', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => CarDetailSheet.show(context, car),
                child: const Text('open details'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open details'));
    await tester.pump();

    final sheet = find.byType(CarDetailSheet);
    expect(sheet, findsOneWidget);
    expect(find.text('جمع‌بندی خرید'), findsOneWidget);
    final startY = tester.getTopLeft(sheet).dy;

    await tester.pump(const Duration(milliseconds: 130));
    final halfwayY = tester.getTopLeft(sheet).dy;
    await tester.pump(const Duration(milliseconds: 140));
    final settledY = tester.getTopLeft(sheet).dy;

    expect(startY, greaterThan(halfwayY));
    expect(halfwayY, greaterThan(settledY));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });
}
