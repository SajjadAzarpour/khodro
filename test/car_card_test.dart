import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/widgets/car_grid.dart';

Car _testCar() => Car.fromJson(
  jsonDecode('''
{
  "id": "Peugeot_207i",
  "name": "پژو ۲۰۷",
  "brand": "Peugeot",
  "brandRaw": "پژو",
  "body": "hatchback",
  "bodyRaw": "هاچ‌بک شهری",
  "market": "domestic",
  "statusRaw": "",
  "fuel": "petrol",
  "description": "",
  "note": "",
  "sources": [],
  "image": "assets/images/cars_webp/Peugeot_207i.webp"
}
''')
      as Map<String, dynamic>,
);

Car _longLabelHybrid() => Car.fromJson({
  'id': 'Long_Label_Hybrid',
  'name': 'ایران‌خودرو ری‌را نسخهٔ هیبریدی ویژهٔ سفر خانوادگی',
  'brand': 'Iran Khodro',
  'brandRaw': 'ایران‌خودرو',
  'body': 'crossover',
  'bodyRaw': 'کراس‌اوور خانوادگی شهری',
  'market': 'domestic',
  'fuel': 'hybrid',
  'image': null,
});

void main() {
  testWidgets('main gallery keeps the entire car photo visible on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CarMasonryGrid(cars: [_testCar()], onTap: (_) {}),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CarCard), findsOneWidget);
    expect(find.text('پژو ۲۰۷'), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long car labels and fuel badge fit a compact gallery card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final car = _longLabelHybrid();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 158,
              height: 184,
              child: CarCard(car: car, onTap: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(car.name), findsOneWidget);
    expect(find.text('هیبرید'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
