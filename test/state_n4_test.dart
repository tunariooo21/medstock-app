import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:medstock_app/api_client.dart';
import 'package:medstock_app/internet_veziyyeti.dart';
import 'package:medstock_app/l10n.dart';
import 'package:medstock_app/main.dart';
import 'package:medstock_app/widgets/state_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    InternetVeziyyeti.oflayn.value = false;
  });

  tearDown(() => InternetVeziyyeti.oflayn.value = false);

  testWidgets('AsyncGorunus: yüklənir, server oyanır, məlumat', (tester) async {
    final tamam = Completer<String>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncGorunus<String>(
            yukle: () => tamam.future,
            qur: (_, data) => Text('data:$data'),
          ),
        ),
      ),
    );
    expect(find.text(t('Yüklənir…')), findsOneWidget);
    expect(find.text(t('Server oyanır, bir az gözləyin…')), findsNothing);

    await tester.pump(const Duration(seconds: 6));
    expect(find.text(t('Server oyanır, bir az gözləyin…')), findsOneWidget);

    tamam.complete('hazır');
    await tester.pump();
    await tester.pump();
    expect(find.text('data:hazır'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('AsyncGorunus: boşdur halı', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncGorunus<String>(
            yukle: () async => '',
            bosdur: (s) => s.isEmpty,
            bosIkon: Icons.inbox_outlined,
            bosMetn: 'Boşdur',
            qur: (_, data) => Text('data:$data'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Boşdur'), findsOneWidget);
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('AsyncGorunus: xəta və yenidən cəhd', (tester) async {
    var cehd = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncGorunus<String>(
            yukle: () async {
              cehd++;
              if (cehd == 1) throw Exception('boom');
              return 'yenidən';
            },
            qur: (_, data) => Text('data:$data'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(
      find.text(t('Məlumat yüklənmədi. Bir az sonra yenidən cəhd et.')),
      findsOneWidget,
    );
    expect(find.text(t('Yenidən cəhd et')), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);

    await tester.tap(find.text(t('Yenidən cəhd et')));
    await tester.pump();
    await tester.pump();
    expect(find.text('data:yenidən'), findsOneWidget);
    expect(cehd, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Oflayn: banner yuxarıda görünür və xəta yerli mətndir', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => throw http.ClientException('SocketException: Failed host lookup'),
    );
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AsyncGorunus<dynamic>(
              yukle: () => ApiClient.get('/regions'),
              qur: (_, data) => Text('data:$data'),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(InternetVeziyyeti.oflayn.value, isTrue);
      expect(find.text(t('İnternet bağlantısı yoxdur')), findsOneWidget);
      expect(find.text(t('Yenidən cəhd et')), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
    }, () => client);
  });

  testWidgets('MedStockApp: oflayn zolağı ekranın ən yuxarısındadır', (
    tester,
  ) async {
    InternetVeziyyeti.oflayn.value = true;
    await tester.pumpWidget(const MedStockApp());
    await tester.pumpAndSettle();
    expect(find.byType(InternetYoxdurZolagi), findsOneWidget);
    expect(find.text(t('İnternet bağlantısı yoxdur')), findsOneWidget);

    InternetVeziyyeti.oflayn.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(InternetYoxdurZolagi), findsNothing);
  });

  test('ApiClient: texniki xəta mətni və status kodu göstərilmir', () async {
    Future<ApiException> xetaAl(String body, int status) async {
      final client = MockClient(
        (_) async => http.Response.bytes(utf8.encode(body), status),
      );
      try {
        await http.runWithClient(
          () async => ApiClient.get('/yoxlama'),
          () => client,
        );
      } on ApiException catch (e) {
        return e;
      }
      fail('ApiException gözlənilirdi');
    }

    final serverXetasi = await xetaAl(
      '{"detail":"psycopg2.OperationalError at line 42"}',
      500,
    );
    expect(serverXetasi.mesaj, t('Server xətası. Bir az sonra yenidən cəhd et.'));
    expect(serverXetasi.mesaj, isNot(contains('500')));
    expect(serverXetasi.mesaj, isNot(contains('psycopg2')));
    expect(serverXetasi.kod, 500);
    expect(InternetVeziyyeti.oflayn.value, isFalse);

    final namelum = await xetaAl(
      '{"detail":"Traceback (most recent call last)"}',
      400,
    );
    expect(namelum.mesaj, t('Sorğu yerinə yetirilmədi'));
    expect(namelum.mesaj, isNot(contains('Traceback')));

    final melum = await xetaAl('{"detail":"Hesabat tapılmadı"}', 404);
    expect(melum.mesaj, t('Hesabat tapılmadı'));

    final validasiya = await xetaAl(
      '[{"loc":["body","say"],"msg":"Field required"}]',
      422,
    );
    expect(validasiya.mesaj, t('Məlumatlar düzgün deyil'));
    expect(validasiya.mesaj, isNot(contains('loc')));
  });

  test('ApiClient: şəbəkə xətası oflayn qeyd edir, cavab sıfırlayır', () async {
    final qirilan = MockClient(
      (_) async => throw http.ClientException('Failed to fetch'),
    );
    await http.runWithClient(() async {
      try {
        await ApiClient.get('/regions');
        fail('ApiException gözlənilirdi');
      } on ApiException catch (e) {
        expect(e.oflayn, isTrue);
        expect(e.mesaj, t('İnternet bağlantısı yoxdur'));
      }
      expect(InternetVeziyyeti.oflayn.value, isTrue);
    }, () => qirilan);

    final isleyen = MockClient((_) async => http.Response('[]', 200));
    await http.runWithClient(
      () async => ApiClient.get('/regions'),
      () => isleyen,
    );
    expect(InternetVeziyyeti.oflayn.value, isFalse);
  });
}
