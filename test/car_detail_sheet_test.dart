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

  testWidgets('detail sheet leads with the buy decision blocks', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CarDetailSheet(car: car),
      ),
    ));
    // Let the DraggableScrollableSheet and section state settle one frame
    // each without waiting on the (failing) network futures.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(tester.takeException(), isNull);

    // The sheet opens at 82% height: the buy summary must already be visible
    // near the top, while the spec table sits far below the fold.
    final summary = find.text('جمع‌بندی خرید');
    final suits = find.text('مناسب چه کسی است؟');
    expect(summary, findsOneWidget);
    expect(find.text('مشخصات'), findsNothing);
    // Summary above the suits block in the on-screen order.
    expect(
      tester.getTopLeft(summary).dy,
      lessThan(tester.getTopLeft(suits).dy),
    );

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
}
