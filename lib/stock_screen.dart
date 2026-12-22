import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'entry_form.dart';
import 'format.dart';
import 'l10n.dart';
import 'history_screen.dart';
import 'stock_models.dart';
import 'stock_service.dart';
import 'stock_request_screen.dart';
import 'stock_request_service.dart';
import 'theme/app_theme.dart';
import 'widgets/state_widgets.dart';

/// Stok ekranındakı hazır tarix aralığı seçimləri.
enum _Araliq { buHefte, buAy, kecenAy, ikiTarix }

DateTime _gun(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _buGun() => _gun(DateTime.now());

/// Seçilmiş hazır aralığın [from, to] tarixləri.
(DateTime, DateTime) _hazirAraliq(_Araliq araliq, DateTime bugun) {
  switch (araliq) {
    case _Araliq.buHefte:
      return (bugun.subtract(Duration(days: bugun.weekday - 1)), bugun);
    case _Araliq.buAy:
      return (DateTime(bugun.year, bugun.month, 1), bugun);
    case _Araliq.kecenAy:
      return (
        DateTime(bugun.year, bugun.month - 1, 1),
        DateTime(bugun.year, bugun.month, 0),
      );
    case _Araliq.ikiTarix:
      return (DateTime(bugun.year, bugun.month, 1), bugun);
  }
}

String _araliqAdi(_Araliq araliq) => switch (araliq) {
  _Araliq.buHefte => t('bu_hefte'),
  _Araliq.buAy => t('bu_ay'),
  _Araliq.kecenAy => t('kecen_ay'),
  _Araliq.ikiTarix => t('iki_tarix'),
};

/// Ekranda göstərilən dövr mətni: ay adı və ya "from – to".
String _araliqMetni(StokNeticesi n) {
  final ay = n.ay;
  if (ay != null) return ayAdi(ay);
  final f = n.from;
  final s = n.to;
  if (f != null && s != null) {
    return '${tarixGoster(f)} – ${tarixGoster(s)}';
  }
  final indi = DateTime.now();
  return ayAdi('${indi.year}-${indi.month.toString().padLeft(2, '0')}');
}

class StokEkrani extends StatelessWidget {
  final bool aktiv;
  const StokEkrani({super.key, this.aktiv = true});

  @override
  Widget build(BuildContext context) {
    return TickerMode(
      enabled: aktiv,
      child: AsyncGorunus<StokSecimleri>(
        yukle: StokServisi.secimler,
        bosdur: (s) => s.regionlar.isEmpty || s.dermanlar.isEmpty,
        bosIkon: Icons.inventory_2_outlined,
        bosMetn: t('region_derman_teyin_edilmeyib'),
        qur: (context, s) => _StokForma(secimler: s, aktiv: aktiv),
      ),
    );
  }
}

class _StokForma extends StatefulWidget {
  final StokSecimleri secimler;
  final bool aktiv;
  const _StokForma({required this.secimler, required this.aktiv});

  @override
  State<_StokForma> createState() => _StokFormaState();
}

class _StokFormaState extends State<_StokForma> with WidgetsBindingObserver {
  late int _region = widget.secimler.regionlar.first.id;
  _Araliq _araliq = _Araliq.buAy;
  late DateTime _xususiBas = _hazirAraliq(_Araliq.buAy, _buGun()).$1;
  late DateTime _xususiSon = _buGun();
  int _derman = 0; // 0 = bütün dərmanlar
  int _acar = 0;
  int _sorguSayi = 0;
  bool _aktiv = true;
  StokNeticesi? _son;

  /// Aktiv aralığın [from, to] tarixləri.
  (DateTime, DateTime) get _tarixler {
    if (_araliq == _Araliq.ikiTarix) return (_xususiBas, _xususiSon);
    return _hazirAraliq(_araliq, _buGun());
  }

  String get _fromIso => tarixIso(_tarixler.$1);
  String get _toIso => tarixIso(_tarixler.$2);

  Future<void> _tarixAraligiSec() async {
    final secilen = await showDialog<(DateTime, DateTime)>(
      context: context,
      builder: (_) => _AraliqPenceresi(
        bas: _xususiBas,
        son: _xususiSon,
      ),
    );
    if (secilen == null) return;
    setState(() {
      _xususiBas = secilen.$1;
      _xususiSon = secilen.$2;
      _araliq = _Araliq.ikiTarix;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    StokTalebServisi.deyisdi.addListener(_yenile);
  }

  void _yenile() {
    if (mounted && widget.aktiv && _aktiv && _sorguSayi == 0) {
      setState(() => _acar++);
    }
  }

  @override
  void didUpdateWidget(covariant _StokForma oldWidget) {
    super.didUpdateWidget(oldWidget);
    final onceki = oldWidget.secimler;
    final yeni = widget.secimler;
    final deyisib =
        !listEquals(
          onceki.regionlar.map((r) => (r.id, r.ad)).toList(),
          yeni.regionlar.map((r) => (r.id, r.ad)).toList(),
        ) ||
        !listEquals(
          onceki.dermanlar.map((d) => (d.id, d.ad, d.sira)).toList(),
          yeni.dermanlar.map((d) => (d.id, d.ad, d.sira)).toList(),
        );
    if (deyisib) {
      if (!yeni.regionlar.any((r) => r.id == _region)) {
        _region = yeni.regionlar.first.id;
      }
      if (!yeni.dermanlar.any((d) => d.id == _derman)) _derman = 0;
      _acar++;
    }
    if (widget.aktiv && !oldWidget.aktiv) _yenile();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _aktiv = state == AppLifecycleState.resumed;
    if (_aktiv) _yenile();
  }

  @override
  void dispose() {
    StokTalebServisi.deyisdi.removeListener(_yenile);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<StokNeticesi> _yukle() async {
    _sorguSayi++;
    try {
      final netice = await StokServisi.yukle(
        region: _region,
        from: _fromIso,
        to: _toIso,
        derman: _derman == 0 ? null : _derman,
      );
      _son = netice;
      return netice;
    } finally {
      _sorguSayi--;
    }
  }

  /// Aralıq bu günü əhatə edirsə, yeni qeyd və stok tələbi aktivdir.
  bool _cariDovr(StokNeticesi n) {
    if (n.to != null) return n.to == tarixIso(_buGun());
    return n.cariAy || _araliq == _Araliq.buAy || _araliq == _Araliq.buHefte;
  }

  Future<void> _qeydAc({int? noqteId, int? dermanId}) async {
    final n = _son;
    if (n == null || n.noqteler.isEmpty) return;
    final ugurlu = await qeydFormuAc(
      context,
      noqteler: n.noqteler,
      seciliNoqteId: noqteId,
      seciliDermanId: dermanId ?? (_derman == 0 ? null : _derman),
      regionId: _region,
      dermanlar: widget.secimler.dermanlar,
      cariAy: _cariDovr(n),
    );
    if (ugurlu == true && mounted) setState(() => _acar++);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.secimler;
    final (bas, son) = _tarixler;
    final key = '$_region|${tarixIso(bas)}|${tarixIso(son)}|$_derman|$_acar';
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _qeydAc(),
        icon: const Icon(Icons.add),
        label: Text(t('qeyd_elave_et')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const StokTalebleriEkrani(),
                  ),
                ),
                icon: const Icon(Icons.notification_add_outlined),
                label: Text(t('stok_telebleri')),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              children: [
                DropdownMenu<int>(
                  key: ValueKey(
                    s.regionlar.map((r) => (r.id, r.ad)).toList().toString(),
                  ),
                  initialSelection: _region,
                  label: Text(t('region')),
                  expandedInsets: EdgeInsets.zero,
                  requestFocusOnTap: false,
                  dropdownMenuEntries: [
                    for (final r in s.regionlar)
                      DropdownMenuEntry(value: r.id, label: r.ad),
                  ],
                  onSelected: (v) {
                    if (v != null) setState(() => _region = v);
                  },
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final a in _Araliq.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(_araliqAdi(a)),
                            selected: _araliq == a,
                            onSelected: (_) {
                              if (a == _Araliq.ikiTarix) {
                                _tarixAraligiSec();
                              } else {
                                setState(() => _araliq = a);
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                if (_araliq == _Araliq.ikiTarix) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _tarixAraligiSec,
                      icon: const Icon(Icons.date_range_outlined, size: 18),
                      label: Text(
                        '${tarixDtGoster(bas)} – ${tarixDtGoster(son)}',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                DropdownMenu<int>(
                  key: ValueKey(
                    'medicine-${Localizations.localeOf(context)}-${s.dermanlar.map((d) => (d.id, d.ad)).toList()}',
                  ),
                  initialSelection: _derman,
                  label: Text(t('derman')),
                  expandedInsets: EdgeInsets.zero,
                  requestFocusOnTap: false,
                  dropdownMenuEntries: [
                    DropdownMenuEntry(value: 0, label: t('butun_dermanlar')),
                    for (final d in s.dermanlar)
                      DropdownMenuEntry(
                        value: d.id,
                        label: d.ad,
                        leadingIcon: Icon(
                          Icons.circle,
                          size: 12,
                          color: AppTheme.dermanRengi(d.sira),
                        ),
                      ),
                  ],
                  onSelected: (v) {
                    if (v != null) setState(() => _derman = v);
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: AsyncGorunus<StokNeticesi>(
              key: ValueKey(key),
              yukle: _yukle,
              bosdur: (n) => n.noqteler.isEmpty,
              bosIkon: Icons.store_outlined,
              bosMetn: t('aktiv_noqte_yoxdur'),
              qur: (context, n) => RefreshIndicator(
                onRefresh: () async => setState(() => _acar++),
                child: ListView(
                  key: PageStorageKey(key),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    _Izah(n: n),
                    const SizedBox(height: 10),
                    _RegionCemi(n: n),
                    const SizedBox(height: 12),
                    for (final p in n.noqteler)
                      _NoqteKarti(
                        p: p,
                        regionId: _region,
                        ay: n.ilkinAy.isEmpty ? null : n.ilkinAy,
                        onTap: () => _qeydAc(noqteId: p.id),
                        onTarixceQayit: () => setState(() => _acar++),
                        onBildir: _cariDovr(n)
                            ? (d) => stokTalebiAc(
                                context,
                                pointId: p.id,
                                medicineId: d.medicineId,
                              )
                            : null,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Rəqəmlərin nə demək olduğunu sadə dillə izah edir.
class _Izah extends StatelessWidget {
  final StokNeticesi n;
  const _Izah({required this.n});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tema = Theme.of(context).textTheme;
    final bugun = tarixIso(_buGun());
    final kesim = n.kesim;
    final String qaliqSozu;
    if (kesim == null || kesim == bugun) {
      qaliqSozu = t('bu_gune');
    } else if (n.ay != null && kesim == n.to) {
      qaliqSozu = t('ayin_sonuna');
    } else {
      qaliqSozu = t(
        'kesim_tarixine_qeder',
      ).replaceAll('{tarix}', tarixGoster(kesim));
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t('qaliq_izah')
                  .replaceAll('{qaliq}', qaliqSozu)
                  .replaceAll('{ay}', _araliqMetni(n)),
              style: tema.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// "İki tarix" seçimi üçün başlanğıc və son tarixi seçdirən pəncərə.
class _AraliqPenceresi extends StatefulWidget {
  final DateTime bas;
  final DateTime son;
  const _AraliqPenceresi({required this.bas, required this.son});

  @override
  State<_AraliqPenceresi> createState() => _AraliqPenceresiState();
}

class _AraliqPenceresiState extends State<_AraliqPenceresi> {
  late DateTime _bas = widget.bas;
  late DateTime _son = widget.son;

  Future<void> _sec(bool baslangic) async {
    final secilen = await showDatePicker(
      context: context,
      initialDate: baslangic ? _bas : _son,
      firstDate: DateTime(2020, 1, 1),
      lastDate: _buGun(),
    );
    if (secilen == null) return;
    setState(() {
      if (baslangic) {
        _bas = secilen;
        if (_son.isBefore(_bas)) _son = _bas;
      } else {
        _son = secilen;
        if (_bas.isAfter(_son)) _bas = _son;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(t('iki_tarix')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _sec(true),
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: t('baslangic_tarixi'),
                border: const OutlineInputBorder(),
              ),
              child: Text(tarixDtGoster(_bas)),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => _sec(false),
            borderRadius: BorderRadius.circular(12),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: t('son_tarixi'),
                border: const OutlineInputBorder(),
              ),
              child: Text(tarixDtGoster(_son)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('legv_et')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (_bas, _son)),
          child: Text(t('tetbiq_et')),
        ),
      ],
    );
  }
}

/// Üç sütunlu başlıq sətri: Qalıq, Satılıb, Resept
class _SutunBasliqi extends StatelessWidget {
  final Color? reng;
  const _SutunBasliqi({this.reng});

  @override
  Widget build(BuildContext context) {
    final stil = Theme.of(context).textTheme.bodySmall?.copyWith(color: reng);
    return Row(
      children: [
        const Expanded(child: SizedBox.shrink()),
        SizedBox(
          width: 56,
          child: Text(t('qaliq'), textAlign: TextAlign.right, style: stil),
        ),
        SizedBox(
          width: 60,
          child: Text(t('satilib'), textAlign: TextAlign.right, style: stil),
        ),
        SizedBox(
          width: 56,
          child: Text(t('resept'), textAlign: TextAlign.right, style: stil),
        ),
      ],
    );
  }
}

class _RegionCemi extends StatelessWidget {
  final StokNeticesi n;
  const _RegionCemi({required this.n});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tema = Theme.of(context).textTheme;
    final yazi = scheme.onPrimaryContainer;
    return Card(
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('region_cemi').replaceAll('{ay}', _araliqMetni(n)),
              style: tema.titleSmall?.copyWith(color: yazi),
            ),
            const SizedBox(height: 8),
            _SutunBasliqi(reng: yazi),
            const SizedBox(height: 4),
            for (final d in n.cemi)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    _Noqte(AppTheme.dermanRengi(d.sira)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        d.ad,
                        style: tema.bodyLarge?.copyWith(color: yazi),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text(
                        reqem(d.qaliq),
                        textAlign: TextAlign.right,
                        style: tema.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: yazi,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 60,
                      child: Text(
                        reqem(d.satilib),
                        textAlign: TextAlign.right,
                        style: tema.bodyLarge?.copyWith(color: yazi),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text(
                        reqem(d.resept),
                        textAlign: TextAlign.right,
                        style: tema.bodyLarge?.copyWith(color: yazi),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Noqte extends StatelessWidget {
  final Color reng;
  const _Noqte(this.reng);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: reng, shape: BoxShape.circle),
    );
  }
}

class _NoqteKarti extends StatelessWidget {
  final StokNoqte p;
  final int regionId;
  final String? ay;
  final VoidCallback onTap;
  final VoidCallback onTarixceQayit;
  final void Function(NoqteDerman)? onBildir;
  const _NoqteKarti({
    required this.p,
    required this.regionId,
    required this.ay,
    required this.onTap,
    required this.onTarixceQayit,
    this.onBildir,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(p.ad, style: tema.titleMedium)),
                  IconButton(
                    tooltip: t('qeyd_tarixcesi'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.history, size: 20),
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TarixceEkrani(
                            regionId: regionId,
                            noqteId: p.id,
                            ilkinAy: ay,
                            basliq: p.ad,
                          ),
                        ),
                      );
                      onTarixceQayit();
                    },
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      p.novu == 'depo'
                          ? Icons.warehouse_outlined
                          : Icons.local_pharmacy_outlined,
                      size: 16,
                    ),
                    label: Text(p.novu == 'depo' ? t('depo') : t('aptek')),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const _SutunBasliqi(),
              const Divider(height: 12),
              for (final d in p.dermanlar) ...[
                _DermanSetri(d: d),
                if (d.status != 'normal' && onBildir != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => onBildir!(d),
                      icon: const Icon(
                        Icons.notification_add_outlined,
                        size: 18,
                      ),
                      label: Text(t('bildir')),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DermanSetri extends StatelessWidget {
  final NoqteDerman d;
  const _DermanSetri({required this.d});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    final nisanRengi = switch (d.status) {
      'az' => AppTheme.azQalib,
      'sifir' => AppTheme.bitib,
      _ => null,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          _Noqte(AppTheme.dermanRengi(d.sira)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.ad, style: tema.bodyLarge),
                if (nisanRengi != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        d.status == 'az'
                            ? Icons.warning_amber_rounded
                            : Icons.error_outline,
                        size: 14,
                        color: nisanRengi,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        d.status == 'az' ? t('az_qalib') : t('qaliq_yoxdur'),
                        style: tema.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              reqem(d.qaliq),
              textAlign: TextAlign.right,
              style: tema.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
          SizedBox(
            width: 60,
            child: Text(
              reqem(d.satilib),
              textAlign: TextAlign.right,
              style: tema.bodyLarge,
            ),
          ),
          SizedBox(
            width: 56,
            child: Text(
              reqem(d.resept),
              textAlign: TextAlign.right,
              style: tema.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}
