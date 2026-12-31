// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:auto_orientation/auto_orientation.dart';
import 'package:dio/dio.dart';
import 'package:dlna_dart/dlna.dart';
import 'package:dlna_dart/xmlParser.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:jiruhub/data/providers/anilist_provider.dart';
import 'package:jiruhub/data/providers/bt_server_provider.dart';
import 'package:jiruhub/models/index.dart';
import 'package:jiruhub/utils/log.dart';
import 'package:jiruhub/utils/request.dart';
import 'package:jiruhub/utils/router.dart';
import 'package:jiruhub/views/dialogs/bt_dialog.dart';
import 'package:jiruhub/controllers/home_controller.dart';
import 'package:jiruhub/controllers/main_controller.dart';
import 'package:jiruhub/router/router.dart';
import 'package:jiruhub/utils/bt_server.dart';
import 'package:jiruhub/data/services/database_service.dart';
import 'package:jiruhub/data/services/download_service.dart';
import 'package:jiruhub/data/services/extension_service.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/layout.dart';
import 'package:jiruhub/utils/jiruhub_directory.dart';
import 'package:jiruhub/views/pages/watch/video/video_player_sidebar.dart';
import 'package:window_manager/window_manager.dart';
import 'package:path/path.dart' as path;
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:crypto/crypto.dart';
import 'package:jiruhub/utils/jiruhub_storage.dart';
import 'package:flutter_hls_parser/flutter_hls_parser.dart';

class VideoPlayerController extends GetxController {
  final String title;
  final List<ExtensionEpisode> playList;
  final String detailUrl;
  final int playIndex;
  final int episodeGroupId;
  final ExtensionService runtime;
  final String anilistID;
  final String? cover;

  /// Índice/título reales del episodio cuando se abre una descarga suelta
  /// desde la página de Descargas (la lista solo trae ese episodio).
  final int? historyEpisodeIndex;
  final String? historyEpisodeTitle;

  VideoPlayerController({
    required this.title,
    required this.playList,
    required this.detailUrl,
    required this.playIndex,
    required this.episodeGroupId,
    required this.runtime,
    required this.anilistID,
    this.cover,
    this.historyEpisodeIndex,
    this.historyEpisodeTitle,
  });

  // 播放器

  /// Descarga (activa o completada) del episodio que se está reproduciendo.
  final currentDownload = Rxn<DownloadTask>();

  /// True cuando el episodio actual se está reproduciendo desde una descarga
  /// local (sin usar la red).
  final isOfflinePlayback = false.obs;

  int _activeEpisodeIndex = -1;
  Duration _lastPos = Duration.zero;
  Duration _lastDur = Duration.zero;
  int _lastSavedSecond = -1;
  int _lastSavedMs = 0;
  Timer? _historyTimer;

  final player = Player();
  late final videoController = VideoController(
    player,
    configuration: VideoControllerConfiguration(
      // El VideoController crea la superficie Android y aplica hwdec al cargar;
      // setProperty por sí solo puede quedar sobrescrito por su valor por defecto.
      hwdec: Platform.isAndroid
          ? JiruHubStorage.getSetting(SettingKey.androidHwdec).toString()
          : null,
    ),
  );

  final showSidebar = false.obs;
  final isOpenSidebar = false.obs;
  final isFullScreen = false.obs;
  late final index = playIndex.obs;

  // 快捷键
  late final keyboardShortcuts = <KeyboardKey, VoidCallback>{
    LogicalKeyboardKey.escape: () {
      if (isFullScreen.value) {
        WindowManager.instance.setFullScreen(false);
      }
      RouterUtils.pop();
    },
    LogicalKeyboardKey.keyF: () => toggleFullscreen(),
    LogicalKeyboardKey.mediaPlay: () => player.play(),
    LogicalKeyboardKey.mediaPause: () => player.pause(),
    LogicalKeyboardKey.mediaPlayPause: () => player.playOrPause(),
    LogicalKeyboardKey.mediaTrackNext: () => player.next(),
    LogicalKeyboardKey.mediaTrackPrevious: () => player.previous(),
    LogicalKeyboardKey.space: () => player.playOrPause(),
    LogicalKeyboardKey.keyJ: () {
      final rate = player.state.position +
          Duration(
            milliseconds:
                (JiruHubStorage.getSetting(SettingKey.keyJ) * 1000).toInt(),
          );
      player.seek(rate);
    },
    LogicalKeyboardKey.keyI: () {
      final rate = player.state.position +
          Duration(
              milliseconds:
                  (JiruHubStorage.getSetting(SettingKey.keyI) * 1000).toInt());
      player.seek(rate);
    },
    LogicalKeyboardKey.arrowLeft: () {
      final rate = player.state.position +
          Duration(
              milliseconds:
                  (JiruHubStorage.getSetting(SettingKey.arrowLeft) * 1000)
                      .toInt());
      player.seek(rate);
    },
    LogicalKeyboardKey.arrowRight: () {
      final rate = player.state.position +
          Duration(
              milliseconds:
                  (JiruHubStorage.getSetting(SettingKey.arrowRight) * 1000)
                      .toInt());
      player.seek(rate);
    },
    LogicalKeyboardKey.arrowUp: () {
      final volume = player.state.volume + 5.0;
      player.setVolume(volume.clamp(0.0, 100.0));
    },
    LogicalKeyboardKey.arrowDown: () {
      final volume = player.state.volume - 5.0;
      player.setVolume(volume.clamp(0.0, 100.0));
    },
  };

  // 字幕
  final subtitles = <SubtitleTrack>[].obs;

  // 画质
  final currentQuality = "".obs;
  final qualityMap = <String, String>{};

  // 是否已经自动跳转到上次播放进度
  bool _isAutoSeekPosition = false;

  // 信息列队
  final messageQueue = <Message>[];
  final Rx<Widget?> cuurentMessageWidget = Rx(null);

  // 播放速度
  final currentSpeed = 1.0.obs;
  final speedList = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0];

  // torrent 媒体文件
  final torrentMediaFileList = <String>[].obs;
  final currentTorrentFile = ''.obs;
  String _torrenHash = "";

  // 调用 watch 方法获取到的数据
  ExtensionBangumiWatch? watchData;
  final error = "".obs;
  final isGettingWatchData = true.obs;

  // Selector de servidores (llenado desde X-Servers header de la extensión)
  final availableServers = <String, String>{}.obs; // nombre → embed URL
  final serverReferers = <String, String>{}; // nombre → referer (no observable)
  final currentServerName = ''.obs;
  final serverFailedMessage = ''.obs;

  // Bandera para evitar failover recursivo desde el error listener
  bool _failoverInProgress = false;
  // Bandera que indica si player.open() fue llamado al menos una vez.
  // Si es false en onClose(), se requiere _safePlayerInit() para evitar
  // SIGSEGV en libmpv durante el dispose (el pipeline de render nunca
  // procesó frames porque nunca se abrió un source real).
  bool _playerEverOpened = false;


  // 字幕配置
  // Modo de ajuste de pantalla: 0=Normal, 1=Expandido, 2=Llenar, 3=Auto-crop
  final videoFitMode = 0.obs;
  // Rectángulo normalizado (0..1) del contenido real del video, sin barras.
  final contentCropRect = Rxn<Rect>();
  bool _autoCropAppliedForCurrent = false;
  bool _autoCropInProgress = false;
  Timer? _autoCropRetryTimer;
  int _autoCropRetries = 0;
  Timer? _autoCropWatchTimer;
  final subtitleFontSize = 46.0.obs;
  final subtitleFontWeight = FontWeight.normal.obs;
  final subtitleTextAlign = TextAlign.center.obs;
  final subtitleFontColor = Colors.white.obs;
  final subtitleBackgroundColor = Colors.black.obs;
  final subtitleBackgroundOpacity = 0.5.obs;

  // 侧边栏初始化 tab
  final initSidebarTab = SidebarTab.episodes.obs;

  // 播放方式
  final playMode = PlaylistMode.none.obs;

  // 进度
  final position = Duration.zero.obs;

  // 总时长
  final duration = Duration.zero.obs;

  // 播放状态
  final isPlaying = false.obs;

  // dlna 设备
  final dlnaDevice = Rx<DLNADevice?>(null);

  // 定时器
  Timer? _dlnaTimer;

  @override
  void onInit() async {
    if (Platform.isAndroid) {
      // 切换到横屏
      SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
      );
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await AutoOrientation.landscapeAutoMode(forceSensor: true);
    }
    _initSettings();
    _initPlayer();
    // Configurar libmpv para evitar crashes en Linux:
    // - hwdec=no: evita error vaapi not supported by libswscale
    // - reconnect=0: evita SIGSEGV ~16s post-EHOSTUNREACH cuando
    //   libmpv intenta reconectar HLS y falla en la limpieza interna
    // - network-timeout=5: fallo rápido
    if (player.platform is NativePlayer) {
      final np = player.platform as NativePlayer;
      // En Android hwdec se configura en VideoControllerConfiguration, ligado
      // al ciclo de vida de su superficie. Se conserva auto-safe en escritorio.
      if (!Platform.isAndroid) {
        await np.setProperty('hwdec', 'auto-safe');
      }
      await np.setProperty('network-timeout', '10');
      await np.setProperty('cache', 'yes');
      await np.setProperty('cache-pause-wait', '1');
      await np.setProperty('demuxer-max-bytes', '64MiB');
      await np.setProperty('demuxer-max-back-bytes', '32MiB');
      await np.setProperty('demuxer-readahead-secs', '20');
      await np.setProperty(
          'demuxer-lavf-o', 'reconnect=1,reconnect_streamed=1,reconnect_delay_max=2');
    }
    play();

    super.onInit();
  }

  _initSettings() {
    subtitleFontSize.value =
        JiruHubStorage.getSetting(SettingKey.subtitleFontSize);
    subtitleFontColor.value = Color(
      JiruHubStorage.getSetting(
        SettingKey.subtitleFontColor,
      ),
    );
    final fontWeightText =
        JiruHubStorage.getSetting(SettingKey.subtitleFontWeight);
    subtitleFontWeight.value =
        fontWeightText == 'bold' ? FontWeight.bold : FontWeight.normal;
    subtitleBackgroundColor.value = Color(JiruHubStorage.getSetting(
      SettingKey.subtitleBackgroundColor,
    ));
    subtitleBackgroundOpacity.value = JiruHubStorage.getSetting(
      SettingKey.subtitleBackgroundOpacity,
    );
    subtitleTextAlign.value = TextAlign.values[JiruHubStorage.getSetting(
      SettingKey.subtitleTextAlign,
    )];

    ever(subtitleFontSize, (callback) {
      JiruHubStorage.setSetting(SettingKey.subtitleFontSize, callback);
    });
    ever(subtitleFontColor, (callback) {
      JiruHubStorage.setSetting(
        SettingKey.subtitleFontColor,
        callback.value,
      );
    });
    ever(subtitleFontWeight, (callback) {
      JiruHubStorage.setSetting(
        SettingKey.subtitleFontWeight,
        callback == FontWeight.bold ? 'bold' : 'normal',
      );
    });
    ever(subtitleBackgroundColor, (callback) {
      JiruHubStorage.setSetting(
        SettingKey.subtitleBackgroundColor,
        callback.value,
      );
    });
    ever(subtitleBackgroundOpacity, (callback) {
      JiruHubStorage.setSetting(
        SettingKey.subtitleBackgroundOpacity,
        callback,
      );
    });
    ever(subtitleTextAlign, (callback) {
      JiruHubStorage.setSetting(
        SettingKey.subtitleTextAlign,
        callback.index,
      );
    });
  }

  _initPlayer() {
    // 切换剧集
    ever(index, (callback) {
      // Guardar el progreso del episodio que se acaba de dejar.
      final prevIndex = _activeEpisodeIndex;
      if (prevIndex >= 0 && prevIndex != callback) {
        final pos = _lastPos.inSeconds;
        final dur = _lastDur.inSeconds;
        if (pos > 0 && dur > 0) {
          unawaited(_saveHistory(
            episodeIndex: prevIndex,
            positionSeconds: pos,
            durationSeconds: dur,
            allowScreenshot: false,
          ));
        }
      }
      _lastPos = Duration.zero;
      _lastDur = Duration.zero;
      _autoCropAppliedForCurrent = false;
      contentCropRect.value = null;
      _autoCropRetryTimer?.cancel();
      _autoCropRetries = 0;
      if (videoFitMode.value == 1 || videoFitMode.value == 3) {
        _scheduleAutoCropRetry();
      }
      play();
    });

    // 切换倍速
    ever(currentSpeed, (callback) {
      player.setRate(callback);
    });

    // 显示剧集列表
    ever(showSidebar, (callback) {
      if (!showSidebar.value) {
        isOpenSidebar.value = false;
      }
    });

    // 自动切换下一集
    player.stream.completed.listen((event) {
      if (!event) {
        return;
      }
      // Al terminar el episodio, guardarlo como visto hasta el final.
      final doneDur = _lastDur.inSeconds > 0
          ? _lastDur.inSeconds
          : duration.value.inSeconds;
      if (doneDur > 0) {
        unawaited(_saveHistory(
          episodeIndex: historyEpisodeIndex ?? index.value,
          positionSeconds: doneDur,
          durationSeconds: doneDur,
        ));
      }
      if (playMode.value == PlaylistMode.single) {
        return;
      }
      if (playMode.value == PlaylistMode.loop) {
        player.seek(Duration.zero);
        player.play();
        return;
      }

      if (index.value == playList.length - 1) {
        sendMessage(Message(Text('video.play-complete'.i18n)));
        return;
      }
      if (!player.state.buffering) {
        index.value++;
      }
    });

    // 讀取現在的畫質
    player.stream.height.listen((event) async {
      if (player.state.width != null) {
        final width = player.state.width;
        currentQuality.value = "${width}x$event";
      }
    });

    // 自动恢复上次播放进度
    player.stream.duration.listen((event) async {
      if (_isAutoSeekPosition || event.inSeconds == 0) {
        return;
      }

      // 获取上次播放进度
      final history = await DatabaseService.getHistoryByPackageAndUrl(
        runtime.extension.package,
        detailUrl,
      );

      if (history != null &&
          history.progress.isNotEmpty &&
          history.episodeId == index.value &&
          history.episodeGroupId == episodeGroupId) {
        _isAutoSeekPosition = true;
        player.seek(Duration(seconds: int.parse(history.progress)));
        sendMessage(Message(Text('video.resume-last-playback'.i18n)));
      }
    });

    // 监听 track
    player.stream.tracks.listen((event) {
      if (event.subtitle.isEmpty) {
        return;
      }

      final latestLanguageSelected = JiruHubStorage.getSetting(
        SettingKey.subtitleLastLanguageSelected,
      );
      final latestTitleSelected = JiruHubStorage.getSetting(
        SettingKey.subtitleLastTitleSelected,
      );
      if (latestLanguageSelected == null && latestTitleSelected == null) {
        return;
      }

      final subtitle = [...event.subtitle, ...subtitles].firstWhereOrNull(
        (element) {
          if (element.id == "no" || element.id == "auto") {
            return false;
          }
          return element.language == latestLanguageSelected ||
              element.title == latestTitleSelected;
        },
      );

      if (subtitle != null) {
        player.setSubtitleTrack(subtitle);
      }
    });

    // 总时长监听
    player.stream.duration.listen((event) {
      if (dlnaDevice.value != null) {
        return;
      }
      _lastDur = event;
      duration.value = event;
    });

    // 监听播放状态
    player.stream.playing.listen((event) {
      if (dlnaDevice.value != null) {
        return;
      }
      isPlaying.value = event;
      // Al pausar, guardar el progreso para que aparezca en el historial
      // aunque la app se cierre de forma inesperada.
      if (!event && _playerEverOpened) {
        _saveHistoryIfMoved();
      }
      // Reaplica Auto-crop al empezar a reproducir un capítulo/video nuevo.
      if (event &&
          (videoFitMode.value == 1 || videoFitMode.value == 3) &&
          !_autoCropAppliedForCurrent) {
        _autoCropBlackBars();
      }
    });

    // 监听进度
    player.stream.position.listen((event) {
      if (dlnaDevice.value != null) {
        return;
      }
      _lastPos = event;
      position.value = event;
    });

    // 错误监听 — detectar fallo de reproducción
    player.stream.error.listen((event) {
      logger.severe('media_kit error: $event');
      sendMessage(Message(Text(event)));
      final lower = event.toLowerCase();
      final isUnrecoverable = lower.contains('not found') ||
          lower.contains('403') ||
          lower.contains('500') ||
          lower.contains('no such') ||
          lower.contains('failed') ||
          lower.contains('cannot open') ||
          lower.contains('unrecognized') ||
          lower.contains('invalid data');
      if (isUnrecoverable) {
        // Intentar failover automático si hay otros servidores disponibles
        if (!_failoverInProgress && availableServers.length > 1) {
          _failoverInProgress = true;
          // Mostrar mensaje de failover
          serverFailedMessage.value =
              'Error con servidor "${currentServerName.value}".\n'
              'Probando servidores alternativos...';
          // Pequeño delay para que el mensaje se renderice antes de abrir otro media
          Future.delayed(const Duration(milliseconds: 300), () {
            _tryServerFailover();
          });
        } else if (serverFailedMessage.value.isEmpty) {
          if (availableServers.length > 1) {
            serverFailedMessage.value =
                'Servidor "${currentServerName.value}" no disponible.\n'
                'Cambia de servidor con el botón Servidor.';
          } else {
            serverFailedMessage.value =
                'Error de reproducción. Intenta más tarde.';
          }
        }
      }
    });

    // Guardado periódico del progreso para que el historial esté siempre al día
    // aunque el reproductor se cierre sin pasar por onClose.
    _historyTimer?.cancel();
    _historyTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!_playerEverOpened || dlnaDevice.value != null) return;
      _saveHistoryIfMoved();
    });
  }

  void _saveHistoryIfMoved() {
    if (dlnaDevice.value != null) return;
    final posSec = _lastPos.inSeconds;
    final durSec = _lastDur.inSeconds;
    if (posSec <= 0 || durSec <= 0) return;
    if (posSec == _lastSavedSecond) return;
    if ((DateTime.now().millisecondsSinceEpoch - _lastSavedMs) < 4000) return;
    _lastSavedSecond = posSec;
    _lastSavedMs = DateTime.now().millisecondsSinceEpoch;
    unawaited(_saveHistory());
  }

  // 播放
  play() async {
    // 如果已经 delete 当前 controller
    if (!Get.isRegistered<VideoPlayerController>(tag: title)) {
      return;
    }
    _activeEpisodeIndex = index.value;
    _refreshDownloadState();
    player.stop();
    error.value = '';
    isGettingWatchData.value = true;
    try {
      await getWatchData();
    } catch (e) {
      logger.severe(e);
      error.value = e.toString();
      isGettingWatchData.value = false;
      return;
    }

    // Cuando una extensión devuelve un error y no ofrece servidores
    // alternativos, mostrar el motivo directamente en vez de dejar el player
    // con un indicador de carga sin una URL reproducible.
    if (watchData!.url.startsWith('error://') && availableServers.isEmpty) {
      error.value = watchData!.url.replaceFirst('error://', '');
      isGettingWatchData.value = false;
      return;
    }

    try {
      if (watchData!.type == ExtensionWatchBangumiType.torrent) {
        try {
          await getTorrentMediaFile();
        } catch (e) {
          logger.severe(e);
          error.value = e.toString();
          return;
        }

        playTorrentFile(torrentMediaFileList.first);
      } else {
        if (dlnaDevice.value != null) {
          await dlnaDevice.value!.setUrl(watchData!.url);
          await dlnaDevice.value!.play();
        } else {
          final primaryUrl = watchData!.url;
          if (!isOfflinePlayback.value) {
            unawaited(getQuality());
          }

          logger.info('Intentando servidor primario: ${currentServerName.value} → $primaryUrl');
          bool worked = await _tryOpenPlayer(
            primaryUrl,
            watchData!.headers,
            skipPreflight: true,
          );

          if (!worked && watchData!.headers != null && watchData!.headers!.containsKey('X-Netu-Alts')) {
            try {
              final List<dynamic> alts = jsonDecode(watchData!.headers!['X-Netu-Alts']!);
              for (final altUrlDyn in alts) {
                final altUrl = altUrlDyn.toString();
                logger.info('Intentando URL alternativa: $altUrl');
                worked = await _tryOpenPlayer(
                  altUrl,
                  watchData!.headers,
                  skipPreflight: true,
                );
                if (worked) {
                  watchData = ExtensionBangumiWatch(
                    type: watchData!.type,
                    url: altUrl,
                    subtitles: watchData!.subtitles,
                    headers: watchData!.headers,
                    audioTrack: watchData!.audioTrack,
                  );
                  break;
                }
              }
            } catch (e) {
              logger.warning('Error parseando X-Netu-Alts: $e');
            }
          }

          if (!worked) {
            logger.severe('Servidor primario fallido: ${currentServerName.value}');
            // Auto-failover: iterar servidores alternativos
            bool foundWorking = false;
            final serverEntries = availableServers.entries.toList();
            final serverErrors = <String, String>{}; // Para registrar errores por servidor
            logger.info('Servidores disponibles para failover: ${serverEntries.map((e) => e.key).toList()}');
            for (final entry in serverEntries) {
              if (entry.key == currentServerName.value) continue;
              try {
                logger.info('Failover → probando servidor: ${entry.key}');
                serverFailedMessage.value =
                    'Servidor "${currentServerName.value}" no disponible, '
                    'probando "${entry.key}"...';
                var alt = await runtime.watch(entry.value)
                    as ExtensionBangumiWatch;
                logger.info('Failover ${entry.key} URL: ${alt.url}');
                if (alt.url.startsWith('error://')) {
                  final errorMsg = alt.url.replaceFirst('error://', '');
                  logger.severe('Failover ${entry.key}: error de extracción ($errorMsg)');
                  serverErrors[entry.key] = errorMsg;
                  continue;
                }
                
                bool altWorked = await _tryOpenPlayer(
                  alt.url,
                  alt.headers,
                  skipPreflight: true,
                );
                
                if (!altWorked && alt.headers != null && alt.headers!.containsKey('X-Netu-Alts')) {
                  try {
                    final List<dynamic> alts = jsonDecode(alt.headers!['X-Netu-Alts']!);
                    for (final altUrlDyn in alts) {
                      final altUrlStr = altUrlDyn.toString();
                      logger.info('Failover probando alternativa: $altUrlStr');
                      altWorked = await _tryOpenPlayer(
                        altUrlStr,
                        alt.headers,
                        skipPreflight: true,
                      );
                      if (altWorked) {
                        alt = ExtensionBangumiWatch(
                          type: alt.type,
                          url: altUrlStr,
                          subtitles: alt.subtitles,
                          headers: alt.headers,
                          audioTrack: alt.audioTrack,
                        );
                        break;
                      }
                    }
                  } catch (e) {
                    logger.warning('Error parseando X-Netu-Alts en failover: $e');
                  }
                }

                if (!altWorked) {
                  logger.severe('Failover ${entry.key}: no se pudo conectar a ningún host');
                  continue;
                }
                
                // Servidor alternativo alcanzable — usarlo
                currentServerName.value = entry.key;
                watchData = alt;
                serverFailedMessage.value = '';
                logger.info('Failover exitoso: ${entry.key}');
                foundWorking = true;
                break;
              } catch (e, stackTrace) {
                logger.severe('Failover ${entry.key} excepción: $e');
                logger.severe('Stack trace: $stackTrace');
              }
            }
            if (!foundWorking) {
              final errorDetails = serverErrors.entries.map((e) => '${e.key}: ${e.value}').join(', ');
              logger.severe('Todos los servidores fallaron. Errores: $errorDetails');
              serverFailedMessage.value =
                  'Ningún servidor disponible desde tu red.\n'
                  'Errores: $errorDetails\n'
                  'Prueba con una VPN o elige otro episodio.';
              logger.severe('Todos los servidores fallaron, iniciando _safePlayerInit');
              await _safePlayerInit();
              isGettingWatchData.value = false;
              return;
            }
          }
          if (watchData!.audioTrack != null) {
            await player.setAudioTrack(
              AudioTrack.uri(watchData!.audioTrack!),
            );
          }
        }

      }
      isGettingWatchData.value = false;
      // 添加来自扩展的字幕
      subtitles.addAll(
        (watchData!.subtitles ?? []).map(
          (e) => SubtitleTrack.uri(
            e.url,
            language: e.language,
            title: e.title,
          ),
        ),
      );
      player.setSubtitleTrack(SubtitleTrack.no());
    } on StartServerException catch (_) {
      // 如果是 启动 bt server 失败
      if (Platform.isAndroid) {
        await showDialog(
          context: currentContext,
          builder: (context) => const BTDialog(),
        );
      } else {
        await fluent.showDialog(
          context: currentContext,
          builder: (context) => const BTDialog(),
        );
      }

      // 延时 3 秒再重试
      await Future.delayed(const Duration(seconds: 3));
      play();
      return;
    } catch (e) {
      sendMessage(
        Message(
          Text(e.toString()),
          time: const Duration(seconds: 5),
        ),
      );
      rethrow;
    }
  }

  // 获取 watch 数据
  getWatchData() async {
    watchData = null;
    subtitles.clear();
    availableServers.clear();
    serverReferers.clear();
    serverFailedMessage.value = '';
    final playUrl = playList[index.value].url;

    // Si el episodio está descargado, reproducirlo desde el archivo local sin
    // tocar la red (funciona sin conexión).
    final offline = DownloadService.to.completedFor(
      runtime.extension.package,
      detailUrl,
      episodeGroupId,
      playUrl,
    );
    if (offline != null && offline.kind != DownloadKind.manga) {
      isOfflinePlayback.value = true;
      watchData = ExtensionBangumiWatch(
        type: offline.kind == DownloadKind.hls
            ? ExtensionWatchBangumiType.hls
            : ExtensionWatchBangumiType.mp4,
        url: Uri.file(DownloadService.to.absoluteFile(offline)).toString(),
        subtitles: DownloadService.to.localSubtitles(offline),
      );
      return;
    }
    isOfflinePlayback.value = false;

    watchData = await runtime.watch(playUrl) as ExtensionBangumiWatch;

    final headers = watchData!.headers;
    if (headers != null) {
      // Parsear lista de servidores (embed URLs crudos)
      if (headers.containsKey('X-Servers')) {
        try {
          final Map<String, dynamic> parsed = jsonDecode(headers['X-Servers']!);
          availableServers.value =
              parsed.map((k, v) => MapEntry(k, v.toString()));
        } catch (_) {}
      }
      // Parsear referers por servidor
      if (headers.containsKey('X-Server-Referers')) {
        try {
          final Map<String, dynamic> parsed =
              jsonDecode(headers['X-Server-Referers']!);
          serverReferers.addAll(
              parsed.map((k, v) => MapEntry(k, v.toString())));
        } catch (_) {}
      }
      // Servidor actual
      currentServerName.value = headers['X-Primary-Server'] ??
          (availableServers.isNotEmpty ? availableServers.keys.first : '');
      // Limpiar cabeceras especiales — no enviar al player
      watchData!.headers = Map.from(headers)
        ..remove('X-Servers')
        ..remove('X-Server-Referers')
        ..remove('X-Primary-Server');
    }
  }

  // Cambia al servidor — extrae su stream URL on-demand llamando watch(embedUrl)
  switchServer(String name) async {
    if (!availableServers.containsKey(name)) return;
    serverFailedMessage.value = '';
    isGettingWatchData.value = true;

    final embedUrl = availableServers[name]!;
    ExtensionBangumiWatch newWatch;
    try {
      // Mode 2: la extensión detecta que es un embed URL y extrae directamente
      newWatch = await runtime.watch(embedUrl) as ExtensionBangumiWatch;
    } catch (e) {
      logger.severe(e);
      serverFailedMessage.value =
          'No se pudo extraer el servidor "$name". Intenta otro.';
      isGettingWatchData.value = false;
      return;
    }

    if (newWatch.url.startsWith('error://')) {
      serverFailedMessage.value =
          'Servidor "$name" no disponible. Intenta otro.';
      isGettingWatchData.value = false;
      return;
    }

    currentServerName.value = name;
    // Si la extensión no devolvió Referer, intentar del mapa local
    final headers = <String, String>{};
    final referer = newWatch.headers?['Referer'] ?? serverReferers[name];
    if (referer != null) headers['Referer'] = referer;

    watchData = ExtensionBangumiWatch(
      type: watchData!.type,
      url: newWatch.url,
      headers: headers.isEmpty ? null : headers,
    );
    _isAutoSeekPosition = true;
    isGettingWatchData.value = false;
    await player.open(
      Media(newWatch.url, httpHeaders: watchData!.headers),
    );
  }

  // 获取 torrent 媒体文件
  getTorrentMediaFile() async {
    if (Get.find<MainController>().btServerisRunning.value == false) {
      await BTServerUtils.startServer();
    }
    sendMessage(
      Message(
        Text('video.torrent-downloading'.i18n),
      ),
    );
    // 下载 torrent
    final torrentFile = path.join(
      JiruHubDirectory.getCacheDirectory,
      'temp.torrent',
    );
    await dio.download(watchData!.url, torrentFile);

    final file = File(torrentFile);
    _torrenHash = await BTServerApi.addTorrent(file.readAsBytesSync());
    final files = await BTServerApi.getFileList(_torrenHash);

    torrentMediaFileList.clear();

    for (final file in files) {
      if (_isSubtitle(file)) {
        subtitles.add(
          SubtitleTrack.uri(
            '${BTServerApi.baseApi}/torrent/$_torrenHash/$file',
            title: path.basename(file),
          ),
        );
      } else {
        torrentMediaFileList.add(file);
      }
    }
  }

  // 获取画质
  getQuality() async {
    final url = watchData!.url;
    final headers = watchData!.headers;
    logger.info(url);

    late dynamic response;
    try {
      response = await dio.get(
        url,
        options: Options(
          headers: headers,
          responseType: ResponseType.stream,
        ),
      );
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionError ||
          e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout) {
        // Red no alcanzable — notificar al usuario
        logger.severe(e);
        if (availableServers.length > 1) {
          serverFailedMessage.value =
              'Servidor "${currentServerName.value}" no disponible.\n'
              'Cambia de servidor con el botón Servidor para ver el anime.';
        } else {
          serverFailedMessage.value =
              'Servidor no disponible. Intenta más tarde.';
        }
      } else {
        // HTTP 4xx/5xx: puede que libmpv lo reproduzca igual (Range headers)
        logger.info('getQuality HTTP error ${e.response?.statusCode}, continuing');
      }
      return;
    } catch (e) {
      logger.severe(e);
      return;
    }

    // 请求判断 content-type 是否为 m3u8
    final contentType = response.headers.value('content-type')?.toLowerCase();
    if (contentType == null ||
        !contentType.contains('mpegurl') &&
            !contentType.contains('m3u8') &&
            !contentType.contains('mp2t')) {
      logger.info('not m3u8');
      return;
    }

    // 接收数据到变量
    final completer = Completer<String>();
    final stream = response.data.stream;
    final buffer = StringBuffer();

    stream.listen(
      (data) {
        buffer.write(utf8.decode(data));
      },
      onDone: () {
        completer.complete(buffer.toString());
      },
      onError: (error) {
        completer.completeError(error);
      },
    );

    final m3u8Content = await completer.future;
    if (m3u8Content.isEmpty) {
      return;
    }

    late HlsPlaylist playlist;
    try {
      playlist = await HlsPlaylistParser.create().parseString(
        response.realUri,
        m3u8Content,
      );
    } on ParserException catch (e) {
      logger.severe(e);
      return;
    }

    if (playlist is HlsMasterPlaylist) {
      final urlList = playlist.mediaPlaylistUrls
          .map(
            (e) => e.toString(),
          )
          .toList();
      final resolution = playlist.variants.map(
        (it) => "${it.format.width}x${it.format.height}",
      );
      qualityMap.addAll(
        Map.fromIterables(
          resolution,
          urlList,
        ),
      );
    }
  }

  // 播放 torrent 媒体文件
  playTorrentFile(String file) {
    currentTorrentFile.value = file;
    _playerEverOpened = true;
    (player.platform as NativePlayer).setProperty("network-timeout", "60");
    player.open(Media('${BTServerApi.baseApi}/torrent/$_torrenHash/$file'));
  }

  // 切换全屏
  toggleFullscreen() async {
    await WindowManager.instance.setFullScreen(!isFullScreen.value);
    isFullScreen.value = !isFullScreen.value;
  }

  void cycleVideoFitMode() {
    videoFitMode.value = (videoFitMode.value + 1) % 4;
    logger.info('Modo de pantalla: $videoFitLabel (${videoFitMode.value})');
    _applyVideoFitMode();
  }

  void _applyVideoFitMode() {
    // Limpia o activa el recorte automático según el modo elegido.
    _handleAutoCropForMode();
    if (!Platform.isAndroid) return;
    // El reproductor siempre usa pantalla completa inmersiva mientras está abierto.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _handleAutoCropForMode() {
    // Modos 1 (Expandido) y 3 (Auto-crop) recortan las barras negras internas.
    if (videoFitMode.value == 1 || videoFitMode.value == 3) {
      _autoCropAppliedForCurrent = false;
      _autoCropRetryTimer?.cancel();
      _autoCropRetries = 0;
      _autoCropBlackBars();
      _autoCropWatchTimer?.cancel();
      _autoCropWatchTimer = Timer.periodic(const Duration(seconds: 8), (_) {
        if ((videoFitMode.value == 1 || videoFitMode.value == 3) &&
            !_autoCropInProgress) {
          _autoCropBlackBars(periodic: true);
        }
      });
    } else {
      _resetAutoCrop();
    }
  }

  // Detecta las barras negras internas analizando un frame y guarda el
  // rectángulo de contenido (normalizado 0..1). No modifica opciones de mpv
  // (hwdec/vf), por lo que no puede cerrar el reproductor de forma inesperada.
  Future<void> _autoCropBlackBars({bool periodic = false}) async {
    if (_autoCropInProgress) return;
    if (videoFitMode.value != 1 && videoFitMode.value != 3) return;
    if (player.platform is! NativePlayer) return;

    _autoCropInProgress = true;
    try {
      final rect = await _detectContentRect(singleAttempt: periodic);
      if (videoFitMode.value != 1 && videoFitMode.value != 3) return;
      if (rect == null) {
        if (!periodic) {
          logger.info('Auto-crop: no se pudo analizar el frame');
          final fallback = _fallbackContentRect();
          if (fallback != null) {
            _autoCropAppliedForCurrent = true;
            if (contentCropRect.value != fallback) {
              contentCropRect.value = fallback;
            }
            logger.info('Auto-crop: usando fallback 4:3');
          }
          _scheduleAutoCropRetry();
        }
        return;
      }
      _autoCropRetryTimer?.cancel();
      _autoCropRetries = 0;
      _autoCropAppliedForCurrent = true;
      if (contentCropRect.value != rect) {
        contentCropRect.value = rect;
        logger.info(
          'Auto-crop: contenido ${(rect.width * 100).toStringAsFixed(1)}% x '
          '${(rect.height * 100).toStringAsFixed(1)}% '
          '(x=${(rect.left * 100).toStringAsFixed(1)}%, '
          'y=${(rect.top * 100).toStringAsFixed(1)}%)',
        );
      }
    } catch (e) {
      logger.warning('Auto-crop error: $e');
    } finally {
      _autoCropInProgress = false;
    }
  }

  Future<Rect?> _detectContentRect({bool singleAttempt = false}) async {
    final attempts = singleAttempt ? 1 : 3;
    for (var attempt = 0; attempt < attempts; attempt++) {
      // BGRA raw: evita codificación/decodificación PNG y es más rápido.
      try {
        final bytes = await player.screenshot(format: null);
        if (bytes != null && bytes.isNotEmpty) {
          final rect = _computeRectFromBgra(bytes);
          if (rect != null) return rect;
        }
      } catch (e) {
        logger.warning('Auto-crop: fallo screenshot raw ($attempt): $e');
      }

      // Fallback PNG.
      try {
        final png = await player.screenshot(format: 'image/png');
        if (png != null && png.isNotEmpty) {
          final codec = await ui.instantiateImageCodec(png);
          final frame = await codec.getNextFrame();
          final image = frame.image;
          try {
            final data = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            if (data != null) {
              final rect = _computeContentRect(
                data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
                image.width,
                image.height,
                4,
                0,
                1,
                2,
              );
              if (rect != null) return rect;
            }
          } finally {
            image.dispose();
            codec.dispose();
          }
        }
      } catch (e) {
        logger.warning('Auto-crop: fallo screenshot png ($attempt): $e');
      }

      if (attempt + 1 < attempts) {
        await Future.delayed(const Duration(milliseconds: 700));
      }
    }
    return null;
  }

  Rect? _computeRectFromBgra(Uint8List bytes) {
    final w = player.state.width ?? 0;
    final h = player.state.height ?? 0;
    if (w <= 0 || h <= 0) return null;
    if (bytes.length % h != 0) return null;
    final stride = bytes.length ~/ h;
    if (stride < w * 4) return null;
    return _computeContentRect(bytes, w, h, stride, 2, 1, 0);
  }

  Rect? _fallbackContentRect() {
    final w = (player.state.width ?? 0).toDouble();
    final h = (player.state.height ?? 0).toDouble();
    if (w <= 0 || h <= 0) return null;
    final frameAspect = w / h;
    // Asume pillarbox 4:3 típico (Dragon Ball) dentro de frame ~16:9.
    if (frameAspect < 1.55 || frameAspect > 1.9) return null;
    const contentAspect = 4 / 3;
    if (contentAspect >= frameAspect - 0.01) {
      return const Rect.fromLTWH(0, 0, 1, 1);
    }
    final cropW = (contentAspect / frameAspect).clamp(0.0, 1.0);
    final left = ((1.0 - cropW) / 2).clamp(0.0, 1.0);
    return Rect.fromLTWH(left, 0, cropW, 1);
  }

  Rect? _computeContentRect(
    Uint8List bytes,
    int width,
    int height,
    int stride,
    int ri,
    int gi,
    int bi,
  ) {
    if (width <= 1 || height <= 1) return null;

    const stepX = 4;
    const stepY = 4;
    const blackLimit = 28;

    bool isBlack(int x, int y) {
      final i = y * stride + x * 4;
      final r = bytes[i + ri];
      final g = bytes[i + gi];
      final b = bytes[i + bi];
      return r <= blackLimit && g <= blackLimit && b <= blackLimit;
    }

    final samplesX = (width / stepX).ceil();
    final samplesY = (height / stepY).ceil();
    final minRowContent = math.max(2, (samplesX * 0.03).round());
    final minColContent = math.max(2, (samplesY * 0.03).round());

    int? top;
    int? bottom;
    for (var y = 0; y < height; y += stepY) {
      var content = 0;
      for (var x = 0; x < width; x += stepX) {
        if (!isBlack(x, y)) content++;
      }
      if (content >= minRowContent) {
        top ??= y;
        bottom = y;
      }
    }

    int? left;
    int? right;
    for (var x = 0; x < width; x += stepX) {
      var content = 0;
      for (var y = 0; y < height; y += stepY) {
        if (!isBlack(x, y)) content++;
      }
      if (content >= minColContent) {
        left ??= x;
        right = x;
      }
    }

    if (top == null || bottom == null || left == null || right == null) {
      return null;
    }

    final contentW = (right - left + stepX).clamp(1, width);
    final contentH = (bottom - top + stepY).clamp(1, height);
    if (contentW <= width * 0.3 || contentH <= height * 0.3) return null;

    // Las barras reales (letterbox/pillarbox) dejan el contenido pegado a al
    // menos un par de bordes. Evita recortar escenas oscuras con un objeto
    // brillante en el centro.
    final touchesHorizontal = contentW >= width * 0.95;
    final touchesVertical = contentH >= height * 0.95;
    if (!touchesHorizontal && !touchesVertical) return null;

    // Si apenas hay recorte, considera el frame completo.
    if (contentW >= width * 0.985 && contentH >= height * 0.985) {
      return const Rect.fromLTWH(0, 0, 1, 1);
    }

    return Rect.fromLTWH(
      left / width,
      top / height,
      (contentW / width).clamp(0.0, 1.0),
      (contentH / height).clamp(0.0, 1.0),
    );
  }

  void _scheduleAutoCropRetry() {
    if (_autoCropRetries >= 5) return;
    _autoCropRetries++;
    _autoCropRetryTimer?.cancel();
    _autoCropRetryTimer = Timer(const Duration(seconds: 2), () {
      if (videoFitMode.value == 1 || videoFitMode.value == 3) {
        _autoCropBlackBars();
      }
    });
  }

  // Limpia el recorte al salir de los modos Expandido/Auto-crop.
  void _resetAutoCrop() {
    _autoCropRetryTimer?.cancel();
    _autoCropWatchTimer?.cancel();
    _autoCropRetries = 0;
    contentCropRect.value = null;
    _autoCropAppliedForCurrent = false;
  }

  BoxFit get currentBoxFit {
    switch (videoFitMode.value) {
      case 1:
        return BoxFit.cover;
      case 2:
        return BoxFit.fill;
      case 3:
        return BoxFit.cover; // Video ya recortado por mpv.
      default:
        return BoxFit.contain;
    }
  }

  IconData get videoFitIcon {
    switch (videoFitMode.value) {
      case 1:
        return Icons.zoom_out_map;
      case 2:
        return Icons.crop_free;
      case 3:
        return Icons.crop;
      default:
        return Icons.fit_screen;
    }
  }

  String get videoFitLabel {
    switch (videoFitMode.value) {
      case 1:
        return 'Expandido';
      case 2:
        return 'Llenar';
      case 3:
        return 'Auto-crop';
      default:
        return 'Normal';
    }
  }

  // 切换画质
  switchQuality(String qualityUrl) async {
    final currentSecond = player.state.position.inSeconds;
    final headers = watchData!.headers;
    await player.open(
      Media(qualityUrl, httpHeaders: headers),
    );
    //跳轉到切換之前的時間
    Timer.periodic(const Duration(seconds: 1), (timer) {
      player.seek(Duration(seconds: currentSecond));
      if (player.state.position.inSeconds == currentSecond) {
        timer.cancel();
      }
    });
  }

  // 设置字幕
  setSubtitleTrack(SubtitleTrack subtitle) {
    player.setSubtitleTrack(subtitle);
    JiruHubStorage.setSetting(
      SettingKey.subtitleLastLanguageSelected,
      subtitle.language,
    );
    JiruHubStorage.setSetting(
      SettingKey.subtitleLastTitleSelected,
      subtitle.title,
    );
  }

  // 保存历史记录
  Future<void> _saveHistory({
    int? episodeIndex,
    int? positionSeconds,
    int? durationSeconds,
    bool allowScreenshot = true,
  }) async {
    final epIdx = episodeIndex ?? historyEpisodeIndex ?? index.value;
    if (epIdx < 0) return;
    if (epIdx >= playList.length && historyEpisodeIndex == null) return;
    final posSec = positionSeconds ?? player.state.position.inSeconds;
    final durSec = durationSeconds ?? player.state.duration.inSeconds;
    if (durSec <= 0 || posSec <= 0) {
      return;
    }

    final epName = epIdx < playList.length
        ? playList[epIdx].name
        : (historyEpisodeTitle ?? '');
    String? coverPath;
    try {
      final tempDir = JiruHubDirectory.getCacheDirectory;
      final coverDir = path.join(tempDir, 'history_cover');
      Directory(coverDir).createSync(recursive: true);
      final filename = '${title}_$epName';
      final file = File(path.join(
        coverDir,
        md5.convert(utf8.encode(filename)).toString(),
      ));
      Uint8List? data;
      if (allowScreenshot && _playerEverOpened) {
        try {
          data = await player.screenshot();
        } catch (e) {
          logger.warning('history screenshot error: $e');
        }
      }
      if (data != null && data.isNotEmpty) {
        try {
          if (file.existsSync()) file.deleteSync();
        } catch (_) {}
        await file.writeAsBytes(data, flush: true);
        coverPath = file.path;
      } else if (file.existsSync()) {
        coverPath = file.path;
      }
    } catch (e) {
      logger.warning('history cover error: $e');
    }

    // Si no hay captura, conservar la portada anterior o usar la portada de
    // la extensión para que la tarjeta del historial nunca quede vacía.
    History? existing;
    try {
      existing = await DatabaseService.getHistoryByPackageAndUrl(
        runtime.extension.package,
        detailUrl,
      );
    } catch (_) {}
    coverPath ??= existing?.cover;
    if (coverPath == null || coverPath.isEmpty) {
      final c = cover;
      if (c != null && c.isNotEmpty) coverPath = c;
    }

    logger.info('save history');
    try {
      await DatabaseService.putHistory(
        History()
          ..url = detailUrl
          ..cover = coverPath
          ..episodeGroupId = episodeGroupId
          ..package = runtime.extension.package
          ..type = runtime.extension.type
          ..episodeId = epIdx
          ..episodeTitle = epName
          ..title = title
          ..progress = posSec.toString()
          ..totalProgress = durSec.toString(),
      );
      if (Get.isRegistered<HomePageController>()) {
        await Get.find<HomePageController>().onRefresh();
      }
    } catch (e) {
      logger.warning('save history error: $e');
    }
  }

  // 判断文件是否是字幕
  _isSubtitle(String file) {
    return file.endsWith('.srt') ||
        file.endsWith('.vtt') ||
        file.endsWith(".ass");
  }

  // 发送消息
  sendMessage(Message message) {
    messageQueue.add(message);

    if (messageQueue.length == 1) {
      _processNextMessage();
    }
  }

  // 处理消息提示
  _processNextMessage() async {
    if (messageQueue.isEmpty) {
      cuurentMessageWidget.value = null;
      return;
    }

    final message = messageQueue.first;
    cuurentMessageWidget.value = message.child;
    // 等待消息显示完毕
    await Future.delayed(message.time);
    messageQueue.removeAt(0);
    _processNextMessage();
  }

  // 切换侧边栏
  toggleSideBar(SidebarTab tab) {
    if (showSidebar.value) {
      showSidebar.value = false;
      return;
    }
    initSidebarTab.value = tab;
    showSidebar.value = true;
  }

  // === Descargas offline ===

  void _refreshDownloadState() {
    if (index.value < 0 || index.value >= playList.length) {
      currentDownload.value = null;
      return;
    }
    currentDownload.value = DownloadService.to.taskForEpisode(
      runtime.extension.package,
      detailUrl,
      episodeGroupId,
      playList[index.value].url,
    );
  }

  /// Inicia la descarga del episodio actual para verlo sin conexión.
  DownloadTask startCurrentDownload() {
    final service = DownloadService.to;
    final episode = playList[index.value];
    final task = service.start(
      runtime: runtime,
      title: title,
      cover: cover,
      detailUrl: detailUrl,
      episodeGroupId: episodeGroupId,
      episodeIndex: index.value,
      episode: episode,
    );
    currentDownload.value = task;
    return task;
  }

  Future<void> cancelCurrentDownload() async {
    final task = currentDownload.value;
    if (task == null) return;
    await DownloadService.to.cancel(task.meta.id);
    _refreshDownloadState();
  }

  Future<void> deleteCurrentDownload() async {
    final task = currentDownload.value;
    if (task == null) return;
    await DownloadService.to.delete(task.meta.id);
    _refreshDownloadState();
  }

  void retryCurrentDownload() {
    final task = currentDownload.value;
    if (task == null) {
      startCurrentDownload();
      return;
    }
    DownloadService.to.retry(task.meta.id);
    _refreshDownloadState();
  }

  // 添加本地字幕文件
  addSubtitleFile() async {
    final file = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['srt', 'vtt'],
      allowMultiple: false,
    );
    if (file == null) {
      return;
    }
    final data = File(file.files.first.path!).readAsStringSync();
    subtitles.add(
      SubtitleTrack.data(
        data,
        title: file.files.first.name,
      ),
    );
  }

  // 连接 DLNA 设备
  connectDLNADevice(DLNADevice device) async {
    if (watchData == null) {
      sendMessage(Message(Text('等待视频加载'.i18n)));
      return;
    }
    final url = watchData!.url;
    dlnaDevice.value = device;
    await device.setUrl(url);
    await device.play();
    await player.stop();
    _dlnaTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _getDLNAStatus();
    });
  }

  // 断开 DLNA 设备
  disconnectDLNADevice() async {
    if (dlnaDevice.value == null) {
      return;
    }
    final device = dlnaDevice.value!;
    dlnaDevice.value = null;
    device.stop();
    _dlnaTimer?.cancel();
  }

  // 获取 DLNA 播放状态
  _getDLNAStatus() async {
    final device = dlnaDevice.value;
    if (device == null) {
      return;
    }
    final transportInfo = await device.getTransportInfo();
    if (transportInfo.contains("PLAYING")) {
      isPlaying.value = true;
    } else {
      isPlaying.value = false;
    }
    final dlnaPosition = await device.position();
    final positionParser = PositionParser(dlnaPosition);
    final absTimeArr = positionParser.AbsTime.split(":");
    final absTime = Duration(
      hours: int.parse(absTimeArr[0]),
      minutes: int.parse(absTimeArr[1]),
      seconds: int.parse(absTimeArr[2]),
    );
    position.value = absTime;
    positionParser.TrackDurationInt;
    duration.value = Duration(seconds: positionParser.TrackDurationInt);
  }

  // Abre directamente medios con extensión conocida: el HEAD previo repetía
  // una petición de red y añadía latencia antes de empezar a reproducir.
  // Para URLs opacas aún hacemos una comprobación breve de tipo/conectividad.
  Future<bool> _tryOpenPlayer(
    String url,
    Map<String, String>? headers, {
    bool skipPreflight = false,
  }) async {
    if (url.startsWith('error://')) {
      logger.severe('URL de error recibida: $url');
      return false;
    }
    final mediaPath = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    final hasKnownMediaExtension =
        mediaPath.endsWith('.m3u8') || mediaPath.endsWith('.mp4');
    if (!skipPreflight &&
        !hasKnownMediaExtension &&
        await _isPlayableUrl(url, headers) == false) {
      return false;
    }
    _playerEverOpened = true;
    // Configurar propiedades MPV nativas para CDNs que requieren Referer
    // en cada segmento HLS (Netu, cfglobalcdn, etc.).
    // httpHeaders en Media() maneja la solicitud inicial, pero
    // NativePlayer.setProperty garantiza que libavformat lo propague
    // a todos los segmentos del stream.
    try {
      final np = player.platform as NativePlayer;
      if (headers != null) {
        final referer = headers['Referer'] ?? headers['referer'];
        final ua = headers['User-Agent'] ?? headers['user-agent'];
        if (referer != null && referer.isNotEmpty) {
          await np.setProperty('referrer', referer);
        }
        if (ua != null && ua.isNotEmpty) {
          await np.setProperty('user-agent', ua);
        }
      }
    } catch (_) {} // No-op si no es NativePlayer (p.ej. web)
    await player.open(Media(url, httpHeaders: headers));
    return true;
  }


  // HEAD breve solo para URLs sin extensión de medio conocida. Algunos
  // servidores no implementan HEAD, así que cualquier error no concluyente
  // deja que libmpv intente reproducir la URL.
  Future<bool?> _isPlayableUrl(String url, Map<String, String>? headers) async {
    try {
      final response = await dio.head(
        url,
        options: Options(
          headers: headers,
          followRedirects: true,
          connectTimeout: const Duration(seconds: 2),
          receiveTimeout: const Duration(seconds: 2),
          sendTimeout: const Duration(seconds: 2),
        ),
      );
      final contentType =
          response.headers.value('content-type')?.toLowerCase() ?? '';
      if (contentType.contains('text/html') ||
          contentType.contains('text/plain')) {
        logger.severe(
            'URL no es un medio válido (content-type: $contentType): $url');
        return false;
      }
      return true;
    } on DioException catch (e) {
      if (e.error is SocketException) {
        logger.severe('Host inalcanzable: $url — ${e.error}');
        return false;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // Failover automático desde el error listener de media_kit.
  // Itera los servidores disponibles e intenta abrir el primero que funcione.
  Future<void> _tryServerFailover() async {
    try {
      for (final entry in availableServers.entries) {
        if (entry.key == currentServerName.value) continue;
        logger.info('Auto-failover → probando servidor: ${entry.key}');
        serverFailedMessage.value =
            'Probando servidor "${entry.key}"...';
        try {
          var alt = await runtime.watch(entry.value) as ExtensionBangumiWatch;
          if (alt.url.startsWith('error://')) {
            final errorMsg = alt.url.replaceFirst('error://', '');
            logger.severe('Auto-failover ${entry.key}: error ($errorMsg)');
            continue;
          }
          bool altWorked = await _tryOpenPlayer(
            alt.url,
            alt.headers,
            skipPreflight: true,
          );
          if (altWorked) {
            currentServerName.value = entry.key;
            watchData = alt;
            serverFailedMessage.value = '';
            logger.info('Auto-failover exitoso: ${entry.key}');
            _failoverInProgress = false;
            return;
          }
        } catch (e) {
          logger.severe('Auto-failover ${entry.key} excepción: $e');
        }
      }
      // Todos los servidores fallaron
      logger.severe('Auto-failover: todos los servidores fallaron');
      serverFailedMessage.value =
          'Ningún servidor disponible desde tu red.\n'
          'Prueba con una VPN o elige otro episodio.';
      await _safePlayerInit();
    } finally {
      _failoverInProgress = false;
    }
  }

  // Inicializa mpv con una fuente local de video negro (sin red).
  // REQUERIDO antes de que el usuario navegue atrás cuando player.open()
  // nunca fue llamado: sin esto, mpv_render_context_free (video_output_dispose)
  // crashea con SIGSEGV porque el pipeline de render nunca procesó frames.
  // Solo se ejecuta una vez por ciclo de vida del controller (usa _playerEverOpened).
  Future<void> _safePlayerInit() async {
    if (_playerEverOpened) return;
    _playerEverOpened = true;
    try {
      // av://lavfi:color genera frames localmente sin red — siempre disponible
      // play:false evita que mpv empiece a reproducir (wakelock=1)
      await player.open(
        Media('av://lavfi:color=black:size=2x2:rate=1'),
        play: false,
      );
      // Esperar a que mpv procese el open antes de stop()
      await Future.delayed(const Duration(milliseconds: 300));
      await player.stop();
      // Esperar a que el stop complete (estado 'idle') antes de retornar
      // Si retornamos muy rápido y el usuario navega atrás, video_output_dispose
      // puede correr mientras el stop aún está en progreso → crash
      await Future.delayed(const Duration(milliseconds: 500));
      logger.info('_safePlayerInit completado');
    } catch (e) {
      logger.severe('_safePlayerInit error: $e');
      try {
        await Future.delayed(const Duration(milliseconds: 500));
        await player.stop();
      } catch (_) {}
    }
  }

  // 播放器相关操作
  playOrPause() async {
    if (dlnaDevice.value == null) {
      player.playOrPause();
      return;
    }
    if (isPlaying.value) {
      await dlnaDevice.value!.pause();
    } else {
      await dlnaDevice.value!.play();
    }
  }

  seek(Duration duration) async {
    if (dlnaDevice.value == null) {
      player.seek(duration);
      return;
    }
    final curr = await dlnaDevice.value!.position();
    final diff = duration - position.value;
    await dlnaDevice.value!.seekByCurrent(curr, diff.inSeconds);
  }

  @override
  void onClose() async {
    _historyTimer?.cancel();
    _autoCropRetryTimer?.cancel();
    _autoCropWatchTimer?.cancel();
    final posBeforeClose = player.state.position.inSeconds > 0
        ? player.state.position.inSeconds
        : _lastPos.inSeconds;
    final durBeforeClose = player.state.duration.inSeconds > 0
        ? player.state.duration.inSeconds
        : _lastDur.inSeconds;
    if (JiruHubStorage.getSetting(SettingKey.autoTracking) && anilistID != "") {
      AniListProvider.editList(
        status: AnilistMediaListStatus.current,
        progress: playIndex + 1,
        mediaId: anilistID,
      );
    }
    if (Platform.isAndroid) {
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
      );
      // 如果是平板则不改变
      // 切换回竖屏
      if (!LayoutUtils.isTablet) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    }
    _dlnaTimer?.cancel();
    try { player.pause(); } catch (_) {}
    // Guardar el historial antes de detener el reproductor: así se conserva la
    // captura del frame actual y el progreso exacto aunque el cierre sea rápido.
    if (_playerEverOpened && posBeforeClose > 0 && durBeforeClose > 0) {
      try {
        await _saveHistory(
          positionSeconds: posBeforeClose,
          durationSeconds: durBeforeClose,
        );
      } catch (_) {}
    }
    if (!_playerEverOpened) {
      // Si nunca se abrió un source, inicializar el pipeline de render con
      // un source local antes de stop/dispose para evitar SIGSEGV en libmpv.
      try {
        await _safePlayerInit();
      } catch (_) {
        try { await player.stop(); } catch (_) {}
      }
    } else {
      try {
        await player.stop();
        await Future.delayed(const Duration(milliseconds: 400));
      } catch (_) {}
    }
    try {
      player.dispose();
    } catch (e) {
      logger.severe('player.dispose error: $e');
    }
    logger.info('dispose video controller');
    super.onClose();
  }
}

class Message {
  final Widget child;
  final Duration time;
  Message(this.child, {this.time = const Duration(seconds: 3)});
}
