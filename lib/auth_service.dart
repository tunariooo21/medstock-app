import 'l10n.dart' hide ayAdi;

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'api_config.dart';

class Session {
  final String ad;
  final String rol;
  final List<String> regionlar;
  final String login;
  final String? email;
  final String? telefon;
  final String? whatsapp;
  final String? photo;

  Session({
    required this.ad,
    required this.rol,
    this.regionlar = const [],
    this.login = '',
    this.email,
    this.telefon,
    this.whatsapp,
    this.photo,
  });

  factory Session.fromJson(Map<String, dynamic> j) => Session(
    ad: j['ad'] as String,
    rol: j['rol'] as String,
    regionlar: List<String>.from(j['regionlar'] ?? []),
    login: (j['login'] ?? '') as String,
    email: j['email'] as String?,
    telefon: j['telefon'] as String?,
    whatsapp: j['whatsapp'] as String?,
    photo: j['photo'] as String?,
  );
}

class AuthException implements Exception {
  final String mesaj;
  AuthException(this.mesaj);
}

class AuthService {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'token';

  static Future<String?> getToken() => _storage.read(key: _tokenKey);

  static Map<String, String> _basliqlar(String token) => {
    'Authorization': 'Bearer $token',
    'Content-Type': 'application/json',
  };

  static String _xetaMetni(http.Response res, String ehtiyat) {
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      if (d is Map && d['detail'] is String) return t(d['detail'] as String);
    } catch (_) {}
    return ehtiyat;
  }

  static Future<Session> _sessiyaAl(String token) async {
    await _storage.write(key: _tokenKey, value: token);
    try {
      final me = await http.get(
        Uri.parse('$baseUrl/me'),
        headers: _basliqlar(token),
      );
      if (me.statusCode == 200) {
        return Session.fromJson(jsonDecode(utf8.decode(me.bodyBytes)));
      }
      if (me.statusCode == 401) {
        await _storage.delete(key: _tokenKey);
        throw AuthException(t('Sessiya bitib, yenidən daxil ol'));
      }
      throw AuthException('${t('Server xətası')} (${me.statusCode})');
    } on AuthException {
      rethrow;
    } catch (_) {
      throw AuthException(t('Serverlə əlaqə qurulmadı'));
    }
  }

  static Future<Session> login(String login, String parol) async {
    final http.Response res;
    try {
      res = await http.post(
        Uri.parse('$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'login': login, 'parol': parol}),
      );
    } catch (_) {
      throw AuthException(t('Serverlə əlaqə qurulmadı'));
    }
    if (res.statusCode == 401) {
      throw AuthException(t('Login və ya şifrə yanlışdır'));
    }
    if (res.statusCode != 200) {
      throw AuthException(
        _xetaMetni(res, '${t('Server xətası')} (${res.statusCode})'),
      );
    }
    final token = jsonDecode(utf8.decode(res.bodyBytes))['token'] as String;
    return _sessiyaAl(token);
  }

  /// Saxlanmış token etibarlıdırsa sessiyanı qaytarır, yoxsa null.
  static Future<Session?> restore() async {
    final token = await getToken();
    if (token == null) return null;
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/me'),
        headers: _basliqlar(token),
      );
      if (res.statusCode == 200) {
        return Session.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
      }
      if (res.statusCode == 401) {
        await _storage.delete(key: _tokenKey);
      }
    } catch (_) {
      // Şəbəkə xətası: token silinmir.
    }
    return null;
  }

  static Future<Session> updateProfile({
    required String ad,
    String? telefon,
    String? whatsapp,
  }) async {
    final token = await getToken();
    if (token == null) {
      throw AuthException(t('Sessiya bitib, yenidən daxil ol'));
    }
    final http.Response res;
    try {
      res = await http.put(
        Uri.parse('$baseUrl/me/profile'),
        headers: _basliqlar(token),
        body: jsonEncode({'ad': ad, 'telefon': telefon, 'whatsapp': whatsapp}),
      );
    } catch (_) {
      throw AuthException(t('Serverlə əlaqə qurulmadı'));
    }
    if (res.statusCode == 200) {
      return Session.fromJson(jsonDecode(utf8.decode(res.bodyBytes)));
    }
    if (res.statusCode == 401) {
      throw AuthException(t('Sessiya bitib, yenidən daxil ol'));
    }
    throw AuthException(_xetaMetni(res, t('Profil yadda saxlanmadı')));
  }

  static Future<void> logout() => _storage.delete(key: _tokenKey);
}
