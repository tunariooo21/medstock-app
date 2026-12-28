import 'dart:async';

import 'package:flutter/material.dart';

import '../api_client.dart';
import '../internet_veziyyeti.dart';
import '../l10n.dart';
import '../theme/app_theme.dart';

/// Yüklənir: parıldayan (shimmer) boz skelet kartları.
class YuklenirSkelet extends StatefulWidget {
  final int say;
  const YuklenirSkelet({super.key, this.say = 3});

  @override
  State<YuklenirSkelet> createState() => _YuklenirSkeletState();
}

class _YuklenirSkeletState extends State<YuklenirSkelet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baza = Theme.of(context).colorScheme.surfaceContainerHighest;
    final isiq = Color.alphaBlend(
      Colors.white.withValues(
        alpha: Theme.of(context).brightness == Brightness.dark ? 0.08 : 0.72,
      ),
      baza,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Row(
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Text(t('Yüklənir…'), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
        Expanded(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => ListView.separated(
              padding: const EdgeInsets.all(16),
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.say,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) => Container(
                height: 96,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [baza, isiq, baza],
                    stops: const [0.25, 0.5, 0.75],
                    transform: _SursuyenGradient(_c.value),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Qlobal oflayn zolağı: ekranın ən yuxarısında "İnternet bağlantısı yoxdur".
class InternetYoxdurZolagi extends StatelessWidget {
  const InternetYoxdurZolagi({super.key});

  @override
  Widget build(BuildContext context) {
    final reng = Theme.of(context).colorScheme.error;
    return Material(
      color: reng,
      child: SafeArea(
        bottom: false,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                size: 18,
                color: Colors.white,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t('İnternet bağlantısı yoxdur'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SursuyenGradient extends GradientTransform {
  final double faiz;
  const _SursuyenGradient(this.faiz);

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (faiz * 2 - 1), 0, 0);
}

/// Server oyanır: Render pulsuz planında ilk sorğu uzun çəkə bilər.
class ServerOyanirZolagi extends StatelessWidget {
  const ServerOyanirZolagi({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6E8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF3DFC0)),
        ),
        child: Row(
          children: [
            const SizedBox(
              height: 18,
              width: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFB17724),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                t('Server oyanır, bir az gözləyin…'),
                style: const TextStyle(fontSize: 13, color: Color(0xFF8A5D17)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Boşdur: ikon + izah + (istəyə görə) növbəti addım düyməsi.
class BosHal extends StatelessWidget {
  final IconData ikon;
  final String metn;
  final String? duymeAdi;
  final VoidCallback? duymeEmeliyyati;

  const BosHal({
    super.key,
    this.ikon = Icons.inbox_outlined,
    required this.metn,
    this.duymeAdi,
    this.duymeEmeliyyati,
  });

  @override
  Widget build(BuildContext context) {
    return _HalGorunusu(
      ikon: ikon,
      reng: AppTheme.esas(context),
      basliq: metn,
      duymeAdi: duymeAdi,
      duymeEmeliyyati: duymeEmeliyyati,
    );
  }
}

/// Xəta: qısa izah + "Yenidən cəhd et". Texniki xəta mətni göstərilmir.
class XetaHali extends StatelessWidget {
  final String metn;
  final IconData ikon;
  final VoidCallback onYeniden;

  const XetaHali({
    super.key,
    this.metn = 'Məlumat yüklənmədi. Bir az sonra yenidən cəhd et.',
    this.ikon = Icons.error_outline_rounded,
    required this.onYeniden,
  });

  @override
  Widget build(BuildContext context) {
    return _HalGorunusu(
      ikon: ikon,
      reng: Theme.of(context).colorScheme.error,
      basliq: metn,
      duymeAdi: 'Yenidən cəhd et',
      duymeEmeliyyati: onYeniden,
    );
  }
}

class _HalGorunusu extends StatelessWidget {
  final IconData ikon;
  final Color reng;
  final String basliq;
  final String? duymeAdi;
  final VoidCallback? duymeEmeliyyati;

  const _HalGorunusu({
    required this.ikon,
    required this.reng,
    required this.basliq,
    this.duymeAdi,
    this.duymeEmeliyyati,
  });

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: reng.withValues(alpha: 0.10),
                shape: BoxShape.circle,
              ),
              child: Icon(ikon, size: 42, color: reng),
            ),
            const SizedBox(height: 18),
            Text(
              t(basliq),
              textAlign: TextAlign.center,
              style: tema.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            if (duymeAdi != null && duymeEmeliyyati != null) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: duymeEmeliyyati,
                child: Text(t(duymeAdi!)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Dörd halı (yüklənir, server oyanır, xəta, boşdur) bir yerdə idarə edir.
/// Hər ekranda eyni şəkildə istifadə olunacaq.
class CanliYenileme extends StatefulWidget {
  final Future<void> Function() yenile;
  final Widget child;

  const CanliYenileme({super.key, required this.yenile, required this.child});

  @override
  State<CanliYenileme> createState() => _CanliYenilemeState();
}

class _CanliYenilemeState extends State<CanliYenileme>
    with WidgetsBindingObserver {
  Timer? _timer;
  bool _mesgul = false;
  bool _gorunur = false;
  bool _hazir = false;
  bool _onPlanda = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _onPlanda =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _yenile());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final gorunur =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (_hazir && gorunur && !_gorunur) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _yenile());
    }
    _gorunur = gorunur;
    _hazir = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _onPlanda = state == AppLifecycleState.resumed;
    if (_onPlanda) _yenile();
  }

  Future<void> _yenile() async {
    if (!mounted || !_gorunur || !_onPlanda || _mesgul) return;
    _mesgul = true;
    try {
      await widget.yenile();
    } catch (_) {
      // Avtomatik yenilənmə xətası ekranı pozmamalıdır.
    } finally {
      _mesgul = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AsyncGorunus<T> extends StatefulWidget {
  final Future<T> Function() yukle;
  final Widget Function(BuildContext context, T data) qur;
  final bool Function(T data)? bosdur;
  final String bosMetn;
  final IconData bosIkon;
  final String? bosDuymeAdi;
  final VoidCallback? bosDuymeEmeliyyati;

  /// Bu müddətdən uzun gözləyəndə "Server oyanır" zolağı göstərilir.
  final Duration serverOyanirGecikmesi;

  /// TT: gözləmə müddəti 90 saniyə.
  final Duration umumiLimit;

  const AsyncGorunus({
    super.key,
    required this.yukle,
    required this.qur,
    this.bosdur,
    this.bosMetn = 'Hələ qeyd yoxdur',
    this.bosIkon = Icons.inbox_outlined,
    this.bosDuymeAdi,
    this.bosDuymeEmeliyyati,
    this.serverOyanirGecikmesi = const Duration(seconds: 5),
    this.umumiLimit = const Duration(seconds: 90),
  });

  @override
  State<AsyncGorunus<T>> createState() => _AsyncGorunusState<T>();
}

class _AsyncGorunusState<T> extends State<AsyncGorunus<T>> {
  late Future<T> _future;
  T? _melumat;
  bool _yuklenir = false;
  Timer? _timer;
  bool _oyanir = false;
  bool _oflaynXeta = false;

  @override
  void initState() {
    super.initState();
    InternetVeziyyeti.oflayn.addListener(_internetDeyisdi);
    _basla();
  }

  void _internetDeyisdi() {
    // İnternet qayıtdıqda oflayn səbəbindən yaranmış xətanı avtomatik yenilə.
    if (!InternetVeziyyeti.oflayn.value && _oflaynXeta && mounted) {
      setState(_basla);
    }
  }

  void _basla() {
    _yuklenir = true;
    _oflaynXeta = false;
    _timer?.cancel();
    _oyanir = false;
    _timer = Timer(widget.serverOyanirGecikmesi, () {
      if (mounted) setState(() => _oyanir = true);
    });
    _future = widget.yukle().timeout(widget.umumiLimit).whenComplete(() {
      _yuklenir = false;
      _timer?.cancel();
    });
  }

  Future<void> _yenile() async {
    if (_yuklenir) return;
    setState(_basla);
    await _future.then<void>((_) {}, onError: (Object _, StackTrace _) {});
  }

  @override
  void dispose() {
    InternetVeziyyeti.oflayn.removeListener(_internetDeyisdi);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CanliYenileme(
      yenile: _yenile,
      child: FutureBuilder<T>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              snapshot.hasData) {
            _melumat = snapshot.data;
          }
          if (_melumat == null) {
            if (snapshot.hasError) {
              final xeta = snapshot.error;
              final oflayn = xeta is ApiException && xeta.oflayn;
              _oflaynXeta = oflayn;
              return XetaHali(
                metn: oflayn
                    ? 'İnternet bağlantısı yoxdur'
                    : 'Məlumat yüklənmədi. Bir az sonra yenidən cəhd et.',
                ikon: oflayn
                    ? Icons.wifi_off_rounded
                    : Icons.error_outline_rounded,
                onYeniden: () => setState(_basla),
              );
            }
            return Column(
              children: [
                if (_oyanir) const ServerOyanirZolagi(),
                const Expanded(child: YuklenirSkelet()),
              ],
            );
          }
          final data = _melumat as T;
          if (widget.bosdur?.call(data) ?? false) {
            return BosHal(
              ikon: widget.bosIkon,
              metn: widget.bosMetn,
              duymeAdi: widget.bosDuymeAdi,
              duymeEmeliyyati: widget.bosDuymeEmeliyyati,
            );
          }
          return widget.qur(context, data);
        },
      ),
    );
  }
}
