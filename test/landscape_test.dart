import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khodro/models/car.dart';
import 'package:khodro/widgets/car_grid.dart';

Car _car(int i) => Car.fromJson(jsonDecode('''
{
  "id": "Car_$i",
  "name": "خودرو $i",
  "brand": "Iran Khodro",
  "brandRaw": "ایران‌خودرو",
  "body": "sedan",
  "bodyRaw": "سدان",
  "market": "domestic",
  "statusRaw": "",
  "fuel": "petrol",
  "description": "",
  "note": "",
  "sources": [],
  "image": null
}
''') as Map<String, dynamic>);

void main() {
  group('CarMasonryGrid.columnCountFor', () {
    test('portrait phone width gets two columns', () {
      expect(CarMasonryGrid.columnCountFor(400), 2);
      expect(CarMasonryGrid.columnCountFor(430), 2);
    });

    test('landscape phone width gets three columns', () {
      expect(CarMasonryGrid.columnCountFor(560), 3);
      expect(CarMasonryGrid.columnCountFor(800), 3);
    });

    test('tablet widths get four columns', () {
      expect(CarMasonryGrid.columnCountFor(840), 4);
      expect(CarMasonryGrid.columnCountFor(1280), 4);
    });
  });

  testWidgets('grid renders in landscape without overflow', (tester) async {
    tester.view.physicalSize = const Size(2340, 1080); // landscape phone
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CarMasonryGrid(cars: [_car(1), _car(2), _car(3), _car(4)], onTap: (_) {}),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(find.byType(CarCard), findsWidgets);
  });

  testWidgets('grid renders in portrait without overflow', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CarMasonryGrid(cars: [_car(1), _car(2), _car(3), _car(4)], onTap: (_) {}),
      ),
    ));

    expect(tester.takeException(), isNull);
    expect(find.byType(CarCard), findsWidgets);
  });
}
