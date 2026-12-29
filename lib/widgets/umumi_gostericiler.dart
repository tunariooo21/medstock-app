import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../format.dart';
import '../l10n.dart';
import '../summary_models.dart';
import '../theme/app_theme.dart';

/// "Ümumi göstəricilər" kartı: hər dərman üçün cəmi say və keçən aya nisbətən
/// faiz dəyişməsi. Nümayəndənin ana səhifəsində və qrafiklər ekranında istifadə olunur.
class UmumiGostericiler extends StatelessWidget {
  final List<DermanXulase> dermanlar;
  const UmumiGostericiler({super.key, required this.dermanlar});

  @override
  Widget build(BuildContext context) {
    if (dermanlar.isEmpty) return Text(t('Dərman yoxdur'));
    return LayoutBuilder(
      builder: (context, c) {
        final n = math.min(dermanlar.length, 3);
        final eni = (c.maxWidth - 8 * (n - 1)) / n - 0.01;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in dermanlar)
              SizedBox(
                width: eni,
                child: _Gosterici(d: d),
              ),
          ],
        );
      },
    );
  }
}

class _Gosterici extends StatelessWidget {
  final DermanXulase d;
  const _Gosterici({required this.d});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tema = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppTheme.dermanRengi(d.sira),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  d.ad,
                  overflow: TextOverflow.ellipsis,
                  style: tema.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            reqem(d.cemi),
            style: tema.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          _Ferq(faiz: d.ferqFaiz),
        ],
      ),
    );
  }
}

class _Ferq extends StatelessWidget {
  final double? faiz;
  const _Ferq({required this.faiz});

  @override
  Widget build(BuildContext context) {
    final stil = Theme.of(context).textTheme.bodySmall;
    final f = faiz;
    if (f == null) return Text(t('Keçən ay yoxdur'), style: stil);
    if (f == 0) return Text(t('Dəyişməyib'), style: stil);
    final artim = f > 0;
    final reng = artim ? AppTheme.ugur : Colors.red.shade700;
    return Row(
      children: [
        Icon(
          artim ? Icons.arrow_upward : Icons.arrow_downward,
          size: 14,
          color: reng,
        ),
        const SizedBox(width: 2),
        Text(
          faizGoster(f.abs().round()),
          style: stil?.copyWith(color: reng, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
