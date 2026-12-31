import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:flutter_i18n/flutter_i18n.dart';
import 'package:get/get.dart';
import 'package:jiruhub/data/services/download_service.dart';
import 'package:jiruhub/data/services/watched_service.dart';
import 'package:jiruhub/models/extension.dart';
import 'package:jiruhub/controllers/detail_controller.dart';
import 'package:jiruhub/views/widgets/button.dart';
import 'package:jiruhub/views/widgets/detail/detail_continue_play.dart';
import 'package:jiruhub/utils/jiruhub_storage.dart';
import 'package:jiruhub/views/widgets/card_tile.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/views/widgets/messenger.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';
import 'package:jiruhub/utils/theme.dart';

/// Botones de episodio con acento amarillo: fondo oscuro, texto blanco y
/// borde/realce amarillo al pasar el ratón.
final _episodeButtonStyle = fluent.ButtonStyle(
  backgroundColor: fluent.WidgetStateProperty.resolveWith((states) {
    if (states.isHovered || states.isPressed || states.isFocused) {
      return JiruColors.yellow.withValues(alpha: 0.22);
    }
    return const Color(0xFF1A1A1A);
  }),
  foregroundColor: fluent.WidgetStateProperty.resolveWith((states) {
    if (states.isHovered || states.isPressed || states.isFocused) {
      return JiruColors.yellow;
    }
    return Colors.white;
  }),
  shape: const fluent.WidgetStatePropertyAll(
    RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(10)),
      side: BorderSide(color: Color(0x66FFC107)),
    ),
  ),
);

class DetailEpisodes extends StatefulWidget {
  const DetailEpisodes({
    super.key,
    this.tag,
  });
  final String? tag;

  @override
  State<DetailEpisodes> createState() => _DetailEpisodesState();
}

class _DetailEpisodesState extends State<DetailEpisodes> {
  late DetailPageController c = Get.find<DetailPageController>(tag: widget.tag);
  List<fluent.ComboBoxItem<int>>? comboBoxItems;
  List<DropdownMenuItem<int>>? dropdownItems;
  late List<ExtensionEpisodeGroup> episodes = [];
  late String listMode = JiruHubStorage.getSetting(SettingKey.listMode);
  bool isRevered = false;

  /// Se pueden descargar episodios de anime y capítulos de manga.
  bool get _canDownload =>
      c.type == ExtensionType.bangumi || c.type == ExtensionType.manga;

  bool _isRead(
    Set<String> watchedSnapshot,
    ExtensionEpisode episode,
  ) {
    if (c.type != ExtensionType.manga) return false;
    return watchedSnapshot.contains(
      WatchedService.keyFor(
        c.package,
        c.url,
        c.selectEpGroup.value,
        episode.url,
      ),
    );
  }

  void _startDownload(
    BuildContext context,
    ExtensionEpisode episode,
    int episodeIndex,
  ) {
    final runtime = c.runtime.value;
    if (runtime == null || c.detail == null) {
      showPlatformSnackbar(
        context: context,
        content: FlutterI18n.translate(
          context,
          'common.extension-missing',
          translationParams: {'package': c.package},
        ),
        severity: fluent.InfoBarSeverity.error,
      );
      return;
    }
    DownloadService.to.start(
      runtime: runtime,
      title: c.detail!.title,
      cover: c.detail!.cover,
      detailUrl: c.url,
      episodeGroupId: c.selectEpGroup.value,
      episodeIndex: episodeIndex,
      episode: episode,
    );
    showPlatformSnackbar(
      context: context,
      content: 'downloads.started'.i18n.replaceAll('{episode}', episode.name),
    );
  }

  void _retryDownload(DownloadTask task) {
    task.runtime ??= c.runtime.value;
    DownloadService.to.retry(task.meta.id);
  }

  Future<void> _confirmDeleteDownload(
    BuildContext context,
    DownloadTask task,
  ) async {
    final confirmed = await showPlatformDialog(
      context: context,
      title: 'common.delete'.i18n,
      content: Text(
        'downloads.delete-confirm'.i18n
            .replaceAll('{episode}', task.meta.episodeTitle),
      ),
      actions: [
        PlatformButton(
          child: Text('common.cancel'.i18n),
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).pop(false),
        ),
        PlatformButton(
          child: Text('common.delete'.i18n),
          onPressed: () =>
              Navigator.of(context, rootNavigator: true).pop(true),
        ),
      ],
    );
    if (confirmed == true) {
      await DownloadService.to.delete(task.meta.id);
    }
  }

  Widget _downloadButtonAndroid(
    BuildContext context,
    ExtensionEpisode episode,
    int episodeIndex,
  ) {
    return Obx(() {
      final service = DownloadService.to;
      final task = service.taskForEpisode(
        c.package,
        c.url,
        c.selectEpGroup.value,
        episode.url,
      );
      if (task == null) {
        return IconButton(
          tooltip: 'downloads.download'.i18n,
          icon: const Icon(Icons.download_rounded),
          onPressed: () => _startDownload(context, episode, episodeIndex),
        );
      }
      switch (task.status.value) {
        case DownloadStatus.queued:
        case DownloadStatus.downloading:
          return IconButton(
            tooltip: 'downloads.cancel'.i18n,
            icon: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                value: task.status.value == DownloadStatus.queued
                    ? null
                    : task.progress.value,
                strokeWidth: 2.5,
                color: JiruColors.yellow,
              ),
            ),
            onPressed: () => service.cancel(task.meta.id),
          );
        case DownloadStatus.done:
          return IconButton(
            tooltip: 'common.delete'.i18n,
            icon: const Icon(
              Icons.download_done_rounded,
              color: JiruColors.yellow,
            ),
            onPressed: () => _confirmDeleteDownload(context, task),
          );
        case DownloadStatus.failed:
          return IconButton(
            tooltip: 'common.retry'.i18n,
            icon: const Icon(Icons.refresh_rounded, color: Colors.redAccent),
            onPressed: () => _retryDownload(task),
          );
      }
    });
  }

  Widget _downloadButtonDesktop(
    BuildContext context,
    ExtensionEpisode episode,
    int episodeIndex,
  ) {
    return Obx(() {
      final service = DownloadService.to;
      final task = service.taskForEpisode(
        c.package,
        c.url,
        c.selectEpGroup.value,
        episode.url,
      );
      if (task == null) {
        return fluent.Tooltip(
          message: 'downloads.download'.i18n,
          child: fluent.IconButton(
            iconButtonMode: fluent.IconButtonMode.small,
            icon: const Icon(fluent.FluentIcons.download, size: 14),
            onPressed: () => _startDownload(context, episode, episodeIndex),
          ),
        );
      }
      switch (task.status.value) {
        case DownloadStatus.queued:
        case DownloadStatus.downloading:
          return fluent.Tooltip(
            message: 'downloads.cancel'.i18n,
            child: fluent.IconButton(
              iconButtonMode: fluent.IconButtonMode.small,
              icon: SizedBox(
                width: 14,
                height: 14,
                child: fluent.ProgressRing(
                  value: task.status.value == DownloadStatus.queued
                      ? null
                      : task.progress.value * 100,
                  strokeWidth: 2.5,
                ),
              ),
              onPressed: () => service.cancel(task.meta.id),
            ),
          );
        case DownloadStatus.done:
          return fluent.Tooltip(
            message: 'common.delete'.i18n,
            child: fluent.IconButton(
              iconButtonMode: fluent.IconButtonMode.small,
              icon: const Icon(
                fluent.FluentIcons.check_mark,
                size: 14,
                color: JiruColors.yellow,
              ),
              onPressed: () => _confirmDeleteDownload(context, task),
            ),
          );
        case DownloadStatus.failed:
          return fluent.Tooltip(
            message: 'common.retry'.i18n,
            child: fluent.IconButton(
              iconButtonMode: fluent.IconButtonMode.small,
              icon: const Icon(
                fluent.FluentIcons.refresh,
                size: 14,
                color: Colors.redAccent,
              ),
              onPressed: () => _retryDownload(task),
            ),
          );
      }
    });
  }

  Widget _buildAndroidEpisodes(
    BuildContext context,
    Set<String> watchedSnapshot,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // select 选择框
        if (episodes.isNotEmpty) ...[
          Container(
              margin: const EdgeInsets.only(left: 8, top: 5, right: 8),
              padding:
                  const EdgeInsets.only(left: 20, right: 20, top: 5, bottom: 5),
              decoration: BoxDecoration(
                // 背景颜色为 primaryContainer
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: const BorderRadius.all(
                  Radius.circular(10),
                ),
              ),
              child: DropdownButton<int>(
                // 内容为 primary 颜色
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
                isExpanded: true,
                underline: const SizedBox(),
                value: c.selectEpGroup.value,
                items: dropdownItems,
                onChanged: (value) {
                  setState(() {
                    c.selectEpGroup.value = value!;
                  });
                },
              )),
          Container(
            margin: const EdgeInsets.only(left: 16, top: 10),
            child: Row(children: [
              Text(
                FlutterI18n.translate(
                  context,
                  'detail.total-episodes',
                  translationParams: {
                    'total':
                        episodes[c.selectEpGroup.value].urls.length.toString(),
                  },
                ),
                style: const TextStyle(
                  fontSize: 18,
                ),
              ),
              Transform.flip(
                flipY: isRevered,
                child: IconButton(
                  onPressed: () {
                    setState(() {
                      isRevered = !isRevered;
                    });
                  },
                  icon: const Icon(Icons.sort_rounded),
                ),
              )
            ]),
          )
        ],
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(0),
            itemCount: episodes.isEmpty
                ? 0
                : episodes[c.selectEpGroup.value].urls.length,
            itemBuilder: (context, index) {
              final urls = episodes[c.selectEpGroup.value].urls;
              final actualIndex = isRevered ? urls.length - 1 - index : index;
              final episode = urls[actualIndex];
              final isRead = _isRead(watchedSnapshot, episode);
              return ListTile(
                leading: Icon(
                  isRead ? Icons.check_circle_rounded : Icons.play_arrow_rounded,
                  color: isRead ? Colors.grey : JiruColors.yellow,
                ),
                title: Opacity(
                  opacity: isRead ? 0.45 : 1.0,
                  child: Text(
                    episode.name,
                    style: TextStyle(color: isRead ? Colors.grey : null),
                  ),
                ),
                trailing: _canDownload
                    ? _downloadButtonAndroid(context, episode, actualIndex)
                    : null,
                onTap: () {
                  c.goWatch(
                    context,
                    episodes[c.selectEpGroup.value].urls,
                    actualIndex,
                    c.selectEpGroup.value,
                  );
                },
              );
            },
          ),
        )
      ],
    );
  }

  Widget _buildDesktopEpisodes(
    BuildContext context,
    Set<String> watchedSnapshot,
  ) {
    late String episodesString;
    if (c.type == ExtensionType.bangumi) {
      episodesString = 'video.episodes'.i18n;
    } else {
      episodesString = 'reader.chapters'.i18n;
    }

    Widget cardTile(Widget child) {
      return CardTile(
        title: episodesString,
        leading: Row(children: [
          fluent.IconButton(
            icon: Icon(
              listMode == "grid"
                  ? fluent.FluentIcons.view_list
                  : fluent.FluentIcons.grid_view_medium,
            ),
            onPressed: () {
              setState(() {
                listMode == "grid" ? listMode = "list" : listMode = "grid";
                JiruHubStorage.setSetting(SettingKey.listMode, listMode);
              });
            },
          ),
          fluent.IconButton(
            icon: isRevered
                ? const Icon(fluent.FluentIcons.sort_lines_ascending)
                : const Icon(fluent.FluentIcons.sort_lines),
            onPressed: () {
              setState(() {
                isRevered = !isRevered;
                // JiruHubStorage.setSetting(SettingKey.listMode, listMode);
              });
            },
          )
        ]),
        trailing: Row(
          children: [
            const DetailContinuePlay(),
            const SizedBox(width: 8),
            fluent.ComboBox<int>(
              items: comboBoxItems,
              value: c.selectEpGroup.value,
              onChanged: (value) {
                setState(() {
                  c.selectEpGroup.value = value!;
                });
              },
            )
          ],
        ),
        child: Container(
          constraints: const BoxConstraints(
            maxHeight: 500,
          ),
          child: child,
        ),
      );
    }

    if (listMode == "grid") {
      return cardTile(
        LayoutBuilder(
          builder: (context, constraints) {
            return GridView.builder(
              reverse: isRevered,
              shrinkWrap: true,
              itemCount: episodes.isEmpty
                  ? 0
                  : episodes[c.selectEpGroup.value].urls.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: constraints.maxWidth ~/ 180,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
                childAspectRatio: 5,
              ),
              itemBuilder: (context, index) {
                final episode = episodes[c.selectEpGroup.value].urls[index];
                final isRead = _isRead(watchedSnapshot, episode);
                return Row(
                  children: [
                    Expanded(
                      child: fluent.Button(
                        style: _episodeButtonStyle,
                        child: Center(
                          child: Opacity(
                            opacity: isRead ? 0.45 : 1.0,
                            child: Text(
                              episode.name,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isRead ? Colors.grey : null,
                              ),
                            ),
                          ),
                        ),
                        onPressed: () async {
                          c.goWatch(
                            context,
                            episodes[c.selectEpGroup.value].urls,
                            index,
                            c.selectEpGroup.value,
                          );
                        },
                      ),
                    ),
                    if (_canDownload) ...[
                      const SizedBox(width: 4),
                      _downloadButtonDesktop(context, episode, index),
                    ],
                  ],
                );
              },
            );
          },
        ),
      );
    }

    return cardTile(
      ListView.builder(
        shrinkWrap: true,
        reverse: isRevered,
        padding: const EdgeInsets.all(0),
        itemCount:
            episodes.isEmpty ? 0 : episodes[c.selectEpGroup.value].urls.length,
        itemBuilder: (context, index) {
          final episode = episodes[c.selectEpGroup.value].urls[index];
          final isRead = _isRead(watchedSnapshot, episode);
          return fluent.ListTile(
            leading: Icon(
              isRead ? fluent.FluentIcons.check_mark : fluent.FluentIcons.play,
              size: 14,
              color: isRead ? Colors.grey : JiruColors.yellow,
            ),
            title: Opacity(
              opacity: isRead ? 0.45 : 1.0,
              child: Text(
                episode.name,
                style: TextStyle(color: isRead ? Colors.grey : null),
              ),
            ),
            trailing: _canDownload
                ? _downloadButtonDesktop(context, episode, index)
                : null,
            onPressed: () {
              c.goWatch(
                context,
                episodes[c.selectEpGroup.value].urls,
                index,
                c.selectEpGroup.value,
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      episodes = c.isLoading.value ? [] : c.detail!.episodes ?? [];
      // Leer el conjunto observable aquí mantiene la lista sincronizada cuando
      // se termina de leer un capítulo en el lector.
      final watchedSnapshot = WatchedService.to.keys.toSet();
      dropdownItems = [
        for (var i = 0; i < episodes.length; i++)
          DropdownMenuItem<int>(
            value: i,
            child: Text(episodes[i].title),
          )
      ];
      comboBoxItems = [
        for (var i = 0; i < episodes.length; i++)
          fluent.ComboBoxItem<int>(
            value: i,
            child: Text(episodes[i].title),
          )
      ];
      return PlatformBuildWidget(
        androidBuilder: (context) =>
            _buildAndroidEpisodes(context, watchedSnapshot),
        desktopBuilder: (context) =>
            _buildDesktopEpisodes(context, watchedSnapshot),
      );
    });
  }
}
