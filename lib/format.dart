import 'package:intl/intl.dart';

import 'app_state.dart';

String _locale() => AppState.instance.dil.name;

/// ISO "2026-11-05" və ya "2026-11-05T10:00:00" → "05.11.2026".
String tarixGoster(String iso) {
  final yalnizTarix = iso.trim().split(RegExp(r'[T ]')).first;
  final p = yalnizTarix.split('-');
  if (p.length < 3) return iso;
  return '${p[2].padLeft(2, '0')}.${p[1].padLeft(2, '0')}.${p[0]}';
}

/// DateTime → "05.11.2026".
String tarixDtGoster(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// DateTime → ISO "2026-11-05".
String tarixIso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "14:05".
String vaxtGoster(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Aktiv dilin rəqəm formatı (məs. az: 1 234).
String reqem(num deyer) => NumberFormat.decimalPattern(_locale()).format(deyer);

/// Aktiv dilin pul formatı (məs. az: 12,50 ₼).
String pulGoster(num deyer) =>
    '${NumberFormat('#,##0.00', _locale()).format(deyer)} ₼';

/// Aktiv dilin faiz formatı (məs. 12%).
String faizGoster(num deyer) =>
    '${NumberFormat.decimalPattern(_locale()).format(deyer)}%';
