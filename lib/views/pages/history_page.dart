import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:flutter_i18n/flutter_i18n.dart';
import 'package:get/get.dart';
import 'package:jiruhub/controllers/home_controller.dart';
import 'package:jiruhub/data/services/database_service.dart';
import 'package:jiruhub/models/extension.dart';
import 'package:jiruhub/models/history.dart';
import 'package:jiruhub/router/router.dart';
import 'package:jiruhub/utils/color.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/views/pages/detail_page.dart';
import 'package:jiruhub/views/widgets/button.dart';
import 'package:jiruhub/views/widgets/messenger.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';

/// Página con todo el historial de lo último visto (anime, manga y novelas),
/// ordenado de más reciente a más antiguo.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<History> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await DatabaseService.getHistorysByType();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _items = [];
        _loading = false;
      });
    }
  }

  Future<void> _delete(History h) async {
    await DatabaseService.deleteHistoryByPackageAndUrl(h.package, h.url);
    await _load();
    _refreshHome();
  }

  Future<void> _deleteAll() async {
    final confirmed = await showPlatformDialog(
      context: currentContext,
      title: 'common.delete-all'.i18n,
      content: Text('history.delete-all-confirm'.i18n),
      actions: [
        PlatformButton(
          child: Text('common.cancel'.i18n),
          onPressed: () => Navigator.of(currentContext, rootNavigator: true)
              .pop(false),
        ),
        PlatformButton(
          child: Text('common.delete-all'.i18n),
          onPressed: () => Navigator.of(currentContext, rootNavigator: true)
              .pop(true),
        ),
      ],
    );
    if (confirmed != true) return;
    await DatabaseService.deleteAllHistory();
    await _load();
    _refreshHome();
  }

  void _refreshHome() {
    if (Get.isRegistered<HomePageController>()) {
      Get.find<HomePageController>().onRefresh();
    }
  }

  void _open(History h) {
    if (kMobileUi) {
      Get.to(DetailPage(url: h.url, package: h.package));
      return;
    }
    router.push(
      Uri(
        path: '/detail',
        queryParameters: {'url': h.url, 'package': h.package},
      ).toString(),
    );
  }

  static String _fmtTime(int seconds) {
    final d = Duration(seconds: seconds);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  String _dateText(History h) {
    final d = h.date.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  String _progressText(History h) {
    final total = int.tryParse(h.totalProgress) ?? 0;
    if (h.type == ExtensionType.bangumi) {
      final pos = int.tryParse(h.progress) ?? 0;
      if (total > 0) return '${_fmtTime(pos)} / ${_fmtTime(total)}';
      return '';
    }
    if (h.type == ExtensionType.manga) {
      final page = (int.tryParse(h.progress) ?? 0) + 1;
      return 'history.progress-manga'.i18n
          .replaceAll('{page}', '$page')
          .replaceAll('{total}', '$total');
    }
    return '';
  }

  String _watchedLine(BuildContext context, History h) {
    final watched = FlutterI18n.translate(
      context,
      'home.watched',
      translationParams: {'ep': h.episodeTitle},
    );
    final progress = _progressText(h);
    return progress.isEmpty ? watched : '$watched · $progress';
  }

  List<Widget> _actions(BuildContext context, bool isAndroid) {
    if (_items.isEmpty) return [];
    if (isAndroid) {
      return [
        IconButton(
          tooltip: 'common.delete-all'.i18n,
          icon: const Icon(Icons.delete_sweep_outlined),
          onPressed: _deleteAll,
        ),
      ];
    }
    return [
      fluent.Button(
        onPressed: _deleteAll,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(fluent.FluentIcons.delete, size: 14),
            const SizedBox(width: 8),
            Text('common.delete-all'.i18n),
          ],
        ),
      ),
    ];
  }

  Widget _buildAndroid(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('history.title'.i18n),
        actions: _actions(context, true),
      ),
      body: _buildBody(context, true),
    );
  }

  Widget _buildDesktop(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'history.title'.i18n,
                style: fluent.FluentTheme.of(context).typography.subtitle,
              ),
              const Spacer(),
              ..._actions(context, false),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(child: _buildBody(context, false)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, bool isAndroid) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return Center(
        child: Text(
          'history.empty'.i18n,
          style: const TextStyle(color: Colors.grey, fontSize: 15),
        ),
      );
    }
    if (isAndroid) {
      return ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final h = _items[index];
          return ListTile(
            leading: _HistoryCover(history: h),
            title: Text(
              h.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_watchedLine(context, h)),
                Text(
                  _dateText(h),
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
            trailing: IconButton(
              tooltip: 'common.delete'.i18n,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => _delete(h),
            ),
            onTap: () => _open(h),
          );
        },
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final h = _items[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: fluent.ListTile(
            leading: _HistoryCover(history: h),
            title: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
              '${_watchedLine(context, h)} · ${_dateText(h)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: fluent.Tooltip(
              message: 'common.delete'.i18n,
              child: fluent.IconButton(
                iconButtonMode: fluent.IconButtonMode.small,
                icon: const Icon(fluent.FluentIcons.chrome_close, size: 12),
                onPressed: () => _delete(h),
              ),
            ),
            onPressed: () => _open(h),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PlatformBuildWidget(
      androidBuilder: _buildAndroid,
      desktopBuilder: _buildDesktop,
    );
  }
}

class _HistoryCover extends StatelessWidget {
  const _HistoryCover({required this.history});

  final History history;
  static const double width = 96;
  static const double height = 56;

  Widget _fallback() {
    return Container(
      width: width,
      height: height,
      color: ColorUtils.getColorByText(history.title),
      alignment: Alignment.center,
      child: Text(
        history.title.isNotEmpty ? history.title[0].toUpperCase() : '?',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: 20,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cover = history.cover;
    Widget child;
    if (cover == null || cover.isEmpty) {
      child = _fallback();
    } else if (cover.startsWith('http')) {
      child = Image.network(
        cover,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallback(),
      );
    } else {
      final file = File(cover);
      child = file.existsSync()
          ? Image.file(
              file,
              width: width,
              height: height,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fallback(),
            )
          : _fallback();
    }
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(6)),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}
