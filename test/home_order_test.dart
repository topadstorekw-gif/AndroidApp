import 'package:flutter_test/flutter_test.dart';
import 'package:topad/screens/home_screen.dart';

Map<String, dynamic> _cats(String style, String title) => {
  'type': 'categories',
  'style': style,
  'cards': [
    {'title': title, 'items': []},
  ],
};

void main() {
  List<Object?> types(Map<String, dynamic> home, {bool week = true}) =>
      homeBlocks(home, week: week).map((b) => b['type']).toList();
  Map<String, dynamic> home(Object? at, List<Map<String, dynamic>> s) => {
    'sections': s,
    'product_week': {'at': at},
  };
  final list = [
    {'type': 'hero'},
    {'type': 'deals'},
    {'type': 'brands'},
  ];

  test('منتج الأسبوع في مكانه من واجهة المتجر، تحت أو فوق أي قسم', () {
    expect(types(home(1, list)), ['hero', 'week', 'deals', 'brands']);
    expect(types(home(2, list)), ['hero', 'deals', 'week', 'brands']);
    expect(types(home(3, list)), ['hero', 'deals', 'brands', 'week']);
    expect(types(home(99, list)).last, 'week');
    // أول الصفحة أو خادم قديم أو موقّف: لا يُضاف بين الأقسام
    for (final at in [0, null, -1, 'x']) {
      expect(types(home(at, list)), ['hero', 'deals', 'brands'], reason: '$at');
    }
    expect(types(home(2, list), week: false), ['hero', 'deals', 'brands']);
  });

  test('باقي الأقسام بنفس ترتيب اللوحة', () {
    expect(types(home(0, list.reversed.toList())), ['brands', 'deals', 'hero']);
  });

  test('بطاقات الأقسام المتتالية صف واحد وكل بطاقة بشكلها، ومنتج الأسبوع بينها يفصلها', () {
    final s = [_cats('dark', 'أ'), _cats('soft', 'ب')];
    final one = homeBlocks(home(0, s), week: true).single;
    expect((one['cards'] as List).map((c) => (c['title'], c['style'])), [('أ', 'dark'), ('ب', 'soft')]);
    expect(types(home(1, s)), ['categories', 'week', 'categories']);
    expect(types(home(0, [_cats('dark', 'أ'), _cats('tiles', 'ب'), _cats('dark', 'ج')])).length, 3);
    expect(types(home(0, [_cats('strip', 'أ'), _cats('strip', 'ب'), _cats('dark', 'ج')])).length, 3);
    expect(s.first['cards'], hasLength(1)); // البيانات الأصلية لا تتغير
  });
}
