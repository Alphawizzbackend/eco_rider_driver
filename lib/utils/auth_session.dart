import 'dart:convert';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'common.dart';
import 'constant.dart';
import 'test_otp.dart';

/// The login token of the driver. Both login methods give the same kind of token.
/// It is kept in the secure storage of the phone, never in the normal settings.
class AuthSession {
  static const _storage = FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));
  static const _key = 'driver_token';

  static String? _token;
  static String? get token => _token;

  /// Opens the login page with a message. Set in main.dart.
  static void Function(String message)? onEnded;

  /// Opens the profile page, because the profile was rejected. Set in main.dart.
  static void Function()? onRejected;

  static Future<void> load() async {
    try {
      _token = await _storage.read(key: _key);
    } catch (_) {
      // For example after a restore on a new phone: the old key cannot be read.
      _token = null;
      try {
        await _storage.deleteAll();
      } catch (_) {}
    }
  }

  static Future<void> save(String token) async {
    _token = token;
    try {
      await _storage.write(key: _key, value: token);
    } catch (e) {
      // The login still works until the app is closed.
      debugPrint('token not stored: ${e.runtimeType}');
    }
  }

  static Future<void> clear() async {
    _token = null;
    try {
      await _storage.delete(key: _key);
    } catch (_) {}
  }

  /// The server does not accept [usedToken] any more.
  static Future<void> _ended(String usedToken, String message) async {
    if (_token != usedToken) return; // already logged out, or logged in again
    await clear();
    await App.init();
    await App.localStorage.clear();
    curUserId = null;
    onEnded?.call(message);
  }

  static Future<void> _rejected(String usedToken) async {
    await App.init();
    if (_token != usedToken || App.localStorage.getString('userId') == null) {
      return; // the profile page is already open
    }
    await App.localStorage.remove('userId');
    await App.localStorage.setString('userProfileId', curUserId.toString());
    onRejected?.call();
  }
}

/// Adds the login token to every request to our own server, and only there.
/// main.dart makes this the client of all http calls in the app.
class AuthClient extends http.BaseClient {
  AuthClient(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (TestOtp.enabled && request.url.toString().startsWith(serverRoot)) {
      request.headers['X-Test-Otp-Key'] = TestOtp.key;
    }
    final token = AuthSession.token;
    if (token == null) return _inner.send(request);
    final attach = request.url.toString().startsWith(serverRoot) &&
        !request.headers.containsKey('Authorization');
    if (attach) request.headers['Authorization'] = 'Bearer $token';

    final response = await _inner.send(request);
    if (!attach || (response.statusCode != 401 && response.statusCode != 403)) {
      return response;
    }

    final bytes = await response.stream.toBytes();
    try {
      final data = jsonDecode(utf8.decode(bytes));
      if (data is Map && data['auth_error'] != null) {
        if (response.statusCode == 401) {
          await AuthSession._ended(token, data['message'].toString());
        } else if (data['auth_error'] == 'rejected') {
          await AuthSession._rejected(token);
        }
      }
    } on FormatException {
      // Not an answer of our API: leave it to the caller.
    }
    return http.StreamedResponse(http.ByteStream.fromBytes(bytes),
        response.statusCode,
        contentLength: bytes.length,
        request: response.request,
        headers: response.headers,
        isRedirect: response.isRedirect,
        persistentConnection: response.persistentConnection,
        reasonPhrase: response.reasonPhrase);
  }

  @override
  void close() => _inner.close();
}

Future<String> currentDeviceId() async {
  try {
    final info = await DeviceInfoPlugin()
        .androidInfo
        .timeout(const Duration(seconds: 3));
    return info.id;
  } catch (_) {
    return '';
  }
}
