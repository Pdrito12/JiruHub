import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:flutter_i18n/flutter_i18n.dart';
import 'package:get/get.dart';
import 'package:jiruhub/data/services/download_service.dart';
import 'package:jiruhub/models/extension.dart';
import 'package:jiruhub/utils/extension.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/views/pages/watch/watch_page.dart';
import 'package:jiruhub/views/widgets/button.dart';
import 'package:jiruhub/views/widgets/messenger.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';

/// Lista de episodios descargados (y descargas en curso) para verlos sin
/// conexión. Se puede reproducir, cancelar, reintentar o borrar cada una.
class DownloadsPage extends StatelessWidget {
  const DownloadsPage({super.key});

  String _errorText(String raw) {
    if (raw.startsWith('downloads.')) return raw.i18n;
    return raw;
  }

  String _statusText(DownloadTask task) {
    switch (task.status.value) {
      case DownloadStatus.queued:
        return 'downloads.queued'.i18n;
      case DownloadStatus.downloading:
        final pct =
            (task.progress.value * 100).clamp(0, 100).toStringAsFixed(0);
        return '$pct% · ${DownloadService.formatBytes(task.receivedBytes.value)}';
      case DownloadStatus.done:
        return '${'downloads.downloaded'.i18n} · '
            '${DownloadService.formatBytes(task.meta.sizeBytes)}';
      case DownloadStatus.failed:
        return _errorText(task.error.value);
    }
  }

  void _play(BuildContext context, DownloadMeta meta) {
    final runtime = ExtensionUtils.runtimes[meta.package];
    if (runtime == null) {
      showPlatformSnackbar(
        context: context,
        content: FlutterI18n.translate(
          context,
          'common.extension-missing',
          translationParams: {'package': meta.package},
        ),
        severity: fluent.InfoBarSeverity.error,
      );
      return;
    }
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondaryAnimation) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(
              CurvedAnimation(parent: animation, curve: Curves.ease),
            ),
            child: WatchPage(
              cover: meta.cover,
              playList: [
                ExtensionEpisode(name: meta.episodeTitle, url: meta.episodeUrl),
              ],
              package: meta.package,
              playerIndex: 0,
              title: meta.title,
              episodeGroupId: meta.episodeGroupId,
              detailUrl: meta.detailUrl,
              anilistID: '',
              historyEpisodeIndex: meta.episodeIndex,
              historyEpisodeTitle: meta.episodeTitle,
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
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

  void _retry(DownloadTask task) {
    final runtime = ExtensionUtils.runtimes[task.meta.package];
    task.runtime ??= runtime;
    DownloadService.to.retry(task.meta.id);
  }

  Widget _buildAndroid(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('downloads.title'.i18n),
      ),
      body: _buildBody(context, true),
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final service = DownloadService.to;
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'downloads.title'.i18n,
                style: fluent.FluentTheme.of(context).typography.subtitle,
              ),
              const Spacer(),
              Obx(() {
                final tasks = service.downloads;
                if (tasks.isEmpty) return const SizedBox.shrink();
                final total =
                    tasks.fold<int>(0, (sum, t) => sum + t.meta.sizeBytes);
                return Text(
                  '${tasks.length} · ${DownloadService.formatBytes(total)}',
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                );
              }),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(child: _buildBody(context, false)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, bool isAndroid) {
    final service = DownloadService.to;
    return Obx(() {
      final tasks = service.downloads;
      if (tasks.isEmpty) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isAndroid
                    ? Icons.download_for_offline_outlined
                    : fluent.FluentIcons.cloud_download,
                size: 42,
                color: Colors.grey,
              ),
              const SizedBox(height: 10),
              Text(
                'downloads.empty'.i18n,
                style: const TextStyle(color: Colors.grey, fontSize: 15),
              ),
            ],
          ),
        );
      }
      if (isAndroid) {
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: tasks.length,
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (context, index) =>
              _buildAndroidTile(context, tasks[index]),
        );
      }
      return ListView.builder(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: tasks.length,
        itemBuilder: (context, index) =>
            _buildDesktopTile(context, tasks[index]),
      );
    });
  }

  Widget _buildAndroidTile(BuildContext context, DownloadTask task) {
    return Obx(() {
      final meta = task.meta;
      final status = task.status.value;
      final active =
          status == DownloadStatus.queued || status == DownloadStatus.downloading;
      final failed = status == DownloadStatus.failed;
      final done = status == DownloadStatus.done;
      return ListTile(
        leading: _DownloadCover(meta: meta),
        title: Text(
          meta.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              meta.episodeTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            if (active) ...[
              LinearProgressIndicator(
                value: status == DownloadStatus.queued
                    ? null
                    : task.progress.value,
                color: JiruColors.yellow,
                backgroundColor: Colors.white24,
              ),
              const SizedBox(height: 3),
            ],
            Text(
              _statusText(task),
              style: TextStyle(
                fontSize: 12,
                color: failed
                    ? Colors.redAccent
                    : done
                        ? JiruColors.yellow
                        : Colors.grey,
              ),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (done)
              IconButton(
                tooltip: 'downloads.play'.i18n,
                icon: const Icon(Icons.play_arrow_rounded),
                onPressed: () => _play(context, meta),
              ),
            if (failed)
              IconButton(
                tooltip: 'common.retry'.i18n,
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => _retry(task),
              ),
            if (active)
              IconButton(
                tooltip: 'downloads.cancel'.i18n,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => DownloadService.to.cancel(meta.id),
              )
            else
              IconButton(
                tooltip: 'common.delete'.i18n,
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _confirmDelete(context, task),
              ),
          ],
        ),
        onTap: done ? () => _play(context, meta) : null,
      );
    });
  }

  Widget _buildDesktopTile(BuildContext context, DownloadTask task) {
    return Obx(() {
      final meta = task.meta;
      final status = task.status.value;
      final active =
          status == DownloadStatus.queued || status == DownloadStatus.downloading;
      final failed = status == DownloadStatus.failed;
      final done = status == DownloadStatus.done;
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: fluent.ListTile(
          leading: _DownloadCover(meta: meta),
          title: Text(
            meta.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${meta.episodeTitle} · ${meta.extensionName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (active) ...[
                const SizedBox(height: 4),
                fluent.ProgressBar(
                  value: status == DownloadStatus.queued
                      ? null
                      : task.progress.value * 100,
                ),
              ],
              const SizedBox(height: 2),
              Text(
                _statusText(task),
                style: TextStyle(
                  fontSize: 12,
                  color: failed
                      ? Colors.redAccent
                      : done
                          ? JiruColors.yellow
                          : Colors.grey,
                ),
              ),
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (done)
                fluent.Tooltip(
                  message: 'downloads.play'.i18n,
                  child: fluent.IconButton(
                    icon: const Icon(fluent.FluentIcons.play, size: 14),
                    onPressed: () => _play(context, meta),
                  ),
                ),
              if (failed)
                fluent.Tooltip(
                  message: 'common.retry'.i18n,
                  child: fluent.IconButton(
                    icon: const Icon(fluent.FluentIcons.refresh, size: 14),
                    onPressed: () => _retry(task),
                  ),
                ),
              if (active)
                fluent.Tooltip(
                  message: 'downloads.cancel'.i18n,
                  child: fluent.IconButton(
                    icon: const Icon(fluent.FluentIcons.cancel, size: 14),
                    onPressed: () => DownloadService.to.cancel(meta.id),
                  ),
                )
              else
                fluent.Tooltip(
                  message: 'common.delete'.i18n,
                  child: fluent.IconButton(
                    icon: const Icon(fluent.FluentIcons.delete, size: 14),
                    onPressed: () => _confirmDelete(context, task),
                  ),
                ),
            ],
          ),
          onPressed: done ? () => _play(context, meta) : null,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return PlatformBuildWidget(
      androidBuilder: _buildAndroid,
      desktopBuilder: _buildDesktop,
    );
  }
}

class _DownloadCover extends StatelessWidget {
  const _DownloadCover({required this.meta});

  final DownloadMeta meta;
  static const double width = 96;
  static const double height = 56;

  Widget _fallback() {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFF1A1A1A),
      alignment: Alignment.center,
      child: Icon(
        meta.kind == DownloadKind.manga
            ? Icons.menu_book_outlined
            : Icons.movie_outlined,
        color: JiruColors.yellow,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget child = _fallback();
    try {
      final local = DownloadService.to.coverFile(meta);
      if (local != null) {
        child = Image.file(
          local,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(),
        );
      } else if (meta.cover != null && meta.cover!.startsWith('http')) {
        child = Image.network(
          meta.cover!,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallback(),
        );
      }
    } catch (_) {}
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(6)),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}
