import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:jiruhub/utils/jiruhub_directory.dart';
import 'package:jiruhub/utils/log.dart';
import 'package:path/path.dart' as p;

/// Guarda qué capítulos de manga ya se terminaron de leer para atenuarlos en
/// la lista de episodios. Se persiste en un JSON dentro de la carpeta de
/// datos de JiruHub (no requiere migrar Isar).
class WatchedService extends GetxService {
  static WatchedService get to => Get.find<WatchedService>();

  final keys = <String>{}.obs;

  bool _loaded = false;
  Future<void>? _loading;

  File get _file =>
      File(p.join(JiruHubDirectory.getDirectory, 'watched_chapters.json'));

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  static String keyFor(
    String package,
    String detailUrl,
    int episodeGroupId,
    String episodeUrl,
  ) {
    return md5
        .convert(utf8.encode('$package|$detailUrl|$episodeGroupId|$episodeUrl'))
        .toString();
  }

  bool isWatched(
    String package,
    String detailUrl,
    int episodeGroupId,
    String episodeUrl,
  ) {
    return keys.contains(keyFor(package, detailUrl, episodeGroupId, episodeUrl));
  }

  Future<void> markWatched({
    required String package,
    required String detailUrl,
    required int episodeGroupId,
    required String episodeUrl,
  }) async {
    await _ensureLoaded();
    final key = keyFor(package, detailUrl, episodeGroupId, episodeUrl);
    if (keys.add(key)) {
      await _persist();
    }
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    await (_loading ??= _load());
  }

  Future<void> _load() async {
    try {
      if (_file.existsSync()) {
        final raw = jsonDecode(_file.readAsStringSync());
        if (raw is Map && raw['keys'] is List) {
          keys.addAll((raw['keys'] as List).map((e) => e.toString()));
        } else if (raw is List) {
          keys.addAll(raw.map((e) => e.toString()));
        }
      }
    } catch (e) {
      logger.warning('WatchedService load error: $e');
    }
    _loaded = true;
  }

  Future<void> _persist() async {
    try {
      _file.parent.createSync(recursive: true);
      final tmp = File('${_file.path}.tmp');
      await tmp.writeAsString(
        jsonEncode({'keys': keys.toList()}),
        flush: true,
      );
      if (_file.existsSync()) _file.deleteSync();
      await tmp.rename(_file.path);
    } catch (e) {
      logger.warning('WatchedService persist error: $e');
    }
  }
}
