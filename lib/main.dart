import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart';
import 'package:jiruhub/controllers/application_controller.dart';
import 'package:jiruhub/utils/log.dart';
import 'package:jiruhub/utils/jiruhub_directory.dart';
import 'package:jiruhub/utils/request.dart';
import 'package:jiruhub/views/pages/debug_page.dart';
import 'package:jiruhub/views/pages/main_page.dart';
import 'package:jiruhub/router/router.dart';
import 'package:jiruhub/utils/extension.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/jiruhub_storage.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/views/widgets/app_background.dart';
import 'package:jiruhub/utils/application.dart';
import 'package:jiruhub/views/widgets/platform_widget.dart';
import 'package:jiruhub/views/widgets/splash_screen.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main(List<String> args) async {
  if (args.contains('-version') || args.contains('--version')) {
    WidgetsFlutterBinding.ensureInitialized();
    final info = await PackageInfo.fromPlatform();
    print('JiruHub v${info.version}');
    exit(0);
  }

  runZonedGuarded(() async {
    FlutterError.onError = (FlutterErrorDetails details) {
      logger.severe("", details.exception, details.stack);
    };

    WidgetsFlutterBinding.ensureInitialized();

    // 多窗口
    if (args.firstOrNull == 'multi_window') {
      final windowId = int.parse(args[1]);
      final arguments = args[2].isEmpty
          ? const {}
          : jsonDecode(args[2]) as Map<String, dynamic>;

      Map windows = {
        "debug": ExtensionDebugWindow(
          windowController: WindowController.fromWindowId(windowId),
        ),
      };
      runApp(windows[arguments["name"]]);
      return;
    }

    // En Android, mostrar inmediatamente una pantalla de puntos mientras
    // Hive, la red y media_kit se inicializan. Antes runApp esperaba aquí y
    // el teléfono permanecía en negro durante toda la inicialización.
    if (Platform.isAndroid) {
      runApp(const StartupSplashApp());
    }

    // 主窗口
    await JiruHubDirectory.ensureInitialized();
    await JiruHubStorage.ensureInitialized();
    MiruLog.ensureInitialized();
    await ApplicationUtils.ensureInitialized();
    await MiruRequest.ensureInitialized();
    ExtensionUtils.ensureInitialized();
    MediaKit.ensureInitialized();

    if (!Platform.isAndroid) {
      await windowManager.ensureInitialized();
      final sizeArr =
          JiruHubStorage.getSetting(SettingKey.windowSize).split(",");
      final savedSize = Size(
        double.parse(sizeArr[0]),
        double.parse(sizeArr[1]),
      );
      // En vista previa de teléfono se usa una ventana con proporciones de móvil.
      final size = kPhonePreview ? await _phonePreviewSize() : savedSize;
      WindowOptions windowOptions = WindowOptions(
        size: size,
        center: true,
        skipTaskbar: false,
        titleBarStyle: TitleBarStyle.hidden,
        backgroundColor: Colors.black,
      );
      windowManager.waitUntilReadyToShow(windowOptions, () async {
        if (kPhonePreview) {
          await windowManager.setMinimumSize(const Size(320, 480));
          await windowManager.show();
          await windowManager.focus();
          return;
        }
        final position = JiruHubStorage.getSetting(SettingKey.windowPosition);
        if (position != null) {
          final offsetArr = position.split(",");
          final offset = Offset(
            double.parse(offsetArr[0]),
            double.parse(offsetArr[1]),
          );
          if (await _isPositionVisible(offset)) {
            await windowManager.setPosition(offset);
          }
        }
        await windowManager.show();
        await windowManager.focus();
        // Arrancar maximizado (pantalla completa nativa con F11).
        await windowManager.maximize();
      });
    }

    if (Platform.isAndroid) {
      SystemUiOverlayStyle style = const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      );
      SystemChrome.setSystemUIOverlayStyle(style);
    }

    runApp(const MainApp());

    if (!Platform.isAndroid) {
      HardwareKeyboard.instance.addHandler(_handleDesktopShortcuts);
    }
  }, (error, stack) {
    logger.severe("", error, stack);
  });
}

/// Evita reabrir la ventana fuera de cualquier monitor. Windows usa
/// posiciones como -21333,-21333 al ocultar ventanas en pantalla completa y
/// esa posición no debe restaurarse.
Future<bool> _isPositionVisible(Offset offset) async {
  try {
    final displays = await screenRetriever.getAllDisplays();
    return displays.any((display) {
      final origin = display.visiblePosition ?? Offset.zero;
      final width = display.size.width;
      final height = display.size.height;
      return offset.dx >= origin.dx - 50 &&
          offset.dy >= origin.dy - 50 &&
          offset.dx <= origin.dx + width &&
          offset.dy <= origin.dy + height;
    });
  } catch (_) {
    return true;
  }
}

/// Tamaño de la ventana para la vista previa de teléfono: proporción de móvil,
/// pero sin salirse del área visible de la pantalla (si no, Windows recorta la
/// ventana y la barra de navegación queda fuera de vista).
Future<Size> _phonePreviewSize() async {
  const preferred = Size(412, 892);
  try {
    final displays = await screenRetriever.getAllDisplays();
    if (displays.isNotEmpty) {
      final display = displays.first;
      final work = display.visibleSize ?? display.size;
      final maxWidth = work.width - 16;
      final maxHeight = work.height - 16;
      return Size(
        preferred.width < maxWidth ? preferred.width : maxWidth,
        preferred.height < maxHeight ? preferred.height : maxHeight,
      );
    }
  } catch (_) {}
  return preferred;
}

/// F11: alterna pantalla completa. Esc: sale de pantalla completa.
bool _handleDesktopShortcuts(KeyEvent event) {
  if (event is! KeyDownEvent) return false;

  if (event.logicalKey == LogicalKeyboardKey.f11) {
    windowManager.isFullScreen().then((isFullScreen) {
      windowManager.setFullScreen(!isFullScreen);
    });
    return true;
  }

  if (event.logicalKey == LogicalKeyboardKey.escape) {
    windowManager.isFullScreen().then((isFullScreen) {
      if (isFullScreen) windowManager.setFullScreen(false);
    });
  }

  return false;
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  late ApplicationController c;

  @override
  void initState() {
    c = Get.put(ApplicationController());
    super.initState();
  }

  Widget _buildMobileMain(BuildContext context) {
    final cjkFontFallback = const [
      "Noto Sans CJK JP",
      "Noto Sans CJK KR",
      "Noto Sans CJK TC",
      "Noto Sans CJK HK",
      "Microsoft Yahei",
      "SimSun",
      "Arial Unicode MS",
    ];
    return GetMaterialApp(
      title: "JiruHub",
      debugShowCheckedModeBanner: false,
      themeMode: c.theme,
      theme: _buildTheme(Brightness.light, cjkFontFallback),
      darkTheme: _buildTheme(Brightness.dark, cjkFontFallback),
      home: const AndroidMainPage(),
      builder: (context, child) => AppBackground(
        // En el móvil el arte se centra en la mascota y se atenúa un poco para
        // que los títulos y las listas se lean bien encima.
        alignment: const Alignment(0.45, -1),
        dim: 0.45,
        child: child ?? const SizedBox.shrink(),
      ),
      localizationsDelegates: [
        I18nUtils.flutterI18nDelegate,
      ],
    );
  }

  ThemeData _buildTheme(Brightness brightness, List<String> fallback) {
    return jiruMaterialTheme(brightness).copyWith(
      textTheme: _buildTextTheme(brightness, fallback),
      // En la vista previa de teléfono el fondo de las páginas se deja
      // transparente para que se vea jirufondo detrás del contenido.
      scaffoldBackgroundColor: kPhonePreview ? Colors.transparent : null,
    );
  }

  TextTheme _buildTextTheme(Brightness brightness, List<String> fallback) {
    final color = brightness == Brightness.dark ? Colors.white : Colors.black;
    return TextTheme(
      displayLarge: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      displayMedium: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      displaySmall: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      headlineLarge: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      headlineMedium: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      headlineSmall: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      titleLarge: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      titleMedium: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      titleSmall: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      bodyLarge: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      bodyMedium: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      bodySmall: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      labelLarge: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      labelMedium: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
      labelSmall: TextStyle(
          fontFamily: "Noto Sans CJK SC",
          fontFamilyFallback: fallback,
          color: color),
    );
  }

  Widget _buildDesktopMain(BuildContext context) {
    return fluent.FluentApp.router(
      title: 'JiruHub',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      themeMode: c.theme,
      darkTheme: jiruFluentTheme(Brightness.dark),
      theme: jiruFluentTheme(Brightness.light),
      localizationsDelegates: [
        I18nUtils.flutterI18nDelegate,
      ],
      builder: (context, child) {
        return AppBackground(
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.noScaling,
            ),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: DefaultTextStyle(
                style: const TextStyle(
                  fontFamily: "Noto Sans CJK SC",
                  fontFamilyFallback: [
                    "Noto Sans CJK JP",
                    "Noto Sans CJK KR",
                    "Noto Sans CJK TC",
                    "Noto Sans CJK HK",
                    "Microsoft Yahei",
                    "SimSun",
                    "Arial Unicode MS",
                  ],
                ),
                child: child ?? const SizedBox(),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Punto de inicio: pantalla de carga sencilla con puntos flotando,
    // visible tanto en móvil como en escritorio.
    return SplashGate(
      child: PlatformBuildWidget(
        androidBuilder: _buildMobileMain,
        desktopBuilder: _buildDesktopMain,
      ),
    );
  }
}
