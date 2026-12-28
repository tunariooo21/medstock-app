import 'app_state.dart';
import 'arb_data.g.dart';

/// İstifadəçiyə göstərilən mətni aktiv dildə qaytarır.
/// `t('ana_sehife')` kimi çağırılır; açar tapılmazsa özü qayıdır.
String t(String achar) => L10n.deyer(achar);

/// '2026-11' → aktiv dildə 'noyabr 2026' kimi.
String ayAdi(String isoAy) => L10n.ayAdi(isoAy);

/// Bütün mətnlər `lib/l10n/app_*.arb` fayllarındadır.
/// ARB dəyişəndə `dart run tool/arb_gen.dart` işə salınır.
class L10n {
  static const Map<String, Map<String, String>> _diller = {
    'az': arbAz,
    'en': arbEn,
    'ru': arbRu,
  };

  /// Köhnə koddakı Azərbaycanca mətn çağırışları da işləsin.
  static final Map<String, String> _azAcarlar = {
    for (final e in arbAz.entries) e.value: e.key,
  };

  static String _dil() => AppState.instance.dil.name;

  /// '2026-11' → aktiv dildə 'noyabr 2026' kimi.
  static String ayAdi(String isoAy) {
    final dil = _dil();
    try {
      final il = int.parse(isoAy.substring(0, 4));
      final ay = int.parse(isoAy.substring(5, 7));
      if (ay < 1 || ay > 12) return isoAy;
      final cedvel = _diller[dil] ?? arbAz;
      return '${cedvel['ay_$ay'] ?? arbAz['ay_$ay']} $il';
    } catch (_) {
      return isoAy;
    }
  }

  static String qisaAyAdi(String isoAy) {
    final ay = int.tryParse(isoAy.split('-').last);
    if (ay == null || ay < 1 || ay > 12) return isoAy;
    final cedvel = _diller[_dil()] ?? arbAz;
    return cedvel['qisa_ay_$ay'] ?? arbAz['qisa_ay_$ay'] ?? isoAy;
  }

  /// Açar ARB fayllarında varmı? Naməlum texniki mətni istifadəçiyə
  /// göstərməmək üçün istifadə olunur.
  static bool bilinir(String achar) =>
      arbAz.containsKey(achar) || _azAcarlar.containsKey(achar);

  static String deyer(String achar) {
    final dil = _dil();
    final cedvel = _diller[dil] ?? arbAz;
    final birbasa = cedvel[achar] ?? arbAz[achar];
    if (birbasa != null) return birbasa;
    final acharKey = _azAcarlar[achar];
    if (acharKey != null) {
      return _diller[dil]?[acharKey] ?? arbAz[acharKey] ?? achar;
    }
    return achar;
  }
}
