import 'package:flutter/material.dart';
import 'package:jiruhub/models/history.dart';
import 'package:jiruhub/views/widgets/home/home_resent_card.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';

class HomeRecent extends StatefulWidget {
  const HomeRecent({
    super.key,
    required this.data,
  });
  final List<History> data;

  @override
  State<HomeRecent> createState() => _HomeRecentState();
}

class _HomeRecentState extends State<HomeRecent> {
  ScrollController horizontalController = ScrollController();

  _horzontalMove(bool left) {
    horizontalController.animateTo(
        horizontalController.offset + (left ? -350 : 350),
        duration: const Duration(milliseconds: 500),
        curve: Curves.ease);
  }

  Widget _buildAndroidHomeRecent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            controller: horizontalController,
            itemCount: widget.data.length,
            itemBuilder: (context, index) {
              return HomeRecentCard(history: widget.data[index]);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopHomeRecent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  "home.continue-watching".i18n,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right,
                  color: JiruColors.yellow,
                  size: 22,
                ),
              ],
            ),
            Row(
              children: [
                _RoundArrowButton(
                  icon: Icons.chevron_left,
                  onTap: () => _horzontalMove(true),
                ),
                const SizedBox(width: 8),
                _RoundArrowButton(
                  icon: Icons.chevron_right,
                  onTap: () => _horzontalMove(false),
                ),
              ],
            )
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            controller: horizontalController,
            itemCount: widget.data.length,
            itemBuilder: (context, index) {
              return HomeRecentCard(history: widget.data[index]);
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PlatformBuildWidget(
      androidBuilder: _buildAndroidHomeRecent,
      desktopBuilder: _buildDesktopHomeRecent,
    );
  }
}

/// Botón circular amarillo con borde, como en el diseño de JiruHub.
class _RoundArrowButton extends StatelessWidget {
  const _RoundArrowButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: JiruColors.yellow, width: 2),
          ),
          child: Icon(icon, size: 22, color: JiruColors.yellow),
        ),
      ),
    );
  }
}
