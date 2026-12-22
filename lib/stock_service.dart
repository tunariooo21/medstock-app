import 'api_client.dart';
import 'report_models.dart';
import 'stock_models.dart';
import 'summary_models.dart';

class StokSecimleri {
  final List<RegionItem> regionlar;
  final List<Derman> dermanlar;
  const StokSecimleri({required this.regionlar, required this.dermanlar});
}

class StokServisi {
  static Future<StokSecimleri> secimler() async {
    final netice = await Future.wait([
      ApiClient.get('/regions'),
      ApiClient.get('/medicines'),
    ]);
    return StokSecimleri(
      regionlar: (netice[0] as List)
          .map((e) => RegionItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      dermanlar: (netice[1] as List)
          .map((e) => Derman.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  /// Ya `from`/`to` tarix aralığı, ya da `ay` ("YYYY-MM") verilir.
  /// Heç biri verilməzsə server cari ayı qaytarır.
  static Future<StokNeticesi> yukle({
    required int region,
    String? ay,
    String? from,
    String? to,
    int? derman,
  }) async {
    final hisseler = <String>['region=$region'];
    if (from != null && to != null) {
      hisseler
        ..add('from=$from')
        ..add('to=$to');
    } else if (ay != null) {
      hisseler.add('month=$ay');
    }
    if (derman != null) hisseler.add('medicine=$derman');
    final cavab = await ApiClient.get('/stock?${hisseler.join('&')}');
    return StokNeticesi.fromJson(cavab as Map<String, dynamic>);
  }
}
