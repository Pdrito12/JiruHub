import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:jiruhub/models/extension.dart';
import 'package:jiruhub/controllers/watch/video_controller.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/views/pages/watch/video/video_player_sidebar.dart';
import 'package:jiruhub/views/pages/watch/video/video_player_content.dart';
import 'package:jiruhub/data/services/extension_service.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';

class VideoPlayer extends StatefulWidget {
  const VideoPlayer({
    super.key,
    required this.playList,
    required this.runtime,
    required this.episodeGroupId,
    required this.playerIndex,
    required this.title,
    required this.detailUrl,
    required this.anilistID,
    this.cover,
    this.historyEpisodeIndex,
    this.historyEpisodeTitle,
  });

  final String title;
  final List<ExtensionEpisode> playList;
  final String detailUrl;
  final int playerIndex;
  final int episodeGroupId;
  final ExtensionService runtime;
  final String anilistID;
  final String? cover;
  final int? historyEpisodeIndex;
  final String? historyEpisodeTitle;

  @override
  State<VideoPlayer> createState() => _VideoPlayerState();
}

class _VideoPlayerState extends State<VideoPlayer> {
  late VideoPlayerController _c;

  @override
  void initState() {
    _c = Get.put(
      VideoPlayerController(
        title: widget.title,
        playList: widget.playList,
        detailUrl: widget.detailUrl,
        playIndex: widget.playerIndex,
        episodeGroupId: widget.episodeGroupId,
        runtime: widget.runtime,
        anilistID: widget.anilistID,
        cover: widget.cover,
        historyEpisodeIndex: widget.historyEpisodeIndex,
        historyEpisodeTitle: widget.historyEpisodeTitle,
      ),
      tag: widget.title,
    );
    // En escritorio el ancho del vídeo se anima y el panel se abre al terminar
    // la animación (`AnimatedContainer.onEnd`). En móvil el panel se superpone,
    // así que abrimos/cerramos directamente.
    if (Platform.isAndroid || kPhonePreview) {
      ever(_c.showSidebar, (value) => _c.isOpenSidebar.value = value);
    }
    super.initState();
  }

  @override
  void dispose() {
    Get.delete<VideoPlayerController>(tag: widget.title);
    super.dispose();
  }

  _buildContent() {
    final isMobile = Platform.isAndroid || kPhonePreview;
    return Obx(() {
      final size = MediaQuery.of(context).size;
      final videoArea = Stack(
        children: [
          Positioned.fill(child: VideoPlayerConten(tag: widget.title)),
          // 消息弹出
          if (_c.cuurentMessageWidget.value != null)
            Positioned(
              left: 0,
              bottom: 100,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                  ),
                ),
                constraints: BoxConstraints(
                  maxHeight: 200,
                  maxWidth: size.width,
                ),
                child: DefaultTextStyle(
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                  child: _c.cuurentMessageWidget.value!,
                ),
              ).animate().fade(),
            ),
        ],
      );

      // En el teléfono la lista de episodios/ajustes se muestra encima del
      // video, no al lado: la pantalla es demasiado estrecha para partirla.
      if (isMobile) {
        return Stack(
          fit: StackFit.expand,
          children: [
            videoArea,
            if (_c.isOpenSidebar.value)
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: math.min(360, size.width * 0.88),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: JiruColors.black,
                    border: Border(
                      left: BorderSide(
                        color: JiruColors.yellow.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  child: VideoPlayerSidebar(
                    controller: _c,
                  ),
                ),
              ),
          ],
        );
      }

      return Row(
        children: [
          AnimatedContainer(
            onEnd: () {
              _c.isOpenSidebar.value = _c.showSidebar.value;
            },
            width: _c.showSidebar.value ? size.width - 300 : size.width,
            duration: const Duration(milliseconds: 120),
            child: videoArea,
          ),
          if (_c.isOpenSidebar.value)
            Expanded(
              child: VideoPlayerSidebar(
                controller: _c,
              ),
            )
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return PlatformBuildWidget(
      androidBuilder: (context) => Theme(
        data: jiruMaterialTheme(Brightness.dark),
        child: Scaffold(
          backgroundColor: Colors.black,
          extendBody: true,
          extendBodyBehindAppBar: true,
          body: _buildContent(),
        ),
      ),
      desktopBuilder: ((context) => _buildContent()),
    );
  }
}
