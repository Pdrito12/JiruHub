import 'package:flutter/material.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart';
import 'package:jiruhub/controllers/watch/video_controller.dart';
import 'package:jiruhub/data/services/download_service.dart';
import 'package:jiruhub/utils/color.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/views/widgets/button.dart';
import 'package:jiruhub/views/widgets/list_title.dart';
import 'package:jiruhub/views/widgets/messenger.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';
import 'package:jiruhub/views/widgets/watch/playlist.dart';

enum SidebarTab {
  episodes,
  qualitys,
  torrentFiles,
  tracks,
  settings,
  download,
}

_sidebarTabToString(SidebarTab tab) {
  return "video.sidebar.tab.${tab.name}".i18n;
}

class VideoPlayerSidebar extends StatefulWidget {
  const VideoPlayerSidebar({
    super.key,
    required this.controller,
  });
  final VideoPlayerController controller;

  @override
  State<VideoPlayerSidebar> createState() => _VideoPlayerSidebarState();
}

class _VideoPlayerSidebarState extends State<VideoPlayerSidebar> {
  late final _c = widget.controller;

  late final Map<SidebarTab, Widget> _tabs = {
    SidebarTab.episodes: PlayList(
      title: _c.title,
      list: _c.playList.map((e) => e.name).toList(),
      selectIndex: _c.index.value,
      onChange: (value) {
        _c.index.value = value;
        _c.showSidebar.value = false;
      },
    ),
  };

  Widget _buildAndroid(BuildContext context) {
    return ColoredBox(
      color: JiruColors.black,
      child: DefaultTabController(
        length: _tabs.length,
        initialIndex: !_tabs.keys.toList().contains(_c.initSidebarTab.value)
            ? 0
            : _tabs.keys.toList().indexOf(_c.initSidebarTab.value),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TabBar(
                    tabAlignment: TabAlignment.center,
                    isScrollable: true,
                    indicatorColor: JiruColors.yellow,
                    labelColor: JiruColors.yellow,
                    unselectedLabelColor: Colors.white70,
                    dividerColor: Colors.white24,
                    tabs: _tabs.keys
                        .map((e) => Tab(text: _sidebarTabToString(e)))
                        .toList(),
                  ),
                ),
                IconButton(
                  tooltip: 'common.close'.i18n,
                  icon: const Icon(
                    Icons.close,
                    color: JiruColors.yellow,
                  ),
                  onPressed: () {
                    _c.showSidebar.value = false;
                  },
                ),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: _tabs.values.toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktop(BuildContext context) {
    final tab = _c.initSidebarTab.value;
    return fluent.FluentTheme(
      data: jiruFluentTheme(Brightness.dark),
      child: Container(
        color: JiruColors.black,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  Text(
                    _sidebarTabToString(tab),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const Spacer(),
                  fluent.IconButton(
                    onPressed: () {
                      _c.showSidebar.value = false;
                    },
                    icon: const Icon(fluent.FluentIcons.chrome_close),
                  ),
                ],
              ),
            ),
            const fluent.Divider(),
            Expanded(
              child: tab == SidebarTab.settings
                  ? ListView(
                      padding: const EdgeInsets.all(10),
                      children: [
                        _tabs[tab] ?? _tabs[SidebarTab.settings]!,
                      ],
                    )
                  : _tabs[tab] ?? _tabs[SidebarTab.settings]!,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_c.torrentMediaFileList.isNotEmpty) {
      _tabs.addAll(
        {
          SidebarTab.torrentFiles: _TorrentFiles(
            controller: _c,
          ),
        },
      );
    }

    if (_c.qualityMap.isNotEmpty) {
      _tabs.addAll(
        {
          SidebarTab.qualitys: _QualitySelector(
            controller: _c,
          ),
        },
      );
    }

    _tabs.addAll(
      {
        SidebarTab.download: _DownloadTab(
          controller: _c,
        ),
        SidebarTab.tracks: _TrackSelector(
          controller: _c,
        ),
        SidebarTab.settings: _SideBarSettings(
          controller: _c,
        ),
      },
    );
    return PlatformBuildWidget(
      androidBuilder: _buildAndroid,
      desktopBuilder: _buildDesktop,
    );
  }
}

class _SideBarSettings extends StatefulWidget {
  const _SideBarSettings({
    required this.controller,
  });
  final VideoPlayerController controller;

  @override
  State<_SideBarSettings> createState() => _SideBarSettingsState();
}

class _SideBarSettingsState extends State<_SideBarSettings> {
  late final _c = widget.controller;

  Widget _buildDesktop(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        fluent.Card(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('video.sidebar.subtitle.title'.i18n),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('video.sidebar.subtitle.font-size'.i18n),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Obx(
                      () => fluent.Slider(
                        value: _c.subtitleFontSize.value,
                        onChanged: (value) {
                          _c.subtitleFontSize.value = value;
                        },
                        min: 20,
                        max: 80,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Obx(
                    () => Text(
                      _c.subtitleFontSize.value.toStringAsFixed(0),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('video.sidebar.subtitle.font-color'.i18n),
                  const SizedBox(width: 10),
                  fluent.SplitButton(
                    flyout: fluent.FlyoutContent(
                      constraints: const BoxConstraints(maxWidth: 200.0),
                      child: Obx(
                        () => Wrap(
                          runSpacing: 10.0,
                          spacing: 8.0,
                          children: [
                            ...ColorUtils.baseColors.map((color) {
                              return fluent.Button(
                                autofocus: _c.subtitleFontColor.value == color,
                                style: fluent.ButtonStyle(
                                  padding: fluent.ButtonState.all(
                                    const EdgeInsets.all(4.0),
                                  ),
                                ),
                                onPressed: () {
                                  _c.subtitleFontColor.value = color;
                                  Navigator.of(context).pop(color);
                                },
                                child: Container(
                                  height: 32,
                                  width: 32,
                                  color: color,
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    child: Obx(
                      () => Container(
                        decoration: BoxDecoration(
                          color: _c.subtitleFontColor.value,
                          borderRadius:
                              const BorderRadiusDirectional.horizontal(
                            start: Radius.circular(4.0),
                          ),
                        ),
                        height: 32,
                        width: 36,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('video.sidebar.subtitle.background-color'.i18n),
                  const SizedBox(width: 10),
                  fluent.SplitButton(
                    flyout: fluent.FlyoutContent(
                      constraints: const BoxConstraints(maxWidth: 200.0),
                      child: Obx(
                        () => Wrap(
                          runSpacing: 10.0,
                          spacing: 8.0,
                          children: [
                            ...ColorUtils.baseColors.map((color) {
                              return fluent.Button(
                                autofocus:
                                    _c.subtitleBackgroundColor.value == color,
                                style: fluent.ButtonStyle(
                                  padding: fluent.ButtonState.all(
                                    const EdgeInsets.all(4.0),
                                  ),
                                ),
                                onPressed: () {
                                  _c.subtitleBackgroundColor.value = color;
                                  Navigator.of(context).pop(color);
                                },
                                child: Container(
                                  height: 32,
                                  width: 32,
                                  color: color,
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    child: Obx(
                      () => Container(
                        decoration: BoxDecoration(
                          color: _c.subtitleBackgroundColor.value,
                          borderRadius:
                              const BorderRadiusDirectional.horizontal(
                            start: Radius.circular(4.0),
                          ),
                        ),
                        height: 32,
                        width: 36,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Text('video.sidebar.subtitle.background-opacity'.i18n),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Obx(
                      () => fluent.Slider(
                        value: _c.subtitleBackgroundOpacity.value,
                        onChanged: (value) {
                          _c.subtitleBackgroundOpacity.value = value;
                        },
                        min: 0,
                        max: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Obx(
                    () => Text(
                      _c.subtitleBackgroundOpacity.value.toStringAsFixed(2),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // textAlign
              Row(
                children: [
                  Text('video.sidebar.subtitle.text-align'.i18n),
                  const SizedBox(width: 10),
                  fluent.SplitButton(
                    flyout: fluent.FlyoutContent(
                      constraints: const BoxConstraints(maxWidth: 200.0),
                      child: Obx(
                        () => Wrap(
                          runSpacing: 10.0,
                          spacing: 8.0,
                          children: [
                            fluent.Button(
                              autofocus: _c.subtitleTextAlign.value ==
                                  TextAlign.justify,
                              style: fluent.ButtonStyle(
                                padding: fluent.ButtonState.all(
                                  const EdgeInsets.all(4.0),
                                ),
                              ),
                              onPressed: () {
                                _c.subtitleTextAlign.value = TextAlign.justify;
                                Navigator.of(context).pop(TextAlign.justify);
                              },
                              child: Container(
                                height: 32,
                                width: 32,
                                color: Colors.transparent,
                                child: const Icon(
                                  Icons.format_align_justify,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            fluent.Button(
                              autofocus:
                                  _c.subtitleTextAlign.value == TextAlign.left,
                              style: fluent.ButtonStyle(
                                padding: fluent.ButtonState.all(
                                  const EdgeInsets.all(4.0),
                                ),
                              ),
                              onPressed: () {
                                _c.subtitleTextAlign.value = TextAlign.left;
                                Navigator.of(context).pop(TextAlign.left);
                              },
                              child: Container(
                                height: 32,
                                width: 32,
                                color: Colors.transparent,
                                child: const Icon(
                                  Icons.format_align_left,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            fluent.Button(
                              autofocus:
                                  _c.subtitleTextAlign.value == TextAlign.right,
                              style: fluent.ButtonStyle(
                                padding: fluent.ButtonState.all(
                                  const EdgeInsets.all(4.0),
                                ),
                              ),
                              onPressed: () {
                                _c.subtitleTextAlign.value = TextAlign.right;
                                Navigator.of(context).pop(TextAlign.right);
                              },
                              child: Container(
                                height: 32,
                                width: 32,
                                color: Colors.transparent,
                                child: const Icon(
                                  Icons.format_align_right,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            fluent.Button(
                              autofocus: _c.subtitleTextAlign.value ==
                                  TextAlign.center,
                              style: fluent.ButtonStyle(
                                padding: fluent.ButtonState.all(
                                  const EdgeInsets.all(4.0),
                                ),
                              ),
                              onPressed: () {
                                _c.subtitleTextAlign.value = TextAlign.center;
                                Navigator.of(context).pop(TextAlign.center);
                              },
                              child: Container(
                                height: 32,
                                width: 32,
                                color: Colors.transparent,
                                child: const Icon(
                                  Icons.format_align_center,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    child: Obx(
                      () => SizedBox(
                        height: 32,
                        width: 36,
                        child: Icon(
                          _c.subtitleTextAlign.value == TextAlign.justify
                              ? Icons.format_align_justify
                              : _c.subtitleTextAlign.value == TextAlign.left
                                  ? Icons.format_align_left
                                  : _c.subtitleTextAlign.value ==
                                          TextAlign.right
                                      ? Icons.format_align_right
                                      : Icons.format_align_center,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('video.sidebar.subtitle.font-weight'.i18n),
              const SizedBox(height: 10),
              Obx(
                () => Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    fluent.ToggleButton(
                      checked: _c.subtitleFontWeight.value == FontWeight.normal,
                      onChanged: (value) {
                        _c.subtitleFontWeight.value = FontWeight.normal;
                      },
                      child: Text(
                        'video.sidebar.subtitle.font-weight-normal'.i18n,
                      ),
                    ),
                    fluent.ToggleButton(
                      checked: _c.subtitleFontWeight.value == FontWeight.bold,
                      onChanged: (value) {
                        _c.subtitleFontWeight.value = FontWeight.bold;
                      },
                      child: Text(
                        'video.sidebar.subtitle.font-weight-bold'.i18n,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        fluent.Card(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('video.sidebar.play-mode.title'.i18n),
              const SizedBox(
                height: 10,
                width: double.infinity,
              ),
              Obx(
                () => Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    fluent.ToggleButton(
                      checked: _c.playMode.value == PlaylistMode.loop,
                      onChanged: (value) {
                        _c.playMode.value = PlaylistMode.loop;
                      },
                      child: Text('video.sidebar.play-mode.loop'.i18n),
                    ),
                    fluent.ToggleButton(
                      checked: _c.playMode.value == PlaylistMode.single,
                      onChanged: (value) {
                        _c.playMode.value = PlaylistMode.single;
                      },
                      child: Text('video.sidebar.play-mode.single'.i18n),
                    ),
                    fluent.ToggleButton(
                      checked: _c.playMode.value == PlaylistMode.none,
                      onChanged: (value) {
                        _c.playMode.value = PlaylistMode.none;
                      },
                      child: Text('video.sidebar.play-mode.auto-next'.i18n),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAndroid(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      children: [
        Text(
          'video.sidebar.subtitle.title'.i18n,
          style: TextStyle(color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(height: 20),
        Text('video.sidebar.subtitle.font-size'.i18n),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Obx(
                () => SliderTheme(
                  data: SliderThemeData(
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: Slider(
                    value: _c.subtitleFontSize.value,
                    onChanged: (value) {
                      _c.subtitleFontSize.value = value;
                    },
                    min: 20,
                    max: 80,
                  ),
                ),
              ),
            ),
            Obx(
              () => Text(
                _c.subtitleFontSize.value.toStringAsFixed(0),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('video.sidebar.subtitle.font-color'.i18n),
        const SizedBox(height: 10),
        Obx(
          () {
            final selectColor = _c.subtitleFontColor.value;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final color in ColorUtils.baseColors) ...[
                    GestureDetector(
                      onTap: () {
                        _c.subtitleFontColor.value = color;
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          border: selectColor == color
                              ? Border.all(
                                  color: Colors.grey,
                                  width: 2,
                                )
                              : null,
                          color: color,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(16),
                          ),
                        ),
                        height: 32,
                        width: 32,
                      ),
                    ),
                    const SizedBox(width: 10)
                  ],
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Text('video.sidebar.subtitle.background-color'.i18n),
        const SizedBox(height: 10),
        Obx(
          () {
            final selectColor = _c.subtitleBackgroundColor.value;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final color in ColorUtils.baseColors) ...[
                    GestureDetector(
                      onTap: () {
                        _c.subtitleBackgroundColor.value = color;
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          border: selectColor == color
                              ? Border.all(
                                  color: Colors.grey,
                                  width: 2,
                                )
                              : null,
                          color: color,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(16),
                          ),
                        ),
                        height: 32,
                        width: 32,
                      ),
                    ),
                    const SizedBox(width: 10)
                  ],
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        Text(
          'video.sidebar.subtitle.background-opacity'.i18n,
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Obx(
                () => SliderTheme(
                  data: SliderThemeData(
                    overlayShape: SliderComponentShape.noOverlay,
                  ),
                  child: Slider(
                    value: _c.subtitleBackgroundOpacity.value,
                    onChanged: (value) {
                      _c.subtitleBackgroundOpacity.value = value;
                    },
                    min: 0,
                    max: 1,
                  ),
                ),
              ),
            ),
            Obx(
              () => Text(
                _c.subtitleBackgroundOpacity.value.toStringAsFixed(2),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        // textAlign
        Text('video.sidebar.subtitle.text-align'.i18n),
        const SizedBox(height: 10),

        Obx(
          () => Wrap(
            children: [
              for (final align in TextAlign.values) ...[
                GestureDetector(
                  onTap: () {
                    _c.subtitleTextAlign.value = align;
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      border: _c.subtitleTextAlign.value == align
                          ? Border.all(
                              color: Colors.grey,
                              width: 2,
                            )
                          : null,
                      color: Colors.transparent,
                      borderRadius: const BorderRadius.all(
                        Radius.circular(5),
                      ),
                    ),
                    height: 32,
                    width: 32,
                    child: Icon(
                      align == TextAlign.justify
                          ? Icons.format_align_justify
                          : align == TextAlign.left
                              ? Icons.format_align_left
                              : align == TextAlign.right
                                  ? Icons.format_align_right
                                  : Icons.format_align_center,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10)
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'video.sidebar.subtitle.font-weight'.i18n,
        ),
        const SizedBox(height: 10),
        Obx(
          () => SegmentedButton(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: FontWeight.normal,
                label: Text(
                  'video.sidebar.subtitle.font-weight-normal'.i18n,
                ),
              ),
              ButtonSegment(
                value: FontWeight.bold,
                label: Text(
                  'video.sidebar.subtitle.font-weight-bold'.i18n,
                ),
              ),
            ],
            selected: <FontWeight>{_c.subtitleFontWeight.value},
            onSelectionChanged: (value) {
              _c.subtitleFontWeight.value = value.first;
            },
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'video.sidebar.play-mode.title'.i18n,
          style: TextStyle(color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(height: 10),
        Obx(
          () => SegmentedButton(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: PlaylistMode.loop,
                label: Text(
                  'video.sidebar.play-mode.loop'.i18n,
                ),
              ),
              ButtonSegment(
                value: PlaylistMode.single,
                label: Text(
                  'video.sidebar.play-mode.single'.i18n,
                ),
              ),
              ButtonSegment(
                value: PlaylistMode.none,
                label: Text(
                  'video.sidebar.play-mode.auto-next'.i18n,
                ),
              ),
            ],
            selected: <PlaylistMode>{_c.playMode.value},
            onSelectionChanged: (value) {
              _c.playMode.value = value.first;
            },
          ),
        ),
      ],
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

class _QualitySelector extends StatefulWidget {
  const _QualitySelector({
    required this.controller,
  });
  final VideoPlayerController controller;

  @override
  State<_QualitySelector> createState() => _QualitySelectorState();
}

class _QualitySelectorState extends State<_QualitySelector> {
  late final _c = widget.controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        for (final quality in _c.qualityMap.entries)
          ListTile(
            onTap: () {
              _c.switchQuality(quality.value);
              _c.showSidebar.value = false;
            },
            title: Text(
              quality.key,
            ),
          ),
      ],
    );
  }
}

class _TrackSelector extends StatelessWidget {
  const _TrackSelector({
    required this.controller,
  });
  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 10),
      children: [
        ListTitle(
          title: 'video.subtitle'.i18n,
        ),
        ListTile(
          selected:
              SubtitleTrack.no() == controller.player.state.track.subtitle,
          title: Text('common.off'.i18n),
          onTap: () {
            controller.setSubtitleTrack(
              SubtitleTrack.no(),
            );
            controller.showSidebar.value = false;
          },
        ),
        ListTile(
          title: Text('video.subtitle-file'.i18n),
          onTap: () {
            controller.addSubtitleFile();
            controller.showSidebar.value = false;
          },
        ),
        // 来自扩展的字幕
        for (final subtitle in controller.subtitles)
          ListTile(
            selected: subtitle == controller.player.state.track.subtitle,
            title: Text(subtitle.title ?? ''),
            subtitle: Text(subtitle.language ?? ''),
            onTap: () {
              controller.setSubtitleTrack(
                subtitle,
              );
              controller.showSidebar.value = false;
            },
          ),
        // 来自视频本身的字幕
        for (final subtitle in controller.player.state.tracks.subtitle)
          if (subtitle != SubtitleTrack.no() &&
              (subtitle.language != null || subtitle.title != null))
            ListTile(
              selected: subtitle == controller.player.state.track.subtitle,
              title: Text(subtitle.title ?? ''),
              subtitle: Text(subtitle.language ?? ''),
              onTap: () {
                controller.setSubtitleTrack(
                  subtitle,
                );
                controller.showSidebar.value = false;
              },
            ),
        const SizedBox(height: 10),
        ListTitle(
          title: 'video.audio'.i18n,
        ),
        const SizedBox(height: 5),
        for (final audio in controller.player.state.tracks.audio)
          if (audio.language != null || audio.title != null)
            ListTile(
              selected: audio == controller.player.state.track.audio,
              title: Text(audio.title ?? ''),
              subtitle: Text(audio.language ?? ''),
              onTap: () {
                controller.player.setAudioTrack(
                  audio,
                );
                controller.showSidebar.value = false;
              },
            ),
      ],
    );
  }
}

class _TorrentFiles extends StatelessWidget {
  const _TorrentFiles({required this.controller});
  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        for (final file in controller.torrentMediaFileList)
          ListTile(
            selected: controller.currentTorrentFile.value == file,
            title: Text(
              file,
              style: const TextStyle(
                fontSize: 13,
              ),
            ),
            onTap: () {
              controller.playTorrentFile(file);
              controller.showSidebar.value = false;
            },
          ),
      ],
    );
  }
}

/// Pestaña del reproductor para descargar el episodio actual y verlo sin
/// conexión. Muestra el progreso, permite cancelar, reintentar o borrar.
class _DownloadTab extends StatelessWidget {
  const _DownloadTab({required this.controller});
  final VideoPlayerController controller;

  String _errorText(String raw) {
    if (raw.startsWith('downloads.')) return raw.i18n;
    return raw;
  }

  String _statusLine(DownloadTask task) {
    switch (task.status.value) {
      case DownloadStatus.queued:
        return 'downloads.queued'.i18n;
      case DownloadStatus.downloading:
        final pct = (task.progress.value * 100).clamp(0, 100).toStringAsFixed(0);
        return '${'downloads.downloading'.i18n} $pct% · '
            '${DownloadService.formatBytes(task.receivedBytes.value)}';
      case DownloadStatus.done:
        return '${'downloads.downloaded'.i18n} · '
            '${DownloadService.formatBytes(task.meta.sizeBytes)}';
      case DownloadStatus.failed:
        return _errorText(task.error.value);
    }
  }

  Widget _buildAndroid(BuildContext context) {
    return Obx(() {
      final index = controller.index.value;
      final episodeName = index >= 0 && index < controller.playList.length
          ? controller.playList[index].name
          : '';
      final task = controller.currentDownload.value;
      final status = task?.status.value;
      final offline = controller.isOfflinePlayback.value;
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Text(
            episodeName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            controller.title,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 6),
          if (offline)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  const Icon(Icons.offline_pin, color: JiruColors.yellow, size: 16),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'downloads.offline-badge'.i18n,
                      style: const TextStyle(
                        color: JiruColors.yellow,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 18),
          if (task == null) ...[
            Text(
              'downloads.hint'.i18n,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () {
                controller.startCurrentDownload();
              },
              icon: const Icon(Icons.download_rounded),
              label: Text('downloads.download'.i18n),
            ),
          ] else ...[
            if (status == DownloadStatus.downloading ||
                status == DownloadStatus.queued) ...[
              LinearProgressIndicator(
                value: status == DownloadStatus.queued
                    ? null
                    : task.progress.value,
                color: JiruColors.yellow,
                backgroundColor: Colors.white24,
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Icon(
                  status == DownloadStatus.done
                      ? Icons.download_done_rounded
                      : status == DownloadStatus.failed
                          ? Icons.error_outline
                          : Icons.downloading_rounded,
                  color: status == DownloadStatus.failed
                      ? Colors.redAccent
                      : JiruColors.yellow,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _statusLine(task),
                    style: TextStyle(
                      color: status == DownloadStatus.failed
                          ? Colors.redAccent
                          : Colors.white,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (status == DownloadStatus.done) ...[
              FilledButton.icon(
                onPressed: () {
                  controller.showSidebar.value = false;
                  controller.play();
                },
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('downloads.play'.i18n),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _confirmDelete(context),
                icon: const Icon(Icons.delete_outline),
                label: Text('common.delete'.i18n),
              ),
            ] else if (status == DownloadStatus.failed) ...[
              FilledButton.icon(
                onPressed: controller.retryCurrentDownload,
                icon: const Icon(Icons.refresh_rounded),
                label: Text('common.retry'.i18n),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: controller.deleteCurrentDownload,
                icon: const Icon(Icons.delete_outline),
                label: Text('common.delete'.i18n),
              ),
            ] else ... [
              OutlinedButton.icon(
                onPressed: controller.cancelCurrentDownload,
                icon: const Icon(Icons.close_rounded),
                label: Text('downloads.cancel'.i18n),
              ),
            ],
          ],
        ],
      );
    });
  }

  Widget _buildDesktop(BuildContext context) {
    return Obx(() {
      final index = controller.index.value;
      final episodeName = index >= 0 && index < controller.playList.length
          ? controller.playList[index].name
          : '';
      final task = controller.currentDownload.value;
      final status = task?.status.value;
      final offline = controller.isOfflinePlayback.value;
      return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            episodeName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            controller.title,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
          if (offline)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  const Icon(
                    fluent.FluentIcons.cloud,
                    color: JiruColors.yellow,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'downloads.offline-badge'.i18n,
                      style: const TextStyle(
                        color: JiruColors.yellow,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          if (task == null) ...[
            Text(
              'downloads.hint'.i18n,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            fluent.FilledButton(
              onPressed: () {
                controller.startCurrentDownload();
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(fluent.FluentIcons.download, size: 16),
                  const SizedBox(width: 8),
                  Text('downloads.download'.i18n),
                ],
              ),
            ),
          ] else ...[
            if (status == DownloadStatus.downloading ||
                status == DownloadStatus.queued)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: fluent.ProgressBar(
                  value: status == DownloadStatus.queued
                      ? null
                      : task.progress.value * 100,
                ),
              ),
            Row(
              children: [
                Icon(
                  status == DownloadStatus.done
                      ? fluent.FluentIcons.check_mark
                      : status == DownloadStatus.failed
                          ? fluent.FluentIcons.error_badge
                          : fluent.FluentIcons.sync,
                  color: status == DownloadStatus.failed
                      ? Colors.redAccent
                      : JiruColors.yellow,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _statusLine(task),
                    style: TextStyle(
                      color: status == DownloadStatus.failed
                          ? Colors.redAccent
                          : Colors.white,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (status == DownloadStatus.done) ...[
              fluent.FilledButton(
                onPressed: () {
                  controller.showSidebar.value = false;
                  controller.play();
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(fluent.FluentIcons.play, size: 14),
                    const SizedBox(width: 8),
                    Text('downloads.play'.i18n),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              fluent.Button(
                onPressed: () => _confirmDelete(context),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(fluent.FluentIcons.delete, size: 14),
                    const SizedBox(width: 8),
                    Text('common.delete'.i18n),
                  ],
                ),
              ),
            ] else if (status == DownloadStatus.failed) ...[
              fluent.FilledButton(
                onPressed: controller.retryCurrentDownload,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(fluent.FluentIcons.refresh, size: 14),
                    const SizedBox(width: 8),
                    Text('common.retry'.i18n),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              fluent.Button(
                onPressed: controller.deleteCurrentDownload,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(fluent.FluentIcons.delete, size: 14),
                    const SizedBox(width: 8),
                    Text('common.delete'.i18n),
                  ],
                ),
              ),
            ] else ...[
              fluent.Button(
                onPressed: controller.cancelCurrentDownload,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(fluent.FluentIcons.cancel, size: 14),
                    const SizedBox(width: 8),
                    Text('downloads.cancel'.i18n),
                  ],
                ),
              ),
            ],
          ],
        ],
      );
    });
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final task = controller.currentDownload.value;
    final episode = task?.meta.episodeTitle ??
        (controller.index.value >= 0 &&
                controller.index.value < controller.playList.length
            ? controller.playList[controller.index.value].name
            : '');
    final confirmed = await showPlatformDialog(
      context: context,
      title: 'common.delete'.i18n,
      content: Text(
        'downloads.delete-confirm'.i18n.replaceAll('{episode}', episode),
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
      await controller.deleteCurrentDownload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PlatformBuildWidget(
      androidBuilder: _buildAndroid,
      desktopBuilder: _buildDesktop,
    );
  }
}
