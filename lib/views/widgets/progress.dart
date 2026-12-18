import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';

class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, this.value});
  final double? value;

  @override
  Widget build(BuildContext context) {
    return PlatformBuildWidget(
      androidBuilder: (context) => CircularProgressIndicator(
        value: value,
        color: JiruColors.yellow,
        backgroundColor: JiruColors.surfaceAlt,
        strokeWidth: 3,
      ),
      desktopBuilder: (context) => fluent.ProgressRing(
        value: value,
        activeColor: JiruColors.yellow,
        backgroundColor: JiruColors.surfaceAlt,
        strokeWidth: 3,
      ),
    );
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, this.value});
  final double? value;

  @override
  Widget build(BuildContext context) {
    return PlatformBuildWidget(
      androidBuilder: (context) => LinearProgressIndicator(
        value: value,
        color: JiruColors.yellow,
        backgroundColor: JiruColors.surfaceAlt,
      ),
      desktopBuilder: (context) => fluent.ProgressBar(
        value: value != null ? value! * 100 : null,
        activeColor: JiruColors.yellow,
        backgroundColor: JiruColors.surfaceAlt,
      ),
    );
  }
}
