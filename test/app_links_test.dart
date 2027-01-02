import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// روابط المتجر تفتح في تطبيق الأندرويد مباشرة: يحتاج autoVerify مع assetlinks.json في المتجر
void main() {
  test('روابط المنتجات والأقسام والعلامات بالتحقق التلقائي', () {
    final xml = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final filter = RegExp(
      r'<intent-filter android:autoVerify="true">(.*?)</intent-filter>',
      dotAll: true,
    ).allMatches(xml);

    expect(filter.length, 1);
    final body = filter.first.group(1)!;
    for (final p in ['/p/', '/c/', '/b/']) {
      expect(body, contains('android:host="topadstore.com" android:pathPrefix="$p"'));
    }
    expect(body, contains('android.intent.category.BROWSABLE'));
  });
}
