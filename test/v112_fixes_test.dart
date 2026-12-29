import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medstock_app/app_state.dart';
import 'package:medstock_app/auth_service.dart';
import 'package:medstock_app/charts_screen.dart';
import 'package:medstock_app/format.dart';
import 'package:medstock_app/home_screen.dart';
import 'package:medstock_app/home_service.dart';
import 'package:medstock_app/internet_veziyyeti.dart';
import 'package:medstock_app/l10n.dart';
import 'package:medstock_app/login_screen.dart';
import 'package:medstock_app/notifications_screen.dart';
import 'package:medstock_app/report_screen.dart' hide ayAdi;
import 'package:medstock_app/theme/app_theme.dart';
import 'package:medstock_app/workers_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response jsonResponse(Object data, [int status = 200]) => http.Response(
  jsonEncode(data),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    InternetVeziyyeti.oflayn.value = false;
    await AppState.instance.yukle();
  });

  tearDown(() => InternetVeziyyeti.oflayn.value = false);

  test('Login 429 shows the 3-minute lockout message, not offline', () async {
    const mesaj = 'Çox giriş cəhdi, zəhmət olmasa 3 dəqiqə gözləyin';
    final client = MockClient(
      (_) async => jsonResponse({'detail': mesaj}, 429),
    );
    await http.runWithClient(() async {
      try {
        await AuthService.login('rep.tunar', 'wrong');
        fail('AuthException gözlənilirdi');
      } on AuthException catch (e) {
        expect(e.mesaj, mesaj);
        expect(e.oflayn, isFalse);
      }
      expect(InternetVeziyyeti.oflayn.value, isFalse);
    }, () => client);

    await AppState.instance.dilSec(Dil.en);
    expect(t(mesaj), 'Too many login attempts, please wait 3 minutes');
    await AppState.instance.dilSec(Dil.ru);
    expect(
      t(mesaj),
      'Слишком много попыток входа, пожалуйста, подождите 3 минуты',
    );
  });

  testWidgets('Login screen displays the lockout message after 5 wrong tries', (
    tester,
  ) async {
    const mesaj = 'Çox giriş cəhdi, zəhmət olmasa 3 dəqiqə gözləyin';
    var cehd = 0;
    final client = MockClient((_) async {
      cehd++;
      if (cehd <= 4) {
        return jsonResponse({'detail': 'Login və ya şifrə yanlışdır'}, 401);
      }
      return jsonResponse({'detail': mesaj}, 429);
    });
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: LoginScreen(onLoggedIn: (_) {}),
        ),
      );
      for (var i = 0; i < 5; i++) {
        await tester.enterText(find.byType(TextField).at(0), 'rep.tunar');
        await tester.enterText(find.byType(TextField).at(1), 'wrong');
        await tester.tap(find.text(t('Daxil olun')));
        await tester.pumpAndSettle();
      }
      expect(find.text(mesaj), findsOneWidget);
      expect(InternetVeziyyeti.oflayn.value, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  test('Login network failure does not claim there is no internet', () async {
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      throw http.ClientException('XMLHttpRequest error');
    });
    await http.runWithClient(() async {
      try {
        await AuthService.login('rep.tunar', 'pass');
        fail('AuthException gözlənilirdi');
      } on AuthException catch (e) {
        expect(e.mesaj, t('Serverlə əlaqə qurulmadı'));
        expect(e.mesaj, isNot(t('İnternet bağlantısı yoxdur')));
        expect(e.oflayn, isFalse);
      }
      expect(InternetVeziyyeti.oflayn.value, isFalse);
      expect(calls, 2);
    }, () => client);
  });

  testWidgets('Manager worker chart uses a different color for each worker', (
    tester,
  ) async {
    final ay = cariAy();
    final client = MockClient((request) async {
      if (request.url.path == '/regions') {
        return jsonResponse([
          {'id': 1, 'ad': 'Region A'},
        ]);
      }
      if (request.url.path == '/reports/summary') {
        return jsonResponse({
          'ay': ay,
          'cemi': 23,
          'evvelki_cemi': 0,
          'dermanlar': [
            {
              'id': 1,
              'ad': 'Derman A',
              'sira': 0,
              'cemi': 23,
              'evvelki_ay': 0,
              'ferq_faiz': null,
            },
          ],
          'hekimler': [],
          'son_6_ay': [
            {'ay': ay, 'cemi': 23},
          ],
          'iscilar': [
            {'id': 11, 'ad': 'İşçi A', 'cemi': 10},
            {'id': 12, 'ad': 'İşçi B', 'cemi': 8},
            {'id': 13, 'ad': 'İşçi C', 'cemi': 5},
          ],
          'regionlar': [
            {'id': 1, 'ad': 'Region A', 'cemi': 23},
          ],
        });
      }
      throw StateError('Unexpected request: ${request.url.path}');
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: QrafiklerEkrani(menecer: true)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('isci-zolaq-11')),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      final rengler = <Color?>[];
      for (final id in [11, 12, 13]) {
        final qab = tester.widget<Container>(
          find.byKey(ValueKey('isci-zolaq-$id')),
        );
        final dekorasiya = qab.decoration! as BoxDecoration;
        rengler.add(dekorasiya.color);
      }
      expect(rengler, [
        AppTheme.dermanRengi(0),
        AppTheme.dermanRengi(1),
        AppTheme.dermanRengi(2),
      ]);
      expect(rengler.toSet().length, 3);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets('Representative charts no longer shows the indicators card', (
    tester,
  ) async {
    final ay = cariAy();
    final client = MockClient((request) async {
      if (request.url.path == '/regions') {
        return jsonResponse([
          {'id': 1, 'ad': 'Region A'},
        ]);
      }
      if (request.url.path == '/reports/summary') {
        return jsonResponse({
          'ay': ay,
          'cemi': 20,
          'evvelki_cemi': 10,
          'dermanlar': [
            {
              'id': 1,
              'ad': 'Derman A',
              'sira': 0,
              'cemi': 20,
              'evvelki_ay': 10,
              'ferq_faiz': 100.0,
            },
          ],
          'hekimler': [],
          'son_6_ay': [
            {'ay': ay, 'cemi': 20},
          ],
        });
      }
      throw StateError('Unexpected request: ${request.url.path}');
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: QrafiklerEkrani()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(t('Ümumi göstəricilər')), findsNothing);
      expect(find.text(t('Dərman üzrə')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets(
    'Representative home shows the general indicators card at the end',
    (tester) async {
      final ay = cariAy();
      final client = MockClient((request) async {
        switch (request.url.path) {
          case '/regions':
            return jsonResponse([
              {'id': 1, 'ad': 'Region A'},
            ]);
          case '/stock':
            return jsonResponse({
              'ay': ay,
              'cari_ay': true,
              'asagi_hedd': 20,
              'cemi': [
                {
                  'medicine_id': 1,
                  'ad': 'Derman A',
                  'sira': 0,
                  'qaliq': 10,
                  'satilib': 3,
                  'resept': 4,
                },
              ],
              'noqteler': [],
            });
          case '/reports/summary':
            expect(request.url.queryParameters['month'], ay);
            return jsonResponse({
              'ay': ay,
              'cemi': 25,
              'evvelki_cemi': 15,
              'dermanlar': [
                {
                  'id': 1,
                  'ad': 'Derman A',
                  'sira': 0,
                  'cemi': 20,
                  'evvelki_ay': 10,
                  'ferq_faiz': 100.0,
                },
                {
                  'id': 2,
                  'ad': 'Derman B',
                  'sira': 1,
                  'cemi': 5,
                  'evvelki_ay': 10,
                  'ferq_faiz': -50.0,
                },
              ],
              'hekimler': [],
              'son_6_ay': [
                {'ay': ay, 'cemi': 25},
              ],
            });
          default:
            throw StateError('Unexpected request: ${request.url.path}');
        }
      });
      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light(),
            home: const Scaffold(body: AnaSehife(ad: 'Tunar')),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(t('Ümumi göstəricilər')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        final kart = find.ancestor(
          of: find.text(t('Ümumi göstəricilər')),
          matching: find.byType(Card),
        );
        expect(kart, findsOneWidget);
        expect(
          find.descendant(of: kart, matching: find.text('Derman A')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: kart, matching: find.text('Derman B')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: kart, matching: find.text(faizGoster(100))),
          findsOneWidget,
        );
        expect(
          find.descendant(of: kart, matching: find.text(faizGoster(50))),
          findsOneWidget,
        );
        expect(
          find.descendant(of: kart, matching: find.byIcon(Icons.arrow_upward)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: kart,
            matching: find.byIcon(Icons.arrow_downward),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }, () => client);
    },
  );

  testWidgets('Workers list hides the trailing prescription count', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/manager/reports') {
        return jsonResponse({
          'ay': '2026-12',
          'iscilar': [
            {
              'user_id': 2,
              'ad': 'Tunar',
              'hesabat_id': 10,
              'status': 'gonderildi',
              'cemi': 517,
            },
            {
              'user_id': 8,
              'ad': 'Rəsul',
              'hesabat_id': 11,
              'status': 'geri_qaytarildi',
              'cemi': 200,
            },
            {
              'user_id': 5,
              'ad': 'Ayxan',
              'hesabat_id': null,
              'status': 'yoxdur',
              'cemi': null,
            },
          ],
        });
      }
      throw StateError('Unexpected request: ${request.url.path}');
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(body: IscilerEkrani()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tunar'), findsOneWidget);
      expect(find.text('Rəsul'), findsOneWidget);
      expect(find.text('Ayxan'), findsOneWidget);
      expect(find.text('517'), findsNothing);
      expect(find.text('200'), findsNothing);
      expect(find.text(t('resept')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets('Returned report screen no longer shows the manager comment', (
    tester,
  ) async {
    final client = MockClient((request) async {
      switch (request.url.path) {
        case '/reports/monthly':
          return jsonResponse({
            'id': 1,
            'ay': '2026-12',
            'status': 'geri_qaytarildi',
            'menecer_serhi': 'Düzəliş et',
            'redakte_oluna_biler': true,
            'setirler': [],
          });
        case '/doctors':
          return jsonResponse([
            {
              'id': 1,
              'ad': 'Dr A',
              'ixtisas': 'Terapevt',
              'clinic_id': 1,
              'clinic_ad': 'Klinika',
            },
          ]);
        case '/medicines':
          return jsonResponse([
            {'id': 1, 'ad': 'Derman A', 'sira': 0},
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
      expect(find.text(t('Geri qaytarılıb')), findsOneWidget);
      expect(find.textContaining(t('Menecerin şərhi')), findsNothing);
      expect(find.textContaining('Düzəliş et'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });

  testWidgets('Report return comment is delivered as a notification', (
    tester,
  ) async {
    final ay = cariAy();
    var read = false;
    final client = MockClient((request) async {
      if (request.url.path == '/notifications') {
        return jsonResponse({
          'unread': read ? 0 : 1,
          'items': [
            {
              'id': 7,
              'request_id': null,
              'report_id': 3,
              'kind': 'hesabat_geri',
              'message': 'Düzəliş et',
              'created_at': '2026-12-29T10:00:00',
              'read': read,
              'user_ad': 'Tunar',
              'ay': ay,
            },
          ],
        });
      }
      if (request.url.path == '/notifications/7/read' &&
          request.method == 'POST') {
        read = true;
        return jsonResponse({'id': 7, 'read': true});
      }
      throw StateError('Unexpected request: ${request.url.path}');
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: const BildirislerEkrani(menecer: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('${t('Menecerin şərhi')}: Düzəliş et'), findsOneWidget);
      expect(find.text('${t('hesabat')} · ${ayAdi(ay)}'), findsOneWidget);
      await tester.tap(find.byType(ListTile));
      await tester.pumpAndSettle();
      expect(read, isTrue);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('${t('Menecerin şərhi')}: Düzəliş et'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(t('bagla')));
      await tester.pumpAndSettle();
      expect(find.text(t('bildiris_yoxdur')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });
}
