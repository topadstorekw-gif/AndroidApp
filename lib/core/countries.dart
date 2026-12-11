import 'i18n.dart';

/// الدول المتاحة وأرقام الجوال والمحافظات (نفس قائمة الموقع)
class Country {
  const Country(
    this.code,
    this.name,
    this.dial,
    this.len,
    this.pattern,
    this.hint,
    this.regions,
    this.areaHint, [
    this.cityHint = '',
  ]);

  final String code;

  /// الاسم العربي (للإرسال والعرض بالعربي)
  final String name;

  /// اسم الدولة بلغة التطبيق
  String get label => L.en ? (_countryEn[code] ?? name) : name;
  final String dial;
  final int len;
  final String pattern;
  final String hint;
  final List<String> regions;
  final String areaHint;
  final String cityHint;

  bool validPhone(String local) => RegExp(pattern).hasMatch(local);
}

const _countryEn = {
  'KW': 'Kuwait',
  'SA': 'Saudi Arabia',
  'AE': 'United Arab Emirates',
  'QA': 'Qatar',
  'OM': 'Oman',
  'BH': 'Bahrain',
  'JO': 'Jordan',
  'EG': 'Egypt',
  'IQ': 'Iraq',
  'LB': 'Lebanon',
  'US': 'United States',
  'GB': 'United Kingdom',
};

const countries = <Country>[
  Country('KW', 'الكويت', '965', 8, r'^[4569]\d{7}$', '5XXXXXXX', [
    'العاصمة',
    'حولي',
    'الفروانية',
    'الأحمدي',
    'الجهراء',
    'مبارك الكبير',
  ], 'مثال: السالمية'),
  Country(
    'SA',
    'السعودية',
    '966',
    9,
    r'^5\d{8}$',
    '5XXXXXXXX',
    [
      'الرياض', 'مكة المكرمة', 'المدينة المنورة', 'القصيم', 'المنطقة الشرقية', 'عسير', 'تبوك', 'حائل', //
      'الحدود الشمالية', 'جازان', 'نجران', 'الباحة', 'الجوف',
    ],
    'مثال: حي العليا',
    'مثال: الرياض',
  ),
  Country(
    'AE',
    'الإمارات',
    '971',
    9,
    r'^5\d{8}$',
    '5XXXXXXXX',
    ['أبوظبي', 'دبي', 'الشارقة', 'عجمان', 'أم القيوين', 'رأس الخيمة', 'الفجيرة'],
    'مثال: البرشاء',
    'مثال: دبي',
  ),
  Country(
    'QA',
    'قطر',
    '974',
    8,
    r'^[3567]\d{7}$',
    '3XXXXXXX',
    ['الدوحة', 'الريان', 'الوكرة', 'الخور', 'الظعاين', 'أم صلال', 'الشمال', 'الشحانية'],
    'مثال: الدفنة',
    'مثال: الدوحة',
  ),
  Country(
    'OM',
    'عُمان',
    '968',
    8,
    r'^[79]\d{7}$',
    '9XXXXXXX',
    [
      'مسقط', 'ظفار', 'مسندم', 'البريمي', 'الداخلية', 'شمال الباطنة', 'جنوب الباطنة', 'جنوب الشرقية', //
      'شمال الشرقية', 'الظاهرة', 'الوسطى',
    ],
    'مثال: الخوير',
    'مثال: مسقط',
  ),
];

Country countryOf(String code) => countries.firstWhere((c) => c.code == code, orElse: () => countries.first);
