import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:topad/core/cart.dart';
import 'package:topad/core/i18n.dart';
import 'package:topad/core/i18n_en.dart';
import 'package:topad/core/models.dart';
import 'package:topad/core/push.dart';
import 'package:topad/widgets/common.dart';

Product product(int id, {double price = 10, double? old, int stock = 5, bool preorder = false}) => Product(
  id: id,
  slug: 'p$id',
  name: 'منتج $id',
  price: price,
  old: old,
  stock: stock,
  image: '',
  preorder: preorder,
);

/// ينتظر الحفظ في الجهاز (Cart يحفظ بدون انتظار)
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    L.en = false;
  });

  test('رقم الإصدار واحد في pubspec و Push.version', () {
    final v = RegExp(r'^version:\s*([\d.]+)\+\d+', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(v?.group(1), Push.version);
  });

  test('كل نص في tr() له ترجمة إنجليزية', () {
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final m in RegExp(r"\btr\(\s*'((?:[^'\\]|\\.)*)'\s*[,)]").allMatches(f.readAsStringSync())) {
        final key = m.group(1)!.replaceAll(r'\n', '\n').replaceAll(r"\'", "'");
        if (!key.contains(r'$') && !enStrings.containsKey(key)) missing.add('${f.path}: $key');
      }
    }
    expect(missing, isEmpty);
  });

  test('الترجمة تستبدل القيم في اللغتين', () {
    expect(tr('نص {0} و {1}', [3, 'ب']), 'نص 3 و ب');
    L.en = true;
    expect(tr('السلة'), 'Cart');
    expect(pickName('عربي', ' '), 'عربي');
    expect(pickName('عربي', 'English'), 'English');
  });

  group('المنتج', () {
    test('قراءة بيانات المتجر حتى لو ناقصة أو بنوع مختلف', () {
      final p = Product.fromJson({
        'id': '7',
        'slug': 'x',
        'name': 'س',
        'price': '9.5',
        'old': 10,
        'stock': 2,
        'name_en': null,
      });
      expect([p.id, p.price, p.old, p.stock, p.nameEn], [7, 9.5, 10.0, 2, '']);
      expect(p.images, isEmpty);
      expect(Product.fromJson({}).price, 0);
    });

    test('الخصم والتوفر والحجز المسبق', () {
      expect(product(1, price: 10, old: 13).discountPercent, 23);
      expect(product(1, price: 10, old: 10).onSale, isFalse);
      expect(product(1, stock: 0).canBuy, isFalse);
      expect(product(1, stock: 0, preorder: true).isPreorder, isTrue);
    });

    test('السعر بثلاث خانات', () {
      expect(kwd(6.5), '6.500 د.ك');
      L.en = true;
      expect(kwd(6.5), 'KWD 6.500');
    });
  });

  group('السلة', () {
    test('الإضافة والعدد والمجموع وحد المخزون', () {
      final c = Cart();
      expect(c.add(product(1, price: 2.5, stock: 3), 2), 2);
      expect(c.add(product(1, price: 2.5, stock: 3), 5), 1);
      expect(c.add(product(2, stock: 0), 1), 0);
      expect(c.add(product(3, price: 1, stock: 0, preorder: true), 50), 10);
      expect([c.count, c.subtotal], [13, 17.5]);
    });

    test('تعديل الكمية والحذف', () {
      final c = Cart()..add(product(1, stock: 4), 1);
      c.setQty('db-1', 99);
      expect(c.qtyOf(1), 4);
      c.setQty('db-1', 0);
      expect(c.isEmpty, isTrue);
    });

    test('تبقى محفوظة بعد إغلاق التطبيق مع كود الخصم', () async {
      final c = Cart()..add(product(1, price: 3), 2);
      await c.setCoupon(' save10 ');
      await settle();
      final again = Cart();
      await again.load();
      expect([again.count, again.subtotal, again.coupon], [2, 6.0, 'SAVE10']);
    });

    test('ملاحظات الخادم: تغيّر السعر، نقص المخزون، نفاد المنتج', () {
      final c = Cart()
        ..add(product(1), 1)
        ..add(product(2), 5)
        ..add(product(3), 1);
      c.applyIssues([
        {'id': 'db-1', 'type': 'price_changed', 'price': 8, 'old': 10},
        {'id': 'db-2', 'type': 'low_stock', 'available': 2},
        {'id': 'db-3', 'type': 'out_of_stock'},
        {'id': 'db-999', 'type': 'out_of_stock'},
      ]);
      expect(c.items.map((i) => i.id), [1, 2]);
      expect([c.items.first.price, c.qtyOf(2)], [8.0, 2]);
    });
  });

  test('العلامة: محددة للرئيسية، أو خادم قديم لا يرسلها', () {
    expect(Brand.fromJson({'slug': 'a', 'home': true}).home, isTrue);
    expect(Brand.fromJson({'slug': 'a'}).home, isNull);
  });

  test('عدد أعمدة المنتجات حسب عرض الشاشة', () {
    expect([393, 466, 669, 951, 1032, 1376].map((w) => productColumns(w.toDouble())), [2, 2, 3, 4, 5, 6]);
  });
}
