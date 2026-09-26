import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:khodro/models/brand_fa.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'added historic and current Iranian-market cars have valid catalog data',
    () async {
      const expected = <String, Map<String, String>>{
        'Fiat_1100': {
          'image': 'assets/images/cars_webp/Fiat_1100.webp',
          'fuel': 'petrol',
          'market': 'discontinued',
        },
        'Rambler_Aria': {
          'image': 'assets/images/cars_webp/Rambler_Aria.webp',
          'fuel': 'petrol',
          'market': 'discontinued',
        },
        'Rambler_Shahin': {
          'image': 'assets/images/cars_webp/Rambler_Shahin.webp',
          'fuel': 'petrol',
          'market': 'discontinued',
        },
        'Volkswagen_Golf': {
          'image': 'assets/images/cars_webp/Volkswagen_Golf.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Toyota_Celica': {
          'image': 'assets/images/cars_webp/Toyota_Celica.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'BMW_2002': {
          'image': 'assets/images/cars_webp/BMW_2002.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Pontiac_GTO': {
          'image': 'assets/images/cars_webp/Pontiac_GTO.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Mercedes_Benz_S_Class': {
          'image': 'assets/images/cars_webp/Mercedes_Benz_S_Class.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Mercedes_Benz_E_Class': {
          'image': 'assets/images/cars_webp/Mercedes_Benz_E_Class.webp',
          'fuel': 'petrol',
          'market': 'both',
        },
        'Buick_Century': {
          'image': 'assets/images/cars_webp/Buick_Century.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Cadillac_Fleetwood': {
          'image': 'assets/images/cars_webp/Cadillac_Fleetwood.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Jaguar_XJ': {
          'image': 'assets/images/cars_webp/Jaguar_XJ.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Ford_Mustang': {
          'image': 'assets/images/cars_webp/Ford_Mustang.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Lexus_ES': {
          'image': 'assets/images/cars_webp/Lexus_ES.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Lexus_IS': {
          'image': 'assets/images/cars_webp/Lexus_IS.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Lexus_NX': {
          'image': 'assets/images/cars_webp/Lexus_NX.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Lexus_NX_Hybrid': {
          'image': 'assets/images/cars_webp/Lexus_NX.webp',
          'fuel': 'hybrid',
          'market': 'imported',
        },
        'Lexus_RX': {
          'image': 'assets/images/cars_webp/Lexus_RX.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Lexus_RX_Hybrid': {
          'image': 'assets/images/cars_webp/Lexus_RX.webp',
          'fuel': 'hybrid',
          'market': 'imported',
        },
        'Lexus_LX': {
          'image': 'assets/images/cars_webp/Lexus_LX.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Land_Rover_Discovery_Sport': {
          'image': 'assets/images/cars_webp/Land_Rover_Discovery_Sport.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Land_Rover_Defender': {
          'image': 'assets/images/cars_webp/Land_Rover_Defender.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Range_Rover_Evoque_L': {
          'image': 'assets/images/cars_webp/Range_Rover_Evoque_L.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Range_Rover_Velar': {
          'image': 'assets/images/cars_webp/Range_Rover_Velar.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Mazda_CX50': {
          'image': 'assets/images/cars_webp/Mazda_CX50.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Mazda_EZ6': {
          'image': 'assets/images/cars_webp/Mazda_EZ6.webp',
          'fuel': 'hybrid',
          'market': 'imported',
        },
        'Mazda_EZ60': {
          'image': 'assets/images/cars_webp/Mazda_EZ60.webp',
          'fuel': 'hybrid',
          'market': 'imported',
        },
        'Kia_EV5': {
          'image': 'assets/images/cars_webp/Kia_EV5.webp',
          'fuel': 'electric',
          'market': 'imported',
        },
        'Kia_K4': {
          'image': 'assets/images/cars_webp/Kia_K4.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Kia_Stonic': {
          'image': 'assets/images/cars_webp/Kia_Stonic.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'BAW_212': {
          'image': 'assets/images/cars_webp/BAW_212.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Changan_Eado_EV460': {
          'image': 'assets/images/cars_webp/Changan_Eado_EV460.webp',
          'fuel': 'electric',
          'market': 'imported',
        },
        'Toyota_bZ5': {
          'image': 'assets/images/cars_webp/Toyota_bZ5.webp',
          'fuel': 'electric',
          'market': 'imported',
        },
        'Toyota_Avalon': {
          'image': 'assets/images/cars_webp/Toyota_Avalon.webp',
          'fuel': 'petrol',
          'market': 'imported',
        },
        'Toyota_Corolla_Hybrid': {
          'image': 'assets/images/cars_webp/Toyota_Corolla.webp',
          'fuel': 'hybrid',
          'market': 'imported',
        },
        'Toyota_Highlander_Hybrid': {
          'image': 'assets/images/cars_webp/Toyota_Highlander.webp',
          'fuel': 'hybrid',
          'market': 'imported',
        },
        'Toyota_Land_Cruiser_Hybrid': {
          'image': 'assets/images/cars_webp/Toyota_Land_Cruiser.webp',
          'fuel': 'hybrid',
          'market': 'imported',
        },
        'MARS_C300': {
          'image': 'assets/images/cars_webp/MARS_C300.webp',
          'fuel': 'petrol',
          'market': 'both',
        },
        'Volkswagen_Beetle': {
          'image': 'assets/images/cars_webp/Volkswagen_Beetle.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'other',
        },
        'Volkswagen_Transporter_T2': {
          'image': 'assets/images/cars_webp/Volkswagen_Transporter_T2.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'van',
        },
        'Mitsubishi_Galant': {
          'image': 'assets/images/cars_webp/Mitsubishi_Galant.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Mitsubishi_Pajero': {
          'image': 'assets/images/cars_webp/Mitsubishi_Pajero.webp',
          'fuel': 'petrol',
          'market': 'discontinued',
          'body': 'suv',
        },
        'Fiat_131': {
          'image': 'assets/images/cars_webp/Fiat_131.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Fiat_132': {
          'image': 'assets/images/cars_webp/Fiat_132.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Opel_Astra': {
          'image': 'assets/images/cars_webp/Opel_Astra.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'hatchback',
        },
        'Opel_Vectra': {
          'image': 'assets/images/cars_webp/Opel_Vectra.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Opel_Omega': {
          'image': 'assets/images/cars_webp/Opel_Omega.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Renault_Fluence': {
          'image': 'assets/images/cars_webp/Renault_Fluence.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Renault_Symbol': {
          'image': 'assets/images/cars_webp/Renault_Symbol.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Lada_Granta': {
          'image': 'assets/images/cars_webp/Lada_Granta.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Lada_Vesta_Sport': {
          'image': 'assets/images/cars_webp/Lada_Vesta_Sport.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Lada_Vesta_SW_Cross': {
          'image': 'assets/images/cars_webp/Lada_Vesta_SW_Cross.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'crossover',
        },
        'Lada_Niva_Travel': {
          'image': 'assets/images/cars_webp/Lada_Niva_Travel.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'suv',
        },
        'Honda_Accord_e_PHEV': {
          'image': 'assets/images/cars_webp/Honda_Accord_e_PHEV.webp',
          'fuel': 'hybrid',
          'market': 'imported',
          'body': 'sedan',
        },
        'Toyota_Carina': {
          'image': 'assets/images/cars_webp/Toyota_Carina.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'sedan',
        },
        'Chevrolet_Blazer': {
          'image': 'assets/images/cars_webp/Chevrolet_Blazer.webp',
          'fuel': 'petrol',
          'market': 'imported',
          'body': 'suv',
        },
      };

      final decoded =
          jsonDecode(await rootBundle.loadString('assets/data/cars.json'))
              as List<dynamic>;
      final records = <String, Map<String, dynamic>>{
        for (final item in decoded)
          (item as Map<String, dynamic>)['id'] as String: item,
      };

      expect(
        records.length,
        decoded.length,
        reason: 'catalog IDs must be unique',
      );

      for (final entry in expected.entries) {
        final record = records[entry.key];
        expect(record, isNotNull, reason: 'missing ${entry.key}');
        for (final field in entry.value.keys) {
          expect(
            record![field],
            entry.value[field],
            reason: '${entry.key}: $field',
          );
        }
        await rootBundle.load(entry.value['image']!);
      }
    },
  );

  test('new brand keys have Persian labels', () {
    expect(brandFa('Lexus'), 'لکسوس');
    expect(brandFa('Rambler'), 'رامبلر');
    expect(brandFa('Pontiac'), 'پونتیاک');
    expect(brandFa('Jaguar'), 'جگوار');
    expect(brandFa('Ford'), 'فورد');
    expect(brandFa('BAW'), 'بی‌ای‌دبلیو');
    expect(brandFa('Arsham Motor'), 'آرشام موتور');
    expect(brandFa('Range Rover'), 'رنج‌روور');
    expect(brandFa('MARS'), 'مارس');
    expect(brandFa('Lada'), 'لادا');
  });
}
