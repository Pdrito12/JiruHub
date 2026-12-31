import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:jiruhub/data/services/extension_service.dart';
import 'package:jiruhub/models/index.dart';
import 'package:jiruhub/utils/jiruhub_directory.dart';
import 'package:jiruhub/utils/log.dart';
import 'package:jiruhub/utils/request.dart';
import 'package:path/path.dart' as p;

enum DownloadStatus { queued, downloading, done, failed }

enum DownloadKind { mp4, hls, manga }

class DownloadException implements Exception {
  DownloadException(this.message);
  final String message;
  @override
  String toString() => message;
}

class DownloadSubtitle {
  DownloadSubtitle({
    required this.title,
    this.language,
    required this.file,
  });

  final String title;
  final String? language;
  final String file;

  Map<String, dynamic> toJson() => {
        'title': title,
        'language': language,
        'file': file,
      };

  factory DownloadSubtitle.fromJson(Map<String, dynamic> json) {
    return DownloadSubtitle(
      title: json['title']?.toString() ?? '',
      language: json['language']?.toString(),
      file: json['file']?.toString() ?? '',
    );
  }
}

/// Metadatos de un episodio descargado para verlo sin conexión.
class DownloadMeta {
  DownloadMeta({
    required this.id,
    required this.package,
    required this.extensionName,
    required this.detailUrl,
    required this.title,
    this.cover,
    required this.episodeGroupId,
    required this.episodeIndex,
    required this.episodeTitle,
    required this.episodeUrl,
    this.kind = DownloadKind.mp4,
    this.file = '',
    List<DownloadSubtitle>? subtitles,
    List<String>? images,
    this.sizeBytes = 0,
    DateTime? createdAt,
  })  : subtitles = subtitles ?? [],
        images = images ?? [],
        createdAt = createdAt ?? DateTime.now();

  final String id;
  final String package;
  final String extensionName;
  final String detailUrl;
  final String title;
  final String? cover;
  final int episodeGroupId;
  final int episodeIndex;
  final String episodeTitle;
  final String episodeUrl;

  DownloadKind kind;
  String file;
  List<DownloadSubtitle> subtitles;

  /// Nombres de archivo de las páginas descargadas (solo manga).
  List<String> images;
  int sizeBytes;
  DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'package': package,
        'extensionName': extensionName,
        'detailUrl': detailUrl,
        'title': title,
        'cover': cover,
        'episodeGroupId': episodeGroupId,
        'episodeIndex': episodeIndex,
        'episodeTitle': episodeTitle,
        'episodeUrl': episodeUrl,
        'kind': kind.name,
        'file': file,
        'subtitles': subtitles.map((e) => e.toJson()).toList(),
        'images': images,
        'sizeBytes': sizeBytes,
        'createdAt': createdAt.millisecondsSinceEpoch,
      };

  factory DownloadMeta.fromJson(Map<String, dynamic> json) {
    return DownloadMeta(
      id: json['id']?.toString() ?? '',
      package: json['package']?.toString() ?? '',
      extensionName: json['extensionName']?.toString() ?? '',
      detailUrl: json['detailUrl']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      cover: json['cover']?.toString(),
      episodeGroupId: (json['episodeGroupId'] as num?)?.toInt() ?? 0,
      episodeIndex: (json['episodeIndex'] as num?)?.toInt() ?? 0,
      episodeTitle: json['episodeTitle']?.toString() ?? '',
      episodeUrl: json['episodeUrl']?.toString() ?? '',
      kind: switch (json['kind']) {
        'hls' => DownloadKind.hls,
        'manga' => DownloadKind.manga,
        _ => DownloadKind.mp4,
      },
      file: json['file']?.toString() ?? '',
      subtitles: (json['subtitles'] as List?)
              ?.whereType<Map>()
              .map((e) => DownloadSubtitle.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
      images: (json['images'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        (json['createdAt'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

/// Descarga en curso o completada. Los campos observables permiten mostrar el
/// progreso directamente desde la interfaz con `Obx`.
class DownloadTask {
  DownloadTask(this.meta, {this.runtime});

  DownloadMeta meta;
  ExtensionService? runtime;
  final status = DownloadStatus.queued.obs;
  final progress = 0.0.obs;
  final receivedBytes = 0.obs;
  final error = ''.obs;
  CancelToken? cancelToken;
}

/// Gestiona las descargas de episodios para verlos sin conexión.
///
/// Cada descarga se guarda en `jiruhub/downloads/<id>/`:
/// - `video.mp4` (MP4 directo) o `index.m3u8` + segmentos/claves (HLS)
/// - subtítulos descargados (`sub_0.vtt`, ...)
/// - `cover.jpg` (portada opcional)
/// - `meta.json` (solo cuando la descarga terminó correctamente)
class DownloadService extends GetxService {
  static DownloadService get to => Get.find<DownloadService>();

  final downloads = <DownloadTask>[].obs;

  final List<DownloadTask> _queue = [];
  bool _isRunning = false;

  Directory get root =>
      Directory(p.join(JiruHubDirectory.getDirectory, 'downloads'));

  static String idFor(
    String package,
    String detailUrl,
    int episodeGroupId,
    String episodeUrl,
  ) {
    return md5
        .convert(utf8.encode('$package|$detailUrl|$episodeGroupId|$episodeUrl'))
        .toString();
  }

  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(_load());
  }

  /// Carga las descargas completadas del disco y limpia restos de descargas
  /// interrumpidas (carpetas sin `meta.json`).
  Future<void> _load() async {
    try {
      if (!root.existsSync()) return;
      final loaded = <DownloadTask>[];
      for (final entity in root.listSync()) {
        if (entity is! Directory) continue;
        final dirId = p.basename(entity.path);
        // No tocar descargas que ya estén activas o en cola.
        if (downloads.any((t) => t.meta.id == dirId) ||
            _queue.any((t) => t.meta.id == dirId)) {
          continue;
        }
        final metaFile = File(p.join(entity.path, 'meta.json'));
        if (!metaFile.existsSync()) {
          // Descarga interrumpida o huérfana.
          try {
            entity.deleteSync(recursive: true);
          } catch (_) {}
          continue;
        }
        try {
          final meta = DownloadMeta.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(metaFile.readAsStringSync()) as Map,
            ),
          );
          final complete = meta.kind == DownloadKind.manga
              ? meta.images.isNotEmpty &&
                  meta.images.every(
                    (name) => File(p.join(entity.path, name)).existsSync(),
                  )
              : meta.file.isNotEmpty &&
                  File(p.join(entity.path, meta.file)).existsSync();
          if (!complete) {
            try {
              entity.deleteSync(recursive: true);
            } catch (_) {}
            continue;
          }
          final task = DownloadTask(meta);
          task.status.value = DownloadStatus.done;
          task.progress.value = 1;
          task.receivedBytes.value = meta.sizeBytes;
          loaded.add(task);
        } catch (e) {
          logger.warning('Descarga inválida en ${entity.path}: $e');
          try {
            entity.deleteSync(recursive: true);
          } catch (_) {}
        }
      }
      // Conservar las descargas que se hayan iniciado mientras se leía el
      // disco para no perderlas al terminar la carga.
      final merged = <DownloadTask>[
        ...downloads.where(
          (t) => !loaded.any((l) => l.meta.id == t.meta.id),
        ),
        ...loaded,
      ]..sort((a, b) => b.meta.createdAt.compareTo(a.meta.createdAt));
      downloads.assignAll(merged);
    } catch (e) {
      logger.severe('DownloadService load error: $e');
    }
  }

  DownloadTask? taskFor(String id) {
    for (final task in downloads) {
      if (task.meta.id == id) return task;
    }
    return null;
  }

  DownloadTask? taskForEpisode(
    String package,
    String detailUrl,
    int episodeGroupId,
    String episodeUrl,
  ) {
    return taskFor(idFor(package, detailUrl, episodeGroupId, episodeUrl));
  }

  /// Devuelve los metadatos si el episodio está descargado y listo para
  /// reproducirse sin conexión.
  DownloadMeta? completedFor(
    String package,
    String detailUrl,
    int episodeGroupId,
    String episodeUrl,
  ) {
    final task = taskForEpisode(package, detailUrl, episodeGroupId, episodeUrl);
    if (task == null || task.status.value != DownloadStatus.done) return null;
    return task.meta;
  }

  String dirOf(DownloadMeta meta) => p.join(root.path, meta.id);

  String absoluteFile(DownloadMeta meta) => p.join(dirOf(meta), meta.file);

  File? coverFile(DownloadMeta meta) {
    final file = File(p.join(dirOf(meta), 'cover.jpg'));
    return file.existsSync() ? file : null;
  }

  /// URIs `file://` de las páginas de un manga descargado.
  List<String> localImageUris(DownloadMeta meta) {
    final dir = dirOf(meta);
    return [
      for (final name in meta.images)
        if (File(p.join(dir, name)).existsSync())
          Uri.file(p.join(dir, name)).toString(),
    ];
  }

  List<ExtensionBangumiWatchSubtitle> localSubtitles(DownloadMeta meta) {
    final dir = dirOf(meta);
    final list = <ExtensionBangumiWatchSubtitle>[];
    for (final subtitle in meta.subtitles) {
      final file = File(p.join(dir, subtitle.file));
      if (file.existsSync()) {
        list.add(
          ExtensionBangumiWatchSubtitle(
            url: Uri.file(file.path).toString(),
            title: subtitle.title,
            language: subtitle.language,
          ),
        );
      }
    }
    return list;
  }

  /// Inicia (o reintenta) la descarga de un episodio.
  DownloadTask start({
    required ExtensionService runtime,
    required String title,
    String? cover,
    required String detailUrl,
    required int episodeGroupId,
    required int episodeIndex,
    required ExtensionEpisode episode,
  }) {
    final id = idFor(
      runtime.extension.package,
      detailUrl,
      episodeGroupId,
      episode.url,
    );
    final existing = taskFor(id);
    if (existing != null) {
      if (existing.status.value == DownloadStatus.failed) {
        existing.runtime = runtime;
        retry(id);
      }
      return existing;
    }
    final task = DownloadTask(
      DownloadMeta(
        id: id,
        package: runtime.extension.package,
        extensionName: runtime.extension.name,
        detailUrl: detailUrl,
        title: title,
        cover: cover,
        episodeGroupId: episodeGroupId,
        episodeIndex: episodeIndex,
        episodeTitle: episode.name,
        episodeUrl: episode.url,
      ),
      runtime: runtime,
    );
    downloads.insert(0, task);
    _queue.add(task);
    unawaited(_pump());
    return task;
  }

  void retry(String id) {
    final task = taskFor(id);
    if (task == null) return;
    final status = task.status.value;
    if (status == DownloadStatus.queued ||
        status == DownloadStatus.downloading ||
        status == DownloadStatus.done) {
      return;
    }
    task.error.value = '';
    task.progress.value = 0;
    task.receivedBytes.value = 0;
    task.status.value = DownloadStatus.queued;
    _queue.add(task);
    unawaited(_pump());
  }

  /// Cancela una descarga activa o en cola y borra lo descargado.
  Future<void> cancel(String id) async {
    final task = taskFor(id);
    if (task == null) return;
    _queue.remove(task);
    final token = task.cancelToken;
    if (token != null && !token.isCancelled) token.cancel('cancelada');
    downloads.remove(task);
    await _deleteFiles(id);
  }

  /// Elimina una descarga completada o fallida del disco.
  Future<void> delete(String id) async {
    final task = taskFor(id);
    if (task == null) return;
    _queue.remove(task);
    final token = task.cancelToken;
    if (token != null && !token.isCancelled) token.cancel('eliminada');
    downloads.remove(task);
    await _deleteFiles(id);
  }

  Future<void> _deleteFiles(String id) async {
    final dir = Directory(p.join(root.path, id));
    final metaFile = File(p.join(dir.path, 'meta.json'));
    // Se borra primero meta.json: si el archivo de video está en uso (por
    // ejemplo, reproduciéndose), la carpeta queda huérfana y se limpia al
    // reiniciar la app.
    try {
      if (metaFile.existsSync()) metaFile.deleteSync();
    } catch (_) {}
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {}
  }

  Future<void> _pump() async {
    if (_isRunning) return;
    _isRunning = true;
    try {
      while (_queue.isNotEmpty) {
        final task = _queue.removeAt(0);
        if (!downloads.contains(task)) continue;
        if (task.status.value == DownloadStatus.done) continue;
        try {
          await _run(task);
        } catch (e) {
          logger.severe('Error inesperado en descarga: $e');
        }
      }
    } finally {
      _isRunning = false;
    }
  }

  Future<void> _run(DownloadTask task) async {
    final meta = task.meta;
    final runtime = task.runtime;
    final dir = Directory(dirOf(meta));
    if (runtime == null) {
      task.status.value = DownloadStatus.failed;
      task.error.value = 'downloads.unsupported';
      return;
    }
    task.status.value = DownloadStatus.downloading;
    task.error.value = '';
    task.progress.value = 0;
    task.receivedBytes.value = 0;
    final token = CancelToken();
    task.cancelToken = token;
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);

      if (runtime.extension.type == ExtensionType.manga) {
        final watch = await runtime.watch(meta.episodeUrl) as ExtensionMangaWatch;
        await _downloadMangaPages(
          watch: watch,
          meta: meta,
          dir: dir,
          task: task,
          token: token,
        );
      } else {
        final watch =
            await runtime.watch(meta.episodeUrl) as ExtensionBangumiWatch;
        if (watch.url.startsWith('error://')) {
          throw DownloadException(watch.url.replaceFirst('error://', ''));
        }
        if (watch.type == ExtensionWatchBangumiType.torrent) {
          throw DownloadException('downloads.unsupported');
        }

        // Las cabeceras X-* son información interna de la app, no del stream.
        final headers = <String, String>{};
        watch.headers?.forEach((key, value) {
          if (!key.toLowerCase().startsWith('x-')) headers[key] = value;
        });

        final isHls = watch.type == ExtensionWatchBangumiType.hls ||
            _looksLikeHls(watch.url);
        meta.kind = isHls ? DownloadKind.hls : DownloadKind.mp4;
        meta.file = isHls ? 'index.m3u8' : 'video.mp4';

        if (isHls) {
          await _downloadHls(
            url: watch.url,
            headers: headers,
            dir: dir,
            task: task,
            token: token,
          );
        } else {
          await _downloadFile(
            watch.url,
            p.join(dir.path, meta.file),
            headers,
            task,
            token,
            progressBase: 0,
            progressSpan: 0.96,
          );
        }

        // Subtítulos de la extensión (opcionales).
        final subtitleList = <DownloadSubtitle>[];
        var subtitleIndex = 0;
        for (final subtitle
            in watch.subtitles ?? <ExtensionBangumiWatchSubtitle>[]) {
          final name =
              'sub_${subtitleIndex++}.${_extOf(subtitle.url, 'vtt')}';
          try {
            await _downloadFile(
              subtitle.url,
              p.join(dir.path, name),
              headers,
              task,
              token,
              progressBase: 0.97,
              progressSpan: 0,
            );
            subtitleList.add(
              DownloadSubtitle(
                title: subtitle.title,
                language: subtitle.language,
                file: name,
              ),
            );
          } catch (e) {
            if (token.isCancelled) rethrow;
          }
        }
        meta.subtitles = subtitleList;
      }

      // Portada opcional para mostrar en la lista sin conexión.
      final cover = meta.cover;
      if (cover != null && cover.startsWith('http')) {
        try {
          await _downloadFile(
            cover,
            p.join(dir.path, 'cover.jpg'),
            const {},
            task,
            token,
            progressBase: 0.98,
            progressSpan: 0,
          );
        } catch (e) {
          if (token.isCancelled) rethrow;
        }
      }

      if (token.isCancelled || !downloads.contains(task)) return;

      meta.sizeBytes = _dirSize(dir);
      await File(p.join(dir.path, 'meta.json'))
          .writeAsString(jsonEncode(meta.toJson()), flush: true);
      task.receivedBytes.value = meta.sizeBytes;
      task.progress.value = 1.0;
      task.status.value = DownloadStatus.done;
    } on DioException catch (e) {
      _cleanup(dir);
      if (CancelToken.isCancel(e) || token.isCancelled) return;
      task.error.value = _dioErrorText(e);
      task.status.value = DownloadStatus.failed;
    } catch (e) {
      _cleanup(dir);
      if (token.isCancelled) return;
      task.error.value =
          e is DownloadException ? e.message : _cleanError(e);
      task.status.value = DownloadStatus.failed;
    } finally {
      task.cancelToken = null;
    }
  }

  Future<void> _downloadMangaPages({
    required ExtensionMangaWatch watch,
    required DownloadMeta meta,
    required Directory dir,
    required DownloadTask task,
    required CancelToken token,
  }) async {
    final urls = watch.urls;
    if (urls.isEmpty) throw DownloadException('downloads.unsupported');
    final headers = <String, String>{};
    watch.headers?.forEach((key, value) {
      if (!key.toLowerCase().startsWith('x-')) headers[key] = value;
    });
    meta.kind = DownloadKind.manga;
    meta.images = [];
    final span = 0.95 / urls.length;
    for (var i = 0; i < urls.length; i++) {
      if (token.isCancelled) {
        throw DioException(
          requestOptions: RequestOptions(path: urls[i]),
          type: DioExceptionType.cancel,
        );
      }
      final name =
          'page_${(i + 1).toString().padLeft(4, '0')}.${_imageExtOf(urls[i])}';
      await _downloadFile(
        urls[i],
        p.join(dir.path, name),
        headers,
        task,
        token,
        progressBase: 0.02 + span * i,
        progressSpan: span,
      );
      meta.images.add(name);
    }
    meta.file = meta.images.first;
  }

  /// Extensión para una imagen de manga (se usa `jpg` si no se reconoce).
  String _imageExtOf(String url) {
    const allowed = {
      'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'avif', 'jfif', 'tif', 'tiff',
    };
    try {
      final uri = Uri.parse(url);
      final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
      final dot = seg.lastIndexOf('.');
      if (dot >= 0 && dot < seg.length - 1) {
        final ext = seg.substring(dot + 1).toLowerCase();
        if (allowed.contains(ext)) return ext;
      }
    } catch (_) {}
    return 'jpg';
  }

  void _cleanup(Directory dir) {
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (_) {}
  }

  bool _looksLikeHls(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return uri.path.toLowerCase().endsWith('.m3u8');
  }

  Future<void> _downloadHls({
    required String url,
    required Map<String, String> headers,
    required Directory dir,
    required DownloadTask task,
    required CancelToken token,
  }) async {
    var baseUrl = url;
    var text = await _fetchText(baseUrl, headers, token);
    // Playlist maestra → elegir la variante de mayor calidad.
    for (var depth = 0; depth < 3 && _isMasterPlaylist(text); depth++) {
      final variant = _pickBestVariant(text, baseUrl);
      if (variant == null) throw DownloadException('downloads.unsupported');
      baseUrl = variant;
      text = await _fetchText(baseUrl, headers, token);
    }

    final lines = const LineSplitter().convert(text);
    final totalSegments = lines.where((line) {
      final t = line.trim();
      return t.isNotEmpty && !t.startsWith('#');
    }).length;
    // Las listas fMP4 usan #EXT-X-MAP; los segmentos se guardan como .m4s
    // para que libmpv no los confunda con MPEG-TS.
    final defaultSegmentExt = text.contains('#EXT-X-MAP') ? 'm4s' : 'ts';

    final out = <String>[];
    var segmentIndex = 0;
    var keyIndex = 0;
    var mapIndex = 0;

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        out.add('');
        continue;
      }
      if (line.startsWith('#EXT-X-KEY') ||
          line.startsWith('#EXT-X-SESSION-KEY')) {
        final uri = _attributeUri(line);
        if (uri != null) {
          final abs = _resolve(baseUrl, uri);
          if (abs.startsWith('data:') || abs.startsWith('http')) {
            // Extensión .ts (no .key): el demuxer HLS de ffmpeg bloquea por
            // seguridad las claves con extensiones que no sean multimedia.
            final name = 'key_${keyIndex++}.ts';
            await _downloadFile(
              abs,
              p.join(dir.path, name),
              headers,
              task,
              token,
            );
            out.add(line.replaceFirst(RegExp(r'URI="[^"]*"'), 'URI="$name"'));
            continue;
          }
        }
        out.add(line);
        continue;
      }
      if (line.startsWith('#EXT-X-MAP')) {
        final uri = _attributeUri(line);
        if (uri != null) {
          final abs = _resolve(baseUrl, uri);
          final name = 'init_${mapIndex++}.${_extOf(abs, 'mp4')}';
          await _downloadFile(
            abs,
            p.join(dir.path, name),
            headers,
            task,
            token,
          );
          out.add(line.replaceFirst(RegExp(r'URI="[^"]*"'), 'URI="$name"'));
          continue;
        }
        out.add(line);
        continue;
      }
      if (line.startsWith('#')) {
        out.add(line);
        continue;
      }

      // URI de un segmento.
      final abs = _resolve(baseUrl, line);
      final name =
          'seg_${(segmentIndex + 1).toString().padLeft(5, '0')}.${_extOf(abs, defaultSegmentExt)}';
      final span = totalSegments > 0 ? 0.95 / totalSegments : 0.0;
      await _downloadFile(
        abs,
        p.join(dir.path, name),
        headers,
        task,
        token,
        progressBase: 0.01 + span * segmentIndex,
        progressSpan: span,
      );
      out.add(name);
      segmentIndex++;
    }
    if (segmentIndex == 0) throw DownloadException('downloads.unsupported');
    await File(p.join(dir.path, 'index.m3u8'))
        .writeAsString(out.join('\n'), flush: true);
  }

  bool _isMasterPlaylist(String text) =>
      text.contains('#EXT-X-STREAM-INF');

  String? _pickBestVariant(String text, String baseUrl) {
    final lines = const LineSplitter().convert(text);
    String? best;
    var bestBandwidth = -1;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (!line.startsWith('#EXT-X-STREAM-INF')) continue;
      var j = i + 1;
      while (j < lines.length &&
          (lines[j].trim().isEmpty || lines[j].trim().startsWith('#'))) {
        j++;
      }
      if (j >= lines.length) break;
      final match = RegExp(r'(?<![\w-])BANDWIDTH=(\d+)').firstMatch(line);
      final bandwidth = int.tryParse(match?.group(1) ?? '') ?? 0;
      if (bandwidth > bestBandwidth) {
        bestBandwidth = bandwidth;
        best = _resolve(baseUrl, lines[j].trim());
      }
      i = j;
    }
    return best;
  }

  String? _attributeUri(String line) {
    return RegExp(r'URI="([^"]+)"').firstMatch(line)?.group(1);
  }

  String _resolve(String base, String reference) {
    try {
      return Uri.parse(base).resolve(reference).toString();
    } catch (_) {
      return reference;
    }
  }

  /// Devuelve una extensión segura para archivos locales de HLS/MP4.
  String _extOf(String url, String fallback) {
    const allowed = {
      'ts', 'aac', 'mp4', 'm4s', 'm4v', 'mp3', 'ac3', 'ec3', 'mpg', 'mpeg',
      'mov', 'm4a', 'wav', 'ogg', 'oga', 'ogv', 'mkv', 'flv', 'avi', '3gp',
      'vob', 'webm', 'vtt', 'srt', 'ass',
    };
    try {
      final uri = Uri.parse(url);
      final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
      final dot = seg.lastIndexOf('.');
      if (dot >= 0 && dot < seg.length - 1) {
        final ext = seg.substring(dot + 1).toLowerCase();
        if (allowed.contains(ext)) return ext;
      }
    } catch (_) {}
    return fallback;
  }

  Future<String> _fetchText(
    String url,
    Map<String, String> headers,
    CancelToken token,
  ) async {
    if (url.startsWith('data:')) {
      return utf8.decode(_decodeDataUri(url));
    }
    final response = await dio.get<String>(
      url,
      options: Options(
        headers: headers.isEmpty ? null : headers,
        responseType: ResponseType.plain,
        followRedirects: true,
        receiveTimeout: const Duration(seconds: 45),
        sendTimeout: const Duration(seconds: 30),
      ),
      cancelToken: token,
    );
    return response.data ?? '';
  }

  Uint8List _decodeDataUri(String uri) {
    final comma = uri.indexOf(',');
    if (comma < 0) return Uint8List(0);
    final meta = uri.substring(5, comma);
    final data = uri.substring(comma + 1);
    if (meta.contains(';base64')) return base64Decode(data);
    return Uint8List.fromList(utf8.encode(Uri.decodeComponent(data)));
  }

  Future<void> _downloadFile(
    String url,
    String savePath,
    Map<String, String> headers,
    DownloadTask task,
    CancelToken token, {
    double progressBase = 0,
    double progressSpan = 0,
  }) async {
    if (token.isCancelled) {
      throw DioException(
        requestOptions: RequestOptions(path: url),
        type: DioExceptionType.cancel,
      );
    }
    final tmp = '$savePath.part';
    final tmpFile = File(tmp);
    try {
      if (tmpFile.existsSync()) tmpFile.deleteSync();
    } catch (_) {}

    var lastReceived = 0;
    var pendingBytes = 0;
    var lastTick = 0;
    void flushProgress() {
      if (pendingBytes > 0) {
        task.receivedBytes.value += pendingBytes;
        pendingBytes = 0;
      }
    }

    if (url.startsWith('data:')) {
      await tmpFile.writeAsBytes(_decodeDataUri(url), flush: true);
    } else {
      await dio.download(
        url,
        tmp,
        options: Options(
          headers: headers.isEmpty ? null : headers,
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 5),
          sendTimeout: const Duration(seconds: 30),
          validateStatus: (status) =>
              status != null && status >= 200 && status < 400,
        ),
        cancelToken: token,
        onReceiveProgress: (received, total) {
          final delta = received - lastReceived;
          if (delta > 0) pendingBytes += delta;
          lastReceived = received;
          // Limitar las notificaciones a la interfaz (~8 por segundo) para no
          // saturar de reconstrucciones en descargas rápidas.
          final now = DateTime.now().millisecondsSinceEpoch;
          final finished = total > 0 && received >= total;
          if (!finished && now - lastTick < 120) return;
          lastTick = now;
          flushProgress();
          if (total > 0 && progressSpan > 0) {
            final fraction = (received / total).clamp(0.0, 1.0);
            task.progress.value =
                (progressBase + progressSpan * fraction).clamp(0.0, 1.0).toDouble();
          }
        },
      );
      flushProgress();
    }

    final finalFile = File(savePath);
    try {
      if (finalFile.existsSync()) finalFile.deleteSync();
    } catch (_) {}
    try {
      tmpFile.renameSync(savePath);
    } catch (_) {
      await tmpFile.copy(savePath);
      try {
        tmpFile.deleteSync();
      } catch (_) {}
    }
  }

  int _dirSize(Directory dir) {
    var total = 0;
    try {
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is File) total += entity.lengthSync();
      }
    } catch (_) {}
    return total;
  }

  String _dioErrorText(DioException e) {
    final code = e.response?.statusCode;
    if (code != null) return 'HTTP $code';
    return e.message ?? e.type.name;
  }

  String _cleanError(Object e) {
    final text = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
    final firstLine = text.split('\n').first.trim();
    return firstLine.isEmpty ? text : firstLine;
  }
}
