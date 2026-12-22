import 'l10n.dart' hide ayAdi;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'api_client.dart';
import 'format.dart';
import 'history_service.dart';
import 'report_screen.dart' show ayAdi;
import 'theme/app_theme.dart';
import 'widgets/state_widgets.dart';

List<String> _sonAylar(int say) {
  final indi = DateTime.now();
  final netice = <String>[];
  for (var i = 0; i < say; i++) {
    final d = DateTime(indi.year, indi.month - i, 1);
    netice.add('${d.year}-${d.month.toString().padLeft(2, '0')}');
  }
  return netice;
}

String _gosterVaxt(String? iso) {
  if (iso == null) return '';
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  return '${tarixDtGoster(d)} ${vaxtGoster(d)}';
}

class _NovGorunus {
  final IconData ikon;
  final Color reng;
  final String ad;
  const _NovGorunus(this.ikon, this.reng, this.ad);
}

_NovGorunus _novGorunus(String novu) => switch (novu) {
  'satis' => _NovGorunus(
    Icons.shopping_cart_outlined,
    Color(0xFF2979D6),
    t('Satış'),
  ),
  'geri_qaytarma' => _NovGorunus(
    Icons.undo_rounded,
    Color(0xFF17B07A),
    t('Geri qaytarma'),
  ),
  'daxilolma' => _NovGorunus(
    Icons.move_to_inbox_outlined,
    Color(0xFF8E5BD6),
    t('Daxilolma'),
  ),
  _ => _NovGorunus(Icons.description_outlined, Color(0xFFEF6A35), t('Resept')),
};

/// Bir nöqtənin (və ya bütün regionun) qeyd tarixçəsi.
class TarixceEkrani extends StatefulWidget {
  final int regionId;
  final int? noqteId;
  final String? ilkinAy;
  final String basliq;
  const TarixceEkrani({
    super.key,
    required this.regionId,
    this.noqteId,
    this.ilkinAy,
    required this.basliq,
  });

  @override
  State<TarixceEkrani> createState() => _TarixceEkraniState();
}

class _TarixceEkraniState extends State<TarixceEkrani> {
  final _aylar = _sonAylar(12);
  late String? _ay = widget.ilkinAy;
  String? _novu; // null = hamısı
  int _acar = 0;
  bool _ixracGetdirir = false;

  Future<List<TarixceQeyd>> _yukle() => TarixceServisi.yukle(
    region: widget.regionId,
    noqteId: widget.noqteId,
    ay: _ay,
    novu: _novu,
  );

  Future<void> _ixrac() async {
    setState(() => _ixracGetdirir = true);
    try {
      final baytlar = await TarixceServisi.ixrac(
        region: widget.regionId,
        ay: _ay,
      );
      final faylAdi =
          'medstock-satis-${widget.regionId}-${_ay ?? 'butun'}.xlsx';
      if (kIsWeb) {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                baytlar,
                name: faylAdi,
                mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              ),
            ],
            fileNameOverrides: [faylAdi],
          ),
        );
      } else {
        final qovluq = await getTemporaryDirectory();
        final yol = '${qovluq.path}/$faylAdi';
        final fayl = XFile.fromData(baytlar, name: faylAdi);
        await fayl.saveTo(yol);
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile(
                yol,
                name: faylAdi,
                mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
              ),
            ],
            text: t('satis_excel_basliq'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${t('Excel faylı hazırlanmadı')}: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _ixracGetdirir = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.basliq),
        actions: [
          if (_ixracGetdirir)
            const Padding(
              padding: EdgeInsets.only(right: 20),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              tooltip: t('satis_excel_ixrac'),
              icon: const Icon(Icons.download_outlined),
              onPressed: _ixrac,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              t('satis_excel_izah'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          SizedBox(
            height: 46,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final secim in <(String?, String)>[
                  (null, t('Hamısı')),
                  ('satis', t('Satış')),
                  ('geri_qaytarma', t('Geri qaytarma')),
                  ('daxilolma', t('Daxilolma')),
                  ('resept', t('Resept')),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(secim.$2),
                      selected: _novu == secim.$1,
                      onSelected: (_) => setState(() => _novu = secim.$1),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: DropdownMenu<String?>(
              key: ValueKey('month-${Localizations.localeOf(context)}'),
              initialSelection: _ay,
              label: Text(t('Ay')),
              expandedInsets: EdgeInsets.zero,
              requestFocusOnTap: false,
              dropdownMenuEntries: [
                DropdownMenuEntry(value: null, label: t('Bütün aylar')),
                for (final a in _aylar)
                  DropdownMenuEntry(value: a, label: ayAdi(a)),
              ],
              onSelected: (v) => setState(() => _ay = v),
            ),
          ),
          Expanded(
            child: AsyncGorunus<List<TarixceQeyd>>(
              key: ValueKey(
                '${widget.regionId}|${widget.noqteId}|$_ay|$_novu|$_acar',
              ),
              yukle: _yukle,
              bosdur: (s) => s.isEmpty,
              bosIkon: Icons.history,
              bosMetn: t('Bu filtr üzrə qeyd tapılmadı'),
              qur: (context, siyahi) => RefreshIndicator(
                onRefresh: () async => setState(() => _acar++),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: siyahi.length,
                  itemBuilder: (context, i) => _QeydKarti(
                    q: siyahi[i],
                    onDeyisiklik: () => setState(() => _acar++),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QeydKarti extends StatelessWidget {
  final TarixceQeyd q;
  final VoidCallback onDeyisiklik;
  const _QeydKarti({required this.q, required this.onDeyisiklik});

  Future<void> _detayAc(BuildContext context) async {
    final deyisdi = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DetayVereq(q: q),
    );
    if (deyisdi == true) onDeyisiklik();
  }

  @override
  Widget build(BuildContext context) {
    final nov = _novGorunus(q.novu);
    final tema = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _detayAc(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: nov.reng.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(nov.ikon, size: 20, color: nov.reng),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(q.derman, style: tema.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      [
                        nov.ad,
                        q.pointAd,
                        tarixGoster(q.tarix),
                        if (q.userAd != null) q.userAd!,
                      ].join(' · '),
                      style: tema.bodySmall,
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    reqem(q.say),
                    style: tema.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (q.eksQeyddir)
                    Text(
                      t('Əks qeyd'),
                      style: tema.labelSmall?.copyWith(
                        color: AppTheme.esas(context),
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else if (q.esasVerilib)
                    Text(
                      t('Əks olunub'),
                      style: tema.labelSmall?.copyWith(
                        color: AppTheme.kicik(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              if (q.eksEdileBiler)
                _EksDugmesi(q: q, onDeyisiklik: onDeyisiklik),
            ],
          ),
        ),
      ),
    );
  }
}

class _EksDugmesi extends StatelessWidget {
  final TarixceQeyd q;
  final VoidCallback onDeyisiklik;
  const _EksDugmesi({required this.q, required this.onDeyisiklik});

  Future<void> _eksAc(BuildContext context) async {
    final deyisdi = await showDialog<bool>(
      context: context,
      builder: (_) => _EksPencere(q: q),
    );
    if (deyisdi == true) onDeyisiklik();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: t('Əks etdir'),
      icon: const Icon(Icons.undo_rounded, size: 20),
      onPressed: () => _eksAc(context),
    );
  }
}

class _EksPencere extends StatefulWidget {
  final TarixceQeyd q;
  const _EksPencere({required this.q});

  @override
  State<_EksPencere> createState() => _EksPencereState();
}

class _EksPencereState extends State<_EksPencere> {
  final _sebeb = TextEditingController();
  bool _gonderilir = false;
  String? _xeta;

  @override
  void dispose() {
    _sebeb.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    final sebeb = _sebeb.text.trim();
    if (sebeb.isEmpty) {
      setState(() => _xeta = t('Səbəb məcburidir'));
      return;
    }
    setState(() {
      _gonderilir = true;
      _xeta = null;
    });
    try {
      await TarixceServisi.reverse(widget.q, sebeb: sebeb);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      messenger.showSnackBar(SnackBar(content: Text(t('Qeyd əks etdirildi'))));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _gonderilir = false;
          _xeta = e.mesaj;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _gonderilir = false;
          _xeta = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(t('Qeydi əks etdir?')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.q.derman} · ${widget.q.pointAd} · ${reqem(widget.q.say)} ${t('eded')} (${tarixGoster(widget.q.tarix)})',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppTheme.kicik(context)),
          ),
          const SizedBox(height: 12),
          Text(t('əks_izah')),
          const SizedBox(height: 12),
          TextField(
            controller: _sebeb,
            maxLength: 300,
            autofocus: true,
            enabled: !_gonderilir,
            decoration: InputDecoration(
              labelText: t('Səbəb'),
              border: const OutlineInputBorder(),
            ),
          ),
          if (_xeta != null) ...[
            const SizedBox(height: 4),
            Text(
              _xeta!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _gonderilir ? null : () => Navigator.pop(context),
          child: Text(t('Ləğv et')),
        ),
        FilledButton(
          onPressed: _gonderilir ? null : _gonder,
          child: _gonderilir
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(t('Əks etdir')),
        ),
      ],
    );
  }
}

/// Qeydin tam məlumatı və audit tarixçəsi.
class _DetayVereq extends StatelessWidget {
  final TarixceQeyd q;
  const _DetayVereq({required this.q});

  @override
  Widget build(BuildContext context) {
    final nov = _novGorunus(q.novu);
    final tema = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(nov.ikon, color: nov.reng),
              const SizedBox(width: 8),
              Text(nov.ad, style: tema.titleLarge),
            ],
          ),
          const SizedBox(height: 12),
          _Setir(t('Dərman'), q.derman),
          _Setir(t('Aptek/Depo'), q.pointAd),
          _Setir(t('Say'), reqem(q.say)),
          _Setir(t('Tarix'), tarixGoster(q.tarix)),
          if (q.eksQeyddir) _Setir(t('Əsas qeyd'), '#${q.esasId}'),
          if (q.esasVerilib) _Setir(t('Vəziyyət'), t('Əks olunub')),
          if (q.sebeb != null && q.sebeb!.isNotEmpty)
            _Setir(t('Səbəb'), q.sebeb!),
          if (q.hekim != null) _Setir(t('Həkim'), q.hekim!),
          if (q.userAd != null) _Setir(t('Əlavə edən'), q.userAd!),
          const SizedBox(height: 12),
          Text(t('Dəyişiklik tarixçəsi'), style: tema.titleSmall),
          const SizedBox(height: 4),
          FutureBuilder<List<AuditQeyd>>(
            future: TarixceServisi.audit(q),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final auditlar = snap.data ?? [];
              if (auditlar.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    t('Dəyişiklik edilməyib'),
                    style: tema.bodySmall?.copyWith(
                      color: AppTheme.kicik(context),
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final a in auditlar)
                    Builder(
                      builder: (context) {
                        final (ikon, reng, etiket) = switch (a.action) {
                          'reverse' => (
                            Icons.undo_rounded,
                            AppTheme.azQalib,
                            t('Əks etdirilib'),
                          ),
                          'delete' => (
                            Icons.delete_outline,
                            AppTheme.xeta,
                            t('Silinib'),
                          ),
                          _ => (
                            Icons.edit_outlined,
                            AppTheme.esas(context),
                            t('Düzəliş'),
                          ),
                        };
                        final izah = a.action == 'reverse'
                            ? (a.sonraki?['sebeb'] != null
                                  ? '\n${t('Səbəb')}: ${a.sonraki!['sebeb']}'
                                  : '')
                            : (a.evvelki != null && a.sonraki != null
                                  ? '\n${t('Say')}: ${reqem(a.evvelki!['say'] as num)} → ${reqem(a.sonraki!['say'] as num)}'
                                  : '');
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(ikon, size: 18, color: reng),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '$etiket'
                                  '${a.userAd != null ? ' · ${a.userAd}' : ''}'
                                  '${_gosterVaxt(a.createdAt).isNotEmpty ? ' · ${_gosterVaxt(a.createdAt)}' : ''}'
                                  '$izah',
                                  style: tema.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Setir extends StatelessWidget {
  final String ad;
  final String deyer;
  const _Setir(this.ad, this.deyer);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              ad,
              style: tema.bodySmall?.copyWith(color: AppTheme.kicik(context)),
            ),
          ),
          Expanded(child: Text(deyer, style: tema.bodyMedium)),
        ],
      ),
    );
  }
}
