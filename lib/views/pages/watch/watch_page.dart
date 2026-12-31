import 'package:flutter/material.dart';
import 'package:jiruhub/models/extension.dart';
import 'package:jiruhub/views/pages/watch/reader/comic/comic_reader.dart';
import 'package:jiruhub/views/pages/watch/reader/novel/novel_reader.dart';
import 'package:jiruhub/views/pages/watch/video/video_player.dart';
import 'package:jiruhub/utils/extension.dart';

class WatchPage extends StatelessWidget {
  const WatchPage({
    super.key,
    required this.playList,
    required this.package,
    required this.title,
    required this.playerIndex,
    required this.episodeGroupId,
    required this.detailUrl,
    required this.anilistID,
    this.cover,
    this.historyEpisodeIndex,
    this.historyEpisodeTitle,
  });
  final List<ExtensionEpisode> playList;
  final int playerIndex;
  final String title;
  final String package;
  final String detailUrl;
  final int episodeGroupId;
  final String? cover;
  final String anilistID;
  final int? historyEpisodeIndex;
  final String? historyEpisodeTitle;

  @override
  Widget build(BuildContext context) {
    final runtime = ExtensionUtils.runtimes[package]!;
    switch (runtime.extension.type) {
      case ExtensionType.bangumi:
        return VideoPlayer(
          title: title,
          playList: playList,
          runtime: runtime,
          playerIndex: playerIndex,
          // 用来存储历史记录了
          episodeGroupId: episodeGroupId,
          detailUrl: detailUrl,
          anilistID: anilistID,
          cover: cover,
          historyEpisodeIndex: historyEpisodeIndex,
          historyEpisodeTitle: historyEpisodeTitle,
        );
      case ExtensionType.manga:
        return ComicReader(
          title: title,
          playList: playList,
          detailUrl: detailUrl,
          playerIndex: playerIndex,
          episodeGroupId: episodeGroupId,
          runtime: runtime,
          cover: cover,
          anilistID: anilistID,
          historyEpisodeIndex: historyEpisodeIndex,
        );
      default:
        return NovelReader(
          playList: playList,
          runtime: runtime,
          episodeGroupId: episodeGroupId,
          playerIndex: playerIndex,
          title: title,
          detailUrl: detailUrl,
          cover: cover,
          anilistID: anilistID,
        );
    }
  }
}
