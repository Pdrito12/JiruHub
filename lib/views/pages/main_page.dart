import 'dart:io';

import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:jiruhub/views/pages/downloads_page.dart';
import 'package:jiruhub/views/pages/extension/extension_page.dart';
import 'package:jiruhub/views/pages/history_page.dart';
import 'package:jiruhub/views/pages/home_page.dart';
import 'package:jiruhub/controllers/main_controller.dart';
import 'package:jiruhub/views/pages/search/search_page.dart';
import 'package:jiruhub/views/pages/settings/settings_page.dart';
import 'package:jiruhub/router/router.dart';
import 'package:jiruhub/utils/application.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/layout.dart';
import 'package:jiruhub/utils/jiruhub_storage.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/views/widgets/app_background.dart';
import 'package:window_manager/window_manager.dart';

class DesktopMainPage extends StatefulWidget {
  const DesktopMainPage({
    super.key,
    required this.child,
    required this.shellContext,
    required this.state,
  });

  final Widget child;
  final BuildContext? shellContext;
  final GoRouterState state;

  @override
  State<DesktopMainPage> createState() => _DesktopMainPageState();
}

class _DesktopMainPageState extends State<DesktopMainPage> with WindowListener {
  late MainController c;

  @override
  void initState() {
    c = Get.put(MainController());
    if (JiruHubStorage.getSetting(SettingKey.autoCheckUpdate)) {
      ApplicationUtils.checkUpdate(context);
    }
    windowManager.addListener(this);
    // Cierre controlado: se libera la textura de video antes de salir para
    // evitar el crash de dcomp.dll al destruir la ventana.
    windowManager.setPreventClose(true);
    super.initState();
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  Widget _title() {
    return const DragToMoveArea(
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Jiru',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: 'Hub',
                style: TextStyle(color: JiruColors.yellow),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 20.0,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Fondo transparente para que se vea la imagen global (AppBackground).
    final theme = fluent.FluentTheme.of(context);
    return fluent.FluentTheme(
      data: theme.copyWith(scaffoldBackgroundColor: Colors.transparent),
      child: fluent.NavigationView(
        appBar: fluent.NavigationAppBar(
          leading: () {
            return fluent.IconButton(
              icon: const Icon(fluent.FluentIcons.back, size: 12.0),
              onPressed: () {
                if (router.canPop()) {
                  context.pop();
                  setState(() {});
                }
              },
            );
          }(),
          title: _title(),
          actions: Obx(
            () => Row(
              children: [
                const Spacer(),
                ...c.actions,
                SizedBox(
                  width: 138,
                  height: 50,
                  child: WindowCaption(
                    backgroundColor: Colors.transparent,
                    brightness: fluent.FluentTheme.of(context).brightness,
                  ),
                )
              ],
            ),
          ),
          automaticallyImplyLeading: false,
        ),
        paneBodyBuilder: (item, body) {
          // El fondo va aquí: es la capa que realmente se ve detrás del contenido.
          return AppBackground(child: widget.child);
        },
        pane: fluent.NavigationPane(
          size: const fluent.NavigationPaneSize(openMaxWidth: 200),
          menuButton: Builder(
            builder: (context) => SizedBox(
              width: 48,
              height: 40,
              child: fluent.IconButton(
                icon: const Icon(
                  fluent.FluentIcons.global_nav_button,
                  color: JiruColors.yellow,
                ),
                onPressed: () => fluent.NavigationView.maybeOf(context)
                    ?.toggleCompactOpenMode(),
              ),
            ),
          ),
          selected: c.selectedTab.value,
          onChanged: c.changeTab,
          displayMode: fluent.PaneDisplayMode.compact,
          footerItems: [
            fluent.PaneItemSeparator(),
            fluent.PaneItem(
              icon: const Icon(
                fluent.FluentIcons.repo,
                color: JiruColors.yellow,
              ),
              title: Text('common.extension-repo'.i18n),
              body: const ExtensionPage(),
              onTap: () {
                router.go('/extension_repo');
              },
            ),
            fluent.PaneItem(
              icon: const Icon(
                fluent.FluentIcons.settings,
                color: JiruColors.yellow,
              ),
              title: Text('common.settings'.i18n),
              body: const SettingsPage(),
              onTap: () {
                router.go('/settings');
              },
            ),
          ],
          items: [
            fluent.PaneItem(
              icon: const Icon(
                fluent.FluentIcons.home,
                color: JiruColors.yellow,
              ),
              title: Text('common.home'.i18n),
              body: const HomePage(),
              onTap: () {
                router.go('/');
              },
            ),
            fluent.PaneItem(
              icon: const Icon(
                fluent.FluentIcons.search,
                color: JiruColors.yellow,
              ),
              title: Text('common.search'.i18n),
              body: const SearchPage(),
              onTap: () {
                router.go('/search');
              },
            ),
            fluent.PaneItem(
              icon: const Icon(
                fluent.FluentIcons.add_in,
                color: JiruColors.yellow,
              ),
              title: Text('common.extension'.i18n),
              body: const ExtensionPage(),
              onTap: () {
                router.go('/extension');
              },
            ),
            fluent.PaneItem(
              icon: const Icon(
                fluent.FluentIcons.cloud_download,
                color: JiruColors.yellow,
              ),
              title: Text('downloads.title'.i18n),
              body: const DownloadsPage(),
              onTap: () {
                router.go('/downloads');
              },
            ),
            fluent.PaneItem(
              icon: const Icon(
                fluent.FluentIcons.history,
                color: JiruColors.yellow,
              ),
              title: Text('history.title'.i18n),
              body: const HistoryPage(),
              onTap: () {
                router.go('/history');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void onWindowClose() async {
    // Se oculta la ventana y se termina el proceso sin destruirla: destruirla
    // con la textura de video viva provoca un fallo en dcomp.dll.
    try {
      await windowManager.hide();
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 250));
    Process.killPid(pid);
  }

  @override
  void onWindowResize() {
    // No guardar el tamaño reducido de la vista previa de teléfono.
    if (kPhonePreview) return;
    WindowManager.instance.isFullScreen().then((fullScreen) {
      if (fullScreen) return;
      WindowManager.instance.getSize().then((value) {
        JiruHubStorage.setSetting(
          SettingKey.windowSize,
          "${value.width},${value.height}",
        );
      });
    });
  }

  @override
  void onWindowMove() {
    if (kPhonePreview) return;
    WindowManager.instance.isFullScreen().then((fullScreen) {
      if (fullScreen) return;
      WindowManager.instance.getPosition().then((value) {
        JiruHubStorage.setSetting(
          SettingKey.windowPosition,
          "${value.dx},${value.dy}",
        );
      });
    });
  }
}

class AndroidMainPage extends fluent.StatefulWidget {
  const AndroidMainPage({super.key});

  @override
  fluent.State<AndroidMainPage> createState() => _AndroidMainPageState();
}

class _AndroidMainPageState extends fluent.State<AndroidMainPage> {
  late MainController c;

  final pages = const [
    HomePage(),
    SearchPage(),
    ExtensionPage(),
    DownloadsPage(),
    SettingsPage(),
  ];

  @override
  void initState() {
    c = Get.put(MainController());
    if (JiruHubStorage.getSetting(SettingKey.autoCheckUpdate)) {
      ApplicationUtils.checkUpdate(context);
    }
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    List<_Destination> destinations = <_Destination>[
      _Destination(Icons.home_outlined, Icons.home, 'common.home'.i18n),
      _Destination(Icons.search_outlined, Icons.search, 'common.search'.i18n),
      _Destination(
          Icons.extension_outlined, Icons.extension, 'common.extension'.i18n),
      _Destination(Icons.download_outlined, Icons.download, 'downloads.tab'.i18n),
      _Destination(
          Icons.settings_outlined, Icons.settings, 'common.settings'.i18n),
    ];
    return Obx(() {
      final isTablet = LayoutUtils.isTablet;
      final scaffold = Scaffold(
        body: isTablet
            ? Row(
                children: [
                  NavigationRail(
                    groupAlignment: 0,
                    labelType: NavigationRailLabelType.all,
                    destinations: destinations
                        .map((e) => NavigationRailDestination(
                              icon: Icon(e.icon),
                              selectedIcon: Icon(e.selectedIcon),
                              label: Text(e.label),
                            ))
                        .toList(),
                    selectedIndex: c.selectedTab.value,
                    onDestinationSelected: c.changeTab,
                  ),
                  Expanded(child: pages[c.selectedTab.value])
                ],
              )
            : pages[c.selectedTab.value],
        bottomNavigationBar: isTablet
            ? null
            : NavigationBar(
                destinations: destinations
                    .map((e) => NavigationDestination(
                          icon: Icon(e.icon),
                          selectedIcon: Icon(e.selectedIcon),
                          label: e.label,
                        ))
                    .toList(),
                labelBehavior:
                    NavigationDestinationLabelBehavior.onlyShowSelected,
                selectedIndex: c.selectedTab.value,
                onDestinationSelected: c.changeTab,
              ),
      );
      // En la vista previa de teléfono el fondo jirufondo se pinta en el
      // builder de MaterialApp; aquí basta con el Scaffold.
      return scaffold;
    });
  }
}

class _Destination {
  const _Destination(this.icon, this.selectedIcon, this.label);
  final IconData selectedIcon;
  final IconData icon;
  final String label;
}
