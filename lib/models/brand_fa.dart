/// Persian display names for the catalog's canonical brand keys.
///
/// The data pipeline (Cars/*/description_fa.txt -> tools/build_cars_json.py)
/// keys brands by their Latin canonical spelling ("Iran Khodro", "KMC",
/// "MVM") because the price crawlers and slug maps are built around those.
/// We keep the keys untouched and translate only at display time.
///
/// [brandFa] handles two shapes:
///  - a canonical key ("Toyota") -> exact map lookup
///  - a raw brand string ("MVM؛ مدیران خودرو، بر پایه محصولات چری",
///    "پارس‌خودرو/Renault") -> each Latin brand token inside it is replaced
///    with its Persian form, so the surrounding Persian prose is preserved.
///
/// Unknown text is returned unchanged — never blank a label because a brand
/// is missing from the map.
library;

final Map<String, String> _brandFa = {
  // Multi-word / phrase entries must come before their prefixes (sorted use).
  'Great Wall Motor': 'گریت‌وال',
  'Mercedes-Benz': 'مرسدس‌بنز',
  'Iran Khodro': 'ایران‌خودرو',
  'Land Rover': 'لندروور',
  'Audi': 'آئودی',
  'Ares': 'آرس',
  'Arsham Motor': 'آرشام موتور',
  'BAC': 'بی‌ای‌سی',
  'BAW': 'بی‌ای‌دبلیو',
  'BAIC': 'بائیک',
  'BMW': 'بی‌ام‌و',
  'Brilliance': 'برلیانس',
  'BYD': 'بی‌وای‌دی',
  'Bahman': 'بهمن',
  'Borgward': 'بورگوارد',
  'Buick': 'بیوک',
  'Beijing': 'بیجینگ',
  'Bestune': 'بستون',
  'Besturn': 'بستورن',
  'Bisu': 'بیسو',
  'Changan': 'چانگان',
  'Chery': 'چری',
  'Chevrolet': 'شورولت',
  'Citroën': 'سیتروئن',
  'Cadillac': 'کادیلاک',
  'Dayun': 'دایون',
  'Daewoo': 'دوو',
  'Dacia': 'داچیا',
  'Dongfeng': 'دانگ‌فنگ',
  'Exeed': 'اکسید',
  'Farda': 'فردا',
  'FAW': 'فاو',
  'Fiat': 'فیات',
  'Ford': 'فورد',
  'Forthing': 'فورثینگ',
  'Foton': 'فوتون',
  'Fownix': 'فونیکس',
  'GAC': 'جی‌ای‌سی',
  'Geely': 'جیلی',
  'Great Wall': 'گریت‌وال',
  'Haval': 'هاوال',
  'Hafei': 'هافی',
  'Honda': 'هوندا',
  'Hongqi': 'هونگچی',
  'Hyundai': 'هیوندای',
  'Isuzu': 'ایسوزو',
  'JAC': 'جک',
  'Jaguar': 'جگوار',
  'Jetta': 'جتور',
  'Jinbei': 'جینبی',
  'Jeep': 'جیپ',
  'Kish Khodro': 'کیش‌خودرو',
  'KMC': 'کی‌ام‌سی',
  'Kia': 'کیا',
  'Lada': 'لادا',
  'Lamaco': 'لاماک',
  'Lamari': 'لاماری',
  'Leapmotor': 'لیپ‌موتور',
  'Lifan': 'لیفان',
  'Lexus': 'لکسوس',
  'Lucano': 'لوکانو',
  'MG': 'ام‌جی',
  'MARS': 'مارس',
  'MVM': 'ام‌وی‌ام',
  'Manyan': 'مانیان',
  'Maxus': 'مکسیس',
  'Mazda': 'مزدا',
  'Mitsubishi': 'میتسوبیشی',
  'Nissan': 'نیسان',
  'Opel': 'اوپل',
  'Peugeot': 'پژو',
  'Proton': 'پروتون',
  'Pontiac': 'پونتیاک',
  'Renault': 'رنو',
  'Rambler': 'رامبلر',
  'Range Rover': 'رنج‌روور',
  'Rigan': 'ریگان',
  'SAIC': 'سایک',
  'SWM': 'اس‌دبلیو‌ام',
  'Saipa': 'سایپا',
  'SsangYong': 'سانگ‌یانگ',
  'Skoda': 'اشکودا',
  'Škoda': 'اشکودا',
  'Subaru': 'سوبارو',
  'Suzuki': 'سوزوکی',
  'Tank': 'تانک',
  'Tigard': 'تیگارد',
  'Toyota': 'تویوتا',
  'Venucia': 'ونوکیا',
  'Volkswagen': 'فولکس‌واگن',
  'Volvo': 'ولوو',
  'Xtrim': 'ایکس‌تریم',
  'Zotye': 'زوتی',
};

/// Longest-key-first so "Great Wall Motor" wins over "Great Wall".
final List<String> _keysByLength = _brandFa.keys.toList()
  ..sort((a, b) => b.length.compareTo(a.length));

final RegExp _tokenBoundary = RegExp('[A-Za-z]');

String _replaceToken(String text, String latin) {
  final out = StringBuffer();
  var i = 0;
  while (true) {
    final j = text.indexOf(latin, i);
    if (j < 0) {
      out.write(text.substring(i));
      break;
    }
    final before = j == 0 ? '' : text[j - 1];
    final afterIdx = j + latin.length;
    final after = afterIdx < text.length ? text[afterIdx] : '';
    // Adjacent Latin letters mean this is part of a bigger word (e.g. "JAC"
    // inside "Jackson") — skip it. Separators like / ; space, or Persian
    // letters are fine.
    final glued =
        _tokenBoundary.hasMatch(before) || _tokenBoundary.hasMatch(after);
    out.write(text.substring(i, j));
    out.write(glued ? latin : _brandFa[latin]!);
    i = j + latin.length;
  }
  return out.toString();
}

/// Persian display form of a canonical brand key.
String brandFa(String brand) {
  final exact = _brandFa[brand];
  if (exact != null) return exact;
  return brandFaRaw(brand);
}

/// Persian display form of a raw brand string, translating embedded Latin
/// brand tokens while preserving Persian prose ("KMC؛ کرمان‌موتور" ->
/// "کی‌ام‌سی؛ کرمان‌موتور").
String brandFaRaw(String raw) {
  var text = raw;
  for (final key in _keysByLength) {
    if (text.contains(key)) text = _replaceToken(text, key);
  }
  return text;
}
