import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:jiruhub/controllers/watch/video_controller.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/views/pages/watch/video/video_player_desktop_controls.dart';
import 'package:jiruhub/views/pages/watch/video/video_player_mobile_controls.dart';

class VideoPlayerConten extends StatelessWidget {
  const VideoPlayerConten({
    super.key,
    required this.tag,
  });
  final String tag;

  @override
  Widget build(BuildContext context) {
    final c = Get.find<VideoPlayerController>(tag: tag);
    // El video ocupa toda la pantalla física (incluido el notch). Los controles
    // leen viewPadding por separado para no quedar tapados por la cámara.
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.removePadding(
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
      ),
      child: ColoredBox(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Obx(() => _buildVideo(c)),
            // Los controles/subtítulos van fuera del Transform para que no se
            // zoomen ni se desplacen junto con el video.
            if (Platform.isAndroid || kPhonePreview)
              VideoPlayerMobileControls(controller: c)
            else
              VideoPlayerDesktopControls(controller: c),
          ],
        ),
      ),
    );
  }

  Widget _buildVideo(VideoPlayerController c) {
    final mode = c.videoFitMode.value;
    if (mode == 0 || mode == 2) {
      return _video(c, mode == 2 ? BoxFit.fill : BoxFit.contain);
    }

    // Modos Expandido/Auto-crop: recorta las barras negras internas y escala
    // el contenido para llenar la pantalla sin deformarlo.
    return ValueListenableBuilder<Rect?>(
      valueListenable: c.videoController.rect,
      builder: (context, videoRect, _) {
        final w =
            videoRect?.width ?? (c.player.state.width?.toDouble() ?? 16.0);
        final h =
            videoRect?.height ?? (c.player.state.height?.toDouble() ?? 9.0);
        if (w <= 0 || h <= 0) return _video(c, BoxFit.contain);

        return LayoutBuilder(
          builder: (context, constraints) {
            final sw = constraints.maxWidth;
            final sh = constraints.maxHeight;
            final crop =
                c.contentCropRect.value ?? const Rect.fromLTWH(0, 0, 1, 1);

            final cropW = (crop.width * w).clamp(1.0, w);
            final cropH = (crop.height * h).clamp(1.0, h);
            final cropX = crop.left * w;
            final cropY = crop.top * h;

            // Escala de BoxFit.contain del frame completo.
            final containScale = math.min(sw / w, sh / h);
            final offsetX = (sw - w * containScale) / 2;
            final offsetY = (sh - h * containScale) / 2;

            // Zoom uniforme (cover) sobre el rectángulo de contenido.
            final zoom = math.max(
              sw / (cropW * containScale),
              sh / (cropH * containScale),
            );
            final translateX =
                sw / 2 - zoom * (offsetX + (cropX + cropW / 2) * containScale);
            final translateY =
                sh / 2 - zoom * (offsetY + (cropY + cropH / 2) * containScale);

            return ClipRect(
              child: Transform(
                alignment: Alignment.topLeft,
                transform: Matrix4.identity()
                  ..translate(translateX, translateY)
                  ..scale(zoom),
                child: SizedBox(
                  width: sw,
                  height: sh,
                  child: _video(c, BoxFit.contain),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _video(VideoPlayerController c, BoxFit fit) {
    return Video(
      controller: c.videoController,
      fit: fit,
      fill: Colors.black,
      subtitleViewConfiguration: const SubtitleViewConfiguration(
        visible: false,
      ),
      controls: (_) => const SizedBox.shrink(),
    );
  }
}
