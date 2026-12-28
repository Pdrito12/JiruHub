import 'dart:convert';

import 'package:fluent_ui/fluent_ui.dart';
import 'package:get/get.dart';
import 'package:jiruhub/models/index.dart';
import 'package:jiruhub/utils/jiruhub_storage.dart';
import 'package:jiruhub/utils/repo_url.dart';
import 'package:jiruhub/utils/request.dart';
import 'package:jiruhub/utils/version_utils.dart';

class ExtensionRepoPageController extends GetxController {
  List<dynamic> extensions = <dynamic>[].obs;
  List<dynamic> extensionsTemp = <dynamic>[];

  final isLoading = false.obs;
  final isError = false.obs;
  final search = ''.obs;
  final Rx<ExtensionType?> searchType = Rx(null);
  final RxString searchLang = 'all'.obs;

  static const List<String> availableLangs = [
    'all',
    'en',
    'es',
    'zh',
    'ja',
    'ko',
    'hi',
    'ru',
    'ar',
    'id',
    'vi',
    'tr',
    'th',
    'it'
  ];

  static const Map<String, String> langLabels = {
    'en': 'English',
    'es': 'Español',
    'zh': '中文',
    'ja': '日本語',
    'ko': '한국어',
    'hi': 'हिन्दी',
    'ru': 'Русский',
    'ar': 'العربية',
    'id': 'Indonesia',
    'vi': 'Tiếng Việt',
    'tr': 'Türkçe',
    'th': 'ไทย',
    'it': 'Italiano',
  };

  String langLabel(String code) => langLabels[code] ?? code;

  /// Repo complementario de Miru. JiruHub conserva sus extensiones propias
  /// (JiruPlus, JiruHub Latino, TioAnime...), pero casi todo el catálogo
  /// común vive en este repo y suele estar más actualizado.
  static const String miruRepoUrl =
      'https://raw.githubusercontent.com/miru-project/repo/main';

  static String _stripBom(String raw) =>
      raw.isNotEmpty && raw.codeUnitAt(0) == 0xFEFF ? raw.substring(1) : raw;

  @override
  void onInit() {
    onRefresh();
    super.onInit();
  }

  onRefresh() async {
    isLoading.value = true;
    isError.value = false;

    try {
      final primaryBase =
          JiruHubStorage.getSetting(SettingKey.jiruhubRepoUrl).toString();
      final primaryUrl = '$primaryBase/index.json';
      final miruUrl = '$miruRepoUrl/index.json';
      debugPrint('🔍 Extension repo URL: $primaryUrl');
      debugPrint('🔍 Miru repo URL: $miruUrl');

      final res = await dio.get<String>(primaryUrl);
      final primary = jsonDecode(_stripBom(res.data!)) as List<dynamic>;

      // Si Miru no responde, seguimos mostrando el repo de JiruHub.
      List<dynamic> miru = <dynamic>[];
      try {
        final miruRes = await dio.get<String>(miruUrl);
        miru = jsonDecode(_stripBom(miruRes.data!)) as List<dynamic>;
      } catch (e) {
        debugPrint('⚠️ Miru repo error: ${e.toString()}');
      }

      final merged = <String, Map<String, dynamic>>{};

      void addAll(List<dynamic> items, {String? baseUrl}) {
        for (final raw in items) {
          if (raw is! Map) continue;
          final item = Map<String, dynamic>.from(raw);
          final package = item['package']?.toString();
          if (package == null || package.isEmpty) continue;

          item['version'] =
              VersionUtils.clean(item['version']?.toString() ?? '');
          final rawUrl = item['url']?.toString() ?? '';
          // El index de Miru guarda rutas relativas (`345movie.net.js`), no
          // URLs completas. Sin esto el botón Instalar intentaría descargar
          // `345movie.net.js` como si fuese una URL.
          if (rawUrl.isNotEmpty &&
              !rawUrl.startsWith('http') &&
              baseUrl != null) {
            item['url'] = '$baseUrl/repo/$rawUrl';
          } else if (rawUrl.isNotEmpty) {
            item['url'] = normalizeRepoUrl(rawUrl);
          }
          final rawIcon = item['icon']?.toString();
          if (rawIcon != null && rawIcon.isNotEmpty) {
            item['icon'] = normalizeRepoUrl(rawIcon);
          }

          final existing = merged[package];
          if (existing == null ||
              VersionUtils.isNewer(
                item['version']?.toString() ?? '',
                existing['version']?.toString() ?? '',
              )) {
            merged[package] = item;
          }
        }
      }

      addAll(primary);
      addAll(miru, baseUrl: miruRepoUrl);

      extensions = merged.values.toList();
      if (!JiruHubStorage.getSetting(SettingKey.enableNSFW)) {
        extensions.removeWhere(
            (element) => element['nsfw'] == true || element['nsfw'] == "true");
      }
      extensionsTemp.clear();
      extensionsTemp.addAll(extensions);
      debugPrint(
          '✅ Extensiones: ${extensions.length} (${primary.length} JiruHub + ${miru.length} Miru)');
    } catch (e) {
      isError.value = true;
      debugPrint('❌ Extension repo error: ${e.toString()}');
    } finally {
      isLoading.value = false;
    }
  }
}
