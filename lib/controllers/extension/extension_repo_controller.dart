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
      debugPrint('Extension repo URL: $primaryUrl');

      final res = await dio.get<String>(primaryUrl);
      final primary = jsonDecode(_stripBom(res.data!)) as List<dynamic>;

      // El catálogo de JiruHub es la única fuente: las extensiones retiradas
      // por no funcionar ya no se recuperan desde el repositorio de Miru.
      final merged = <String, Map<String, dynamic>>{};

      for (final raw in primary) {
        if (raw is! Map) continue;
        final item = Map<String, dynamic>.from(raw);
        final package = item['package']?.toString();
        if (package == null || package.isEmpty) continue;

        item['version'] =
            VersionUtils.clean(item['version']?.toString() ?? '');
        final rawUrl = item['url']?.toString() ?? '';
        if (rawUrl.isNotEmpty) {
          item['url'] = normalizeRepoUrl(rawUrl);
        }
        final rawIcon = item['icon']?.toString();
        if (rawIcon != null && rawIcon.isNotEmpty) {
          item['icon'] = normalizeRepoUrl(rawIcon);
        }
        merged[package] = item;
      }

      // Todas las extensiones del repositorio se muestran, incluidas las
      // marcadas como NSFW (+18), sin filtrar por contenido.
      extensions = merged.values.toList();
      extensionsTemp.clear();
      extensionsTemp.addAll(extensions);
      debugPrint('Extensiones: ${extensions.length} (JiruHub)');
    } catch (e) {
      isError.value = true;
      debugPrint('Extension repo error: ${e.toString()}');
    } finally {
      isLoading.value = false;
    }
  }
}
