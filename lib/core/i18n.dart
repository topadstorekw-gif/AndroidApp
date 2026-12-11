import 'i18n_en.dart';

/// لغة التطبيق: العربية (الأصل) أو الإنجليزية
/// النصوص مكتوبة بالعربي في الكود، و tr() يرجع الترجمة الإنجليزية عند اختيارها.
/// {0} {1} … تُستبدل بالقيم المرسلة (للنصوص التي فيها أرقام أو أسماء).
class L {
  L._();
  static bool en = false;
}

String tr(String ar, [List<Object?> args = const []]) {
  var s = L.en ? (enStrings[ar] ?? ar) : ar;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  return s;
}

/// اسم بالإنجليزية إن وُجد وكانت اللغة إنجليزية
String pickName(String ar, String en) => L.en && en.trim().isNotEmpty ? en : ar;
