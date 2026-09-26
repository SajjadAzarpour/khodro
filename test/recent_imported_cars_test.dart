import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:khodro/models/brand_fa.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'recent Iranian-market models have catalog images and classifications',
    () async {
      const expectedImages = <String, String>{
        'Suzuki_Ciaz': 'assets/images/cars_webp/Suzuki_Ciaz.webp',
        'Suzuki_Baleno': 'assets/images/cars_webp/Suzuki_Baleno.webp',
        'Suzuki_Swift': 'assets/images/cars_webp/Suzuki_Swift.webp',
        'Suzuki_Fronx_Hybrid': 'assets/images/cars_webp/Suzuki_Fronx.webp',
        'Suzuki_Grand_Vitara_Hybrid':
            'assets/images/cars_webp/Suzuki_Grand_Vitara_Hybrid.webp',
        'Suzuki_Jimny': 'assets/images/cars_webp/Suzuki_Jimny.webp',
        'Toyota_Levin': 'assets/images/cars_webp/Toyota_Levin.webp',
        'Toyota_Levin_Hybrid': 'assets/images/cars_webp/Toyota_Levin.webp',
        'Volkswagen_T_Roc': 'assets/images/cars_webp/Volkswagen_T_Roc.webp',
        'Mazda_CX30': 'assets/images/cars_webp/Mazda_CX30.webp',
        'Kia_K3': 'assets/images/cars_webp/Kia_K3.webp',
        'GAC_Emkoo_Hybrid': 'assets/images/cars_webp/GAC_Emkoo.webp',
        'Nissan_Sylphy_ePower': 'assets/images/cars_webp/Nissan_Sylphy.webp',
        'BYD_Destroyer_05': 'assets/images/cars_webp/BYD_Destroyer_05.webp',
        'Toyota_Frontlander_Hybrid':
            'assets/images/cars_webp/Toyota_Frontlander_Hybrid.webp',
        'Dacia_Duster_Hybrid': 'assets/images/cars_webp/Dacia_Duster_Hybrid.webp',
        'Dacia_Sandero_Stepway': 'assets/images/cars_webp/Dacia_Sandero_Stepway.webp',
        'Nissan_Navara': 'assets/images/cars_webp/Nissan_Navara.webp',
        'Nissan_XTrail_ePower': 'assets/images/cars_webp/Nissan_XTrail.webp',
        'MVM_Arrizo_5_EV': 'assets/images/cars_webp/Chery_Arrizo_5.webp',
        'MVM_M5_Pro': 'assets/images/cars_webp/MVM_M5_Pro.webp',
        'MVM_X5': 'assets/images/cars_webp/MVM_X5.webp',
        'Nissan_N6': 'assets/images/cars_webp/Nissan_N6.webp',
        'Nissan_N7': 'assets/images/cars_webp/Nissan_N7.webp',
      };
      const hybridIds = {
        'Suzuki_Fronx_Hybrid',
        'Suzuki_Grand_Vitara_Hybrid',
        'Toyota_Levin_Hybrid',
        'GAC_Emkoo_Hybrid',
        'Nissan_Sylphy_ePower',
        'BYD_Destroyer_05',
        'Toyota_Frontlander_Hybrid',
        'Dacia_Duster_Hybrid',
        'Nissan_XTrail_ePower',
        'Nissan_N6',
      };
      const electricIds = {'MVM_Arrizo_5_EV', 'Nissan_N7'};
      const domesticIds = {'MVM_M5_Pro', 'MVM_X5'};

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

      for (final entry in expectedImages.entries) {
        final record = records[entry.key];
        expect(
          record,
          isNotNull,
          reason: 'missing catalog record: ${entry.key}',
        );
        expect(
          record!['market'],
          domesticIds.contains(entry.key) ? 'domestic' : 'imported',
          reason: entry.key,
        );
        expect(
          record['fuel'],
          hybridIds.contains(entry.key)
              ? 'hybrid'
              : electricIds.contains(entry.key)
              ? 'electric'
              : 'petrol',
          reason: entry.key,
        );
        expect(record['image'], entry.value, reason: entry.key);
        await rootBundle.load(entry.value);
      }
    },
  );

  test('new Dacia brand is displayed in Persian', () {
    expect(brandFa('Dacia'), 'داچیا');
  });
}
