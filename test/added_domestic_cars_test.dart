import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'new Iranian-market models have catalog records and bundled images',
    () async {
      const expectedIds = {
        'Nissan_Maxima',
        'Nissan_Teana',
        'Nissan_Pickup_D22',
        'Renault_Sepand',
        'Daewoo_Cielo',
        'Daewoo_Matiz',
        'Hyundai_Verna',
        'Hyundai_Avante',
        'Volkswagen_Gol',
        'Lifan_520',
        'Lifan_620',
        'Lifan_X50',
        'Lifan_X60',
        'Lifan_820',
        'MVM_X33',
        'MVM_X33S',
        'Mazda_Pickup_1600',
        'Mitsubishi_Pajero',
        'Saipa_Saina',
        'MVM_X22',
        'Chery_Arrizo_5',
        'Chery_Arrizo_6',
        'Hyundai_i10',
        'Hyundai_i20',
        'Fiat_Siena',
        'Mazda_Pickup_2000',
        'Pars_Khodro_Rich',
        'Bahman_Respect',
        'Great_Wall_M4',
        'Great_Wall_Voleex_C30',
        'Great_Wall_Wingle_5',
        'BAIC_X25',
        'BAIC_Sabrina',
        'Rigan_Coupa_T210',
        'BAIC_Senova',
        'Bisu_T3',
        'Bisu_T5',
        'Fiat_Palio',
        'Great_Wall_C20',
        'Geely_GC6',
        'MVM_X55',
        'Chery_Tiggo_7_Pro',
        'Nissan_Seranza',
        'SsangYong_Musso',
        'SsangYong_Chairman',
        'SsangYong_Actyon',
        'SsangYong_Kyron',
        'SsangYong_Korando',
        'SsangYong_Rexton',
        'SsangYong_Tivoli',
        'Mazda_1000',
        'Hafei_Lobo_1100',
        'Renault_21',
        'Peugeot_205',
        'Nissan_Murano',
        'Renault_Duster',
        'Borgward_BX5',
        'Borgward_BX7',
        'Jeep_Ahoo',
        'Jeep_Sahra',
        'Chevrolet_Nova',
        'Buick_Iran',
        'Cadillac_Iran',
        'Mazda_929',
        'Kish_Khodro_Sinad',
        'Proton_Wira',
        'Proton_Gen2',
        'Proton_Impian',
        'Chevrolet_Royale',
        'Jeep_Simorgh',
        'Jeep_Shahbaz',
        'Jinbei_Haise_H2L',
        'Nissan_Juke',
        'Hyundai_Azera',
        'Kia_Optima',
        'Mitsubishi_Lancer',
        'Kia_Picanto',
        'Daewoo_Racer',
        'Daewoo_Espero',
        'Jeep_Tosan',
        'Peugeot_404',
        'Peugeot_504',
        'Toyota_Prius',
        'Toyota_CHR',
        'Toyota_Arion',
        'Nissan_Sunny',
        'Nissan_Kicks',
        'Kia_Soul',
        'Kia_Carens',
        'Kia_Mohave',
        'Kia_Cadenza',
        'Kia_Opirus',
        'Hyundai_i30',
        'Hyundai_i40',
        'Hyundai_Veloster',
        'Hyundai_Genesis',
        'Hyundai_Genesis_Coupe',
        'Hyundai_Veracruz',
        'Hyundai_H1',
      };

      final decoded =
          jsonDecode(await rootBundle.loadString('assets/data/cars.json'))
              as List<dynamic>;
      final records = <String, Map<String, dynamic>>{
        for (final item in decoded)
          (item as Map<String, dynamic>)['id'] as String: item,
      };

      for (final id in expectedIds) {
        final record = records[id];
        expect(record, isNotNull, reason: 'missing catalog record: $id');
        final image = record!['image'] as String?;
        expect(image, 'assets/images/cars_webp/$id.webp');
        await rootBundle.load(image!);
      }
    },
  );
}
