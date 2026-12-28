import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medstock_app/auth_service.dart';
import 'package:medstock_app/charts_screen.dart';
import 'package:medstock_app/l10n.dart';
import 'package:medstock_app/profile_screen.dart';
import 'package:medstock_app/report_screen.dart';
import 'package:medstock_app/stock_screen.dart';
import 'package:medstock_app/theme/app_theme.dart';
import 'package:medstock_app/widgets/state_widgets.dart';

http.Response jsonResponse(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Refresh preserves drafts during slow requests and failures', (
    tester,
  ) async {
    var calls = 0;
    var fail = false;
    Completer<int>? pending;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncGorunus<int>(
            yukle: () async {
              calls++;
              if (fail) throw StateError('Unavailable');
              return pending == null ? 1 : await pending.future;
            },
            qur: (context, data) =>
                Column(children: [Text('$data'), const TextField()]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'unsaved draft');
    pending = Completer<int>();
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(calls, 2);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('unsaved draft'), findsOneWidget);
    await tester.pump(const Duration(seconds: 40));
    expect(calls, 2);
    pending.complete(2);
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('unsaved draft'), findsOneWidget);
    fail = true;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('unsaved draft'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Hidden tabs, covered routes and paused apps do not poll', (
    tester,
  ) async {
    var visible = true;
    var calls = 0;
    late StateSetter change;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return TickerMode(
                enabled: visible,
                child: AsyncGorunus<int>(
                  yukle: () async => ++calls,
                  qur: (context, data) => Text('$data'),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    change(() => visible = false);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 31));
    expect(calls, 1);
    change(() => visible = true);
    await tester.pumpAndSettle();
    expect(calls, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 31));
    expect(calls, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(calls, 3);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Other screen')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 31));
    expect(calls, 3);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(calls, 4);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Stock refreshes reference names and retains valid filters', (
    tester,
  ) async {
    var stage = 0;
    final queries = <Map<String, String>>[];
    final now = DateTime.now();
    final previous = DateTime(now.year, now.month - 1);
    final month =
        '${previous.year}-${previous.month.toString().padLeft(2, '0')}';
    final from = '$month-01';
    final ayinSonu = DateTime(now.year, now.month, 0).day;
    final to = '$month-${ayinSonu.toString().padLeft(2, '0')}';
    Map<String, dynamic> point(int id, String ad) => {
      'id': id,
      'ad': ad,
      'novu': 'aptek',
      'unvan': null,
      'dermanlar': [
        {
          'medicine_id': 1,
          'ad': 'Point medicine',
          'sira': 0,
          'qaliq': 10,
          'daxilolma': 10,
          'satilib': 0,
          'resept': 0,
          'status': 'normal',
        },
      ],
    };
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/regions':
          return jsonResponse([
            {'id': 1, 'ad': 'First region'},
            if (stage < 2)
              {'id': 2, 'ad': stage == 0 ? 'Old region' : 'Updated region'},
          ]);
        case '/medicines':
          return jsonResponse([
            if (stage < 2)
              {
                'id': 1,
                'ad': stage == 0 ? 'Old medicine' : 'Updated medicine',
                'sira': 0,
              },
            if (stage > 0) {'id': 2, 'ad': 'New medicine', 'sira': 1},
          ]);
        case '/stock':
          queries.add(request.url.queryParameters);
          return jsonResponse({
            'ay': null,
            'from': request.url.queryParameters['from'],
            'to': request.url.queryParameters['to'],
            'kesim': request.url.queryParameters['to'],
            'cari_ay': false,
            'asagi_hedd': 20,
            'cemi': [],
            'noqteler': [
              if (stage == 0) point(1, 'Old point'),
              if (stage == 1) point(1, 'Updated point'),
              if (stage >= 2) point(2, 'New point'),
            ],
          });
        default:
          throw StateError('Unexpected request: ${request.url.path}');
      }
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const StokEkrani()),
      );
      await tester.pumpAndSettle();
      DropdownMenu<int> region() => tester.widget<DropdownMenu<int>>(
        find.byWidgetPredicate(
          (w) =>
              w is DropdownMenu<int> &&
              w.label is Text &&
              (w.label as Text).data == t('region'),
        ),
      );
      DropdownMenu<int> medicine() => tester.widget<DropdownMenu<int>>(
        find.byWidgetPredicate(
          (w) =>
              w is DropdownMenu<int> &&
              w.label is Text &&
              (w.label as Text).data == t('derman'),
        ),
      );
      region().onSelected!(2);
      medicine().onSelected!(1);
      await tester.tap(find.text(t('kecen_ay')));
      await tester.pumpAndSettle();
      stage = 1;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(region().initialSelection, 2);
      expect(medicine().initialSelection, 1);
      expect(region().dropdownMenuEntries.last.label, 'Updated region');
      expect(
        medicine().dropdownMenuEntries.map((e) => e.label),
        containsAll(['Updated medicine', 'New medicine']),
      );
      // N3: admin tərəfindən yenilənən/deaktiv edilən aptek dərhal əks olunur
      expect(find.text('Updated point'), findsOneWidget);
      expect(find.text('Old point'), findsNothing);
      expect(queries.last, {
        'region': '2',
        'from': from,
        'to': to,
        'medicine': '1',
      });
      stage = 2;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(region().initialSelection, 1);
      expect(medicine().initialSelection, 0);
      // N3: deaktiv edilən aptek siyahıdan çıxır
      expect(find.text('Updated point'), findsNothing);
      expect(find.text('New point'), findsOneWidget);
      expect(queries.last, {'region': '1', 'from': from, 'to': to});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets(
    'Report refresh retains unsaved quantities and removes inactive references',
    (tester) async {
      var changed = false;
      var submitted = false;
      List<Map<String, int>> rows = [];
      Map<String, dynamic>? saved;
      final now = DateTime.now();
      final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
      Map<String, dynamic> report() => {
        'id': 1,
        'ay': month,
        'status': submitted ? 'gonderildi' : 'qaralama',
        'menecer_serhi': null,
        'redakte_oluna_biler': !submitted,
        'setirler': rows,
      };
      final client = MockClient((request) async {
        if (request.url.path == '/reports/monthly/1' &&
            request.method == 'PUT') {
          saved = jsonDecode(request.body) as Map<String, dynamic>;
          rows = (saved!['setirler'] as List)
              .map((r) => Map<String, int>.from(r as Map))
              .toList();
          return jsonResponse(report());
        }
        switch (request.url.path) {
          case '/reports/monthly':
            return jsonResponse(report());
          case '/doctors':
            return jsonResponse([
              {
                'id': 1,
                'ad': changed ? 'Renamed doctor' : 'Doctor one',
                'clinic_id': 1,
                'clinic_ad': 'Clinic',
              },
              {
                'id': changed ? 3 : 2,
                'ad': changed ? 'New doctor' : 'Inactive doctor',
                'clinic_id': 1,
                'clinic_ad': 'Clinic',
              },
            ]);
          case '/medicines':
            return jsonResponse([
              {
                'id': 1,
                'ad': changed ? 'Renamed medicine' : 'Medicine',
                'sira': 0,
              },
              if (changed) {'id': 2, 'ad': 'New medicine', 'sira': 1},
            ]);
          default:
            throw StateError('Unexpected request: ${request.url.path}');
        }
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: HesabatEkrani()),
          ),
        );
        await tester.pumpAndSettle();
        tester
            .widget<SayDuzenle>(find.byKey(const ValueKey('1:1')))
            .onChanged(7);
        tester
            .widget<SayDuzenle>(find.byKey(const ValueKey('2:1')))
            .onChanged(4);
        await tester.pump();
        changed = true;
        await tester.pump(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        expect(find.text('Renamed doctor'), findsOneWidget);
        expect(find.text('Inactive doctor'), findsNothing);
        expect(
          tester.widget<SayDuzenle>(find.byKey(const ValueKey('1:1'))).deyer,
          7,
        );
        expect(
          tester.widget<SayDuzenle>(find.byKey(const ValueKey('3:1'))).deyer,
          0,
        );
        await tester.tap(find.text(t('Yadda saxla')));
        await tester.pumpAndSettle();
        expect(saved!['setirler'], [
          {'doctor_id': 1, 'medicine_id': 1, 'say': 7},
        ]);
        submitted = true;
        await tester.pump(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<SayDuzenle>(find.byType(SayDuzenle))
              .every((w) => !w.aktiv),
          isTrue,
        );
        expect(find.text(t('Yadda saxla')), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets('Charts refresh renamed regions and clear revoked selections', (
    tester,
  ) async {
    var stage = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/regions') {
        return jsonResponse(
          stage == 2
              ? []
              : [
                  {'id': 1, 'ad': stage == 0 ? 'Old region' : 'New region'},
                ],
        );
      }
      if (request.url.path == '/reports/summary') {
        return jsonResponse({
          'ay': request.url.queryParameters['month'],
          'cemi': 0,
          'evvelki_cemi': 0,
          'dermanlar': [],
          'hekimler': [],
          'son_6_ay': [],
        });
      }
      throw StateError('Unexpected request');
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light(), home: const QrafiklerEkrani()),
      );
      await tester.pumpAndSettle();
      tester
          .widget<DropdownMenu<int>>(find.byType(DropdownMenu<int>))
          .onSelected!(1);
      await tester.pumpAndSettle();
      stage = 1;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      var menu = tester.widget<DropdownMenu<int>>(
        find.byType(DropdownMenu<int>),
      );
      expect(menu.initialSelection, 1);
      expect(menu.dropdownMenuEntries.last.label, 'New region');
      stage = 2;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      menu = tester.widget<DropdownMenu<int>>(find.byType(DropdownMenu<int>));
      expect(menu.initialSelection, 0);
      expect(menu.dropdownMenuEntries, hasLength(1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets('Profile refreshes admin changed identity, regions and manager', (
    tester,
  ) async {
    var changed = false;
    final client = MockClient((request) async {
      if (request.url.path == '/me') {
        return jsonResponse({
          'ad': 'Updated representative',
          'rol': 'representative',
          'login': 'rep1',
          'regionlar': ['Updated region'],
        });
      }
      if (request.url.path == '/stock-requests/options') {
        return jsonResponse({
          'manager_ad': changed ? 'Updated manager' : 'Old manager',
        });
      }
      throw StateError('Unexpected request');
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: ProfilEkrani(
              session: Session(
                ad: 'Old representative',
                rol: 'representative',
                login: 'rep1',
                regionlar: ['Old region'],
              ),
              onLogout: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      changed = true;
      await tester.pump(const Duration(seconds: 30));
      await tester.pumpAndSettle();
      expect(find.text('Updated representative'), findsOneWidget);
      expect(find.text('Updated manager'), findsOneWidget);
      expect(find.text('Old representative'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Updated region'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Updated region'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });
}
