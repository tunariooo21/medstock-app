import 'package:flutter/foundation.dart';

/// Qlobal internet vəziyyəti (N4).
///
/// Şəbəkə səviyyəsində sorğu uğursuz olduqda `true`, serverdən cavab
/// gəldikdə `false` olur. `MaterialApp.builder` bu dəyərə görə ekranın
/// yuxarısında "İnternet bağlantısı yoxdur" zolağını göstərir.
class InternetVeziyyeti {
  static final ValueNotifier<bool> oflayn = ValueNotifier<bool>(false);

  static void qeydEt(bool deyer) {
    if (oflayn.value != deyer) oflayn.value = deyer;
  }
}
