import 'dart:io';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_socks_proxy/socks_proxy.dart';
import 'package:jiruhub/utils/jiruhub_directory.dart';
import 'package:jiruhub/utils/jiruhub_storage.dart';

late final Dio dio;

class MiruRequest {
  static final _cookieJar = PersistCookieJar(
    ignoreExpires: true,
    storage: FileStorage("${JiruHubDirectory.getDirectory}/.cookies/"),
  );

  static bool _isInitialized = false;

  static Future<void> ensureInitialized() async {
    dio = Dio();
    final cookieManager = CookieManager(_cookieJar);
    dio.interceptors.add(cookieManager);
    refreshProxy();
    _isInitialized = true;
  }

  static refreshProxy() {
    String proxy = "";
    final type = JiruHubStorage.getSetting(SettingKey.proxyType);
    if (type == "DIRECT") {
      proxy = type;
    } else {
      proxy = '$type ${JiruHubStorage.getSetting(SettingKey.proxy)}';
    }

    if (!_isInitialized) {
      SocksProxy.initProxy(proxy: proxy);
      return;
    }
    SocksProxy.setProxy(proxy);
  }

  static Future<void> cleanCookie(String url) async {
    await _cookieJar.delete(Uri.parse(url));
  }

  static Future<void> setCookie(String cookies, String url) async {
    final cookieList = cookies.split(';');
    for (final cookie in cookieList) {
      await _cookieJar.saveFromResponse(
        Uri.parse(url),
        [Cookie.fromSetCookieValue(cookie)],
      );
    }
  }

  static Future<String> getCookie(String url) async {
    final cookies = await _cookieJar.loadForRequest(Uri.parse(url));
    return cookies.map((e) => e.toString()).join(';');
  }

  /// Carga cookies desde un archivo en formato Netscape (cookies.txt)
  /// y las guarda en el cookie jar para el dominio especificado.
  static Future<int> loadNetscapeCookieFile(String filePath) async {
    final file = File(filePath);
    if (!file.existsSync()) return -1;

    final lines = await file.readAsLines();
    int count = 0;

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
      if (trimmed.startsWith('//')) continue;

      final parts = trimmed.split('\t');
      if (parts.length < 7) continue;

      final domain = parts[0];
      final path = parts[2];
      final name = parts[5];
      final value = parts[6];

      if (name.isEmpty) continue;

      final cookie = Cookie(name, value)
        ..domain = domain.startsWith('.') ? domain.substring(1) : domain
        ..path = path;

      final cookieUrl = 'https://${cookie.domain}$path';
      await _cookieJar.saveFromResponse(
        Uri.parse(cookieUrl),
        [cookie],
      );
      count++;
    }

    return count;
  }
}
