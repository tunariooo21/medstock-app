import 'l10n.dart' hide ayAdi;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_service.dart';
import 'internet_veziyyeti.dart';

class ApiException implements Exception {
  final int? kod;
  final String mesaj;
  final bool oflayn;
  ApiException(this.mesaj, {this.kod, this.oflayn = false});
}

class ApiClient {
  /// 401 gələndə (token yoxdur və ya vaxtı bitib) çağırılır:
  /// tətbiq giriş ekranına qayıdır.
  static VoidCallback? sessiyaBitdi;

  static const _limit = Duration(seconds: 90);

  static Future<Map<String, String>> _basliqlar() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  /// Xəta cavabını istifadəçi üçün təmiz, lokal mətnə çevirir.
  /// Texniki status kodları və naməlum server mətnləri göstərilmir.
  static String _xetaMetni(int status, dynamic govde) {
    if (status < 500 && govde is Map && govde['detail'] is String) {
      final detail = govde['detail'] as String;
      if (L10n.bilinir(detail)) return t(detail);
    }
    if (status >= 500) {
      return t('Server xətası. Bir az sonra yenidən cəhd et.');
    }
    if (status == 422) return t('Məlumatlar düzgün deyil');
    return t('Sorğu yerinə yetirilmədi');
  }

  static Future<dynamic> _icra(
    Future<http.Response> Function(Map<String, String> basliqlar) sorgu,
  ) async {
    final http.Response res;
    try {
      res = await sorgu(await _basliqlar()).timeout(_limit);
    } on TimeoutException {
      throw ApiException(t('Serverlə əlaqə qurulmadı'));
    } catch (_) {
      InternetVeziyyeti.qeydEt(true);
      throw ApiException(t('İnternet bağlantısı yoxdur'), oflayn: true);
    }
    InternetVeziyyeti.qeydEt(false);

    dynamic govde;
    try {
      final metn = utf8.decode(res.bodyBytes);
      govde = metn.isEmpty ? null : jsonDecode(metn);
    } catch (_) {
      govde = null;
    }

    if (res.statusCode >= 200 && res.statusCode < 300) return govde;

    if (res.statusCode == 401) {
      sessiyaBitdi?.call();
      throw ApiException(t('Sessiya bitib, yenidən daxil ol'), kod: 401);
    }

    throw ApiException(_xetaMetni(res.statusCode, govde), kod: res.statusCode);
  }

  static Future<dynamic> get(String yol) =>
      _icra((h) => http.get(Uri.parse('$baseUrl$yol'), headers: h));

  static Future<dynamic> put(String yol, Object govde) => _icra(
    (h) => http.put(
      Uri.parse('$baseUrl$yol'),
      headers: h,
      body: jsonEncode(govde),
    ),
  );

  static Future<dynamic> delete(String yol) =>
      _icra((h) => http.delete(Uri.parse('$baseUrl$yol'), headers: h));

  /// Fayl yükləmək (Excel ixracı): JSON yox, xam baytlar qaytarır.
  static Future<Uint8List> baytYukle(String yol) async {
    final http.Response res;
    try {
      res = await http
          .get(Uri.parse('$baseUrl$yol'), headers: await _basliqlar())
          .timeout(_limit);
    } on TimeoutException {
      throw ApiException(t('Serverlə əlaqə qurulmadı'));
    } catch (_) {
      InternetVeziyyeti.qeydEt(true);
      throw ApiException(t('İnternet bağlantısı yoxdur'), oflayn: true);
    }
    InternetVeziyyeti.qeydEt(false);
    if (res.statusCode >= 200 && res.statusCode < 300) return res.bodyBytes;
    if (res.statusCode == 401) {
      sessiyaBitdi?.call();
      throw ApiException(t('Sessiya bitib, yenidən daxil ol'), kod: 401);
    }
    dynamic govde;
    try {
      govde = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      govde = null;
    }
    throw ApiException(_xetaMetni(res.statusCode, govde), kod: res.statusCode);
  }

  static Future<dynamic> post(String yol, [Object? govde]) => _icra(
    (h) => http.post(
      Uri.parse('$baseUrl$yol'),
      headers: h,
      body: govde == null ? null : jsonEncode(govde),
    ),
  );
}
