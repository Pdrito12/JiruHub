import 'dart:async';
import 'dart:convert';
import 'dart:ffi' hide Size;
import 'dart:io';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:ffi/ffi.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart';
import 'package:jiruhub/controllers/application_controller.dart';
import 'package:jiruhub/data/services/download_service.dart';
import 'package:jiruhub/data/services/watched_service.dart';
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
import 'package:path/path.dart' as p;

/// Se mantiene abierto mientras viva la app: bloquea el arranque de una segunda
/// instancia (que si no se queda esperando el lock de Isar sin mostrar nada).
RandomAccessFile? _instanceLockFile;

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

    final bool isDesktop = !Platform.isAndroid;

    // En escritorio se prepara primero la ventana (oculta hasta el primer
    // frame de Flutter) y los datos locales que necesita para su tamaño.
    if (isDesktop) {
      await JiruHubDirectory.ensureInitialized();
      // Si JiruHub ya está abierto, se enfoca esa ventana y se sale; así nunca
      // se queda una segunda instancia oculta esperando el lock de Isar.
      if (!_acquireSingleInstanceLock()) {
        await _focusExistingWindow();
        exit(0);
      }
      await JiruHubStorage.ensureInitialized();
      MiruLog.ensureInitialized();
      await ApplicationUtils.ensureInitialized();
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
      await windowManager.waitUntilReadyToShow(windowOptions, null);
      if (Platform.isWindows) {
        // La ventana se crea invisible (opacidad 0) y recién se muestra cuando
        // Flutter ya pintó el primer frame; así no aparece el destello blanco
        // que Windows muestra antes de la primera presentación.
        await windowManager.setOpacity(0);
      }
      if (!kPhonePreview) {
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
      }
    }

    MediaKit.ensureInitialized();

    // Preparar el póster del intro (se decodifica una sola vez) para que el
    // primer frame que pinte Flutter ya muestre la imagen y no un fondo negro.
    final intro = SplashIntro.instance;
    await intro.prepare();

    // Arrancar YA el splash con el video de intro. En Android ocurre antes de
    // inicializar Hive, la red y las extensiones para que el video aparezca
    // de inmediato, sin pantalla negra ni esperar a que cargue toda la app.
    runApp(const StartupSplashApp());
    unawaited(intro.start());

    if (isDesktop) {
      unawaited(_revealDesktopWindow());
    }

    // El resto de la inicialización sigue en paralelo mientras se ve el video.
    if (!isDesktop) {
      await JiruHubDirectory.ensureInitialized();
      await JiruHubStorage.ensureInitialized();
      MiruLog.ensureInitialized();
      await ApplicationUtils.ensureInitialized();
    }
    await MiruRequest.ensureInitialized();
    ExtensionUtils.ensureInitialized();

    // Salir del splash cuando el video terminó (o falló) y la app ya está lista.
    await intro.done;

    if (Platform.isAndroid) {
      SystemUiOverlayStyle style = const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      );
      SystemChrome.setSystemUIOverlayStyle(style);
    }

    runApp(const MainApp());

    if (isDesktop) {
      HardwareKeyboard.instance.addHandler(_handleDesktopShortcuts);
    }
  }, (error, stack) {
    logger.severe("", error, stack);
  });
}

/// Toma un bloqueo exclusivo no bloqueante en la carpeta de datos de JiruHub.
/// Devuelve false si otra instancia ya lo tiene.
bool _acquireSingleInstanceLock() {
  if (_instanceLockFile != null) return true;
  try {
    final lockPath = p.join(JiruHubDirectory.getDirectory, 'jiruhub.lock');
    final raf = File(lockPath).openSync(mode: FileMode.append);
    try {
      raf.lockSync(FileLock.exclusive);
    } catch (_) {
      raf.closeSync();
      return false;
    }
    _instanceLockFile = raf;
    return true;
  } catch (_) {
    // Si el sistema de archivos no permite el bloqueo, es preferible abrir la
    // app antes que impedir el arranque.
    return true;
  }
}

/// Intenta traer al frente la ventana de la instancia que ya está abierta.
Future<void> _focusExistingWindow() async {
  if (Platform.isWindows) {
    try {
      final user32 = DynamicLibrary.open('user32.dll');
      final findWindow = user32.lookupFunction<
          Pointer<Void> Function(Pointer<Utf16>, Pointer<Utf16>),
          Pointer<Void> Function(Pointer<Utf16>, Pointer<Utf16>)>('FindWindowW');
      final showWindow = user32.lookupFunction<
          Int32 Function(Pointer<Void>, Int32),
          int Function(Pointer<Void>, int)>('ShowWindow');
      final setForegroundWindow = user32.lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)>('SetForegroundWindow');
      final bringWindowToTop = user32.lookupFunction<
          Int32 Function(Pointer<Void>),
          int Function(Pointer<Void>)>('BringWindowToTop');
      final getForegroundWindow = user32.lookupFunction<
          Pointer<Void> Function(),
          Pointer<Void> Function()>('GetForegroundWindow');
      final getWindowThreadProcessId = user32.lookupFunction<
          Uint32 Function(Pointer<Void>, Pointer<Void>),
          int Function(Pointer<Void>, Pointer<Void>)>('GetWindowThreadProcessId');
      final attachThreadInput = user32.lookupFunction<
          Int32 Function(Uint32, Uint32, Int32),
          int Function(int, int, int)>('AttachThreadInput');
      final switchToThisWindow = user32.lookupFunction<
          Void Function(Pointer<Void>, Int32),
          void Function(Pointer<Void>, int)>('SwitchToThisWindow');
      final getCurrentThreadId = DynamicLibrary.open('kernel32.dll')
          .lookupFunction<Uint32 Function(), int Function()>(
              'GetCurrentThreadId');
      final className = 'FLUTTER_RUNNER_WIN32_WINDOW'.toNativeUtf16();
      final windowTitle = 'jiruhub'.toNativeUtf16();
      try {
        final hwnd = findWindow(className, windowTitle);
        if (hwnd != nullptr) {
          // Windows solo deja robar el foco al proceso en primer plano; al
          // enlazar la entrada de este hilo con la del hilo en primer plano,
          // SetForegroundWindow funciona aunque esta instancia arranque en
          // segundo plano.
          final foreground = getForegroundWindow();
          final foregroundThread = foreground != nullptr
              ? getWindowThreadProcessId(foreground, nullptr)
              : 0;
          final currentThread = getCurrentThreadId();
          var attached = false;
          if (foregroundThread != 0 && foregroundThread != currentThread) {
            attached =
                attachThreadInput(currentThread, foregroundThread, 1) != 0;
          }
          showWindow(hwnd, 9); // SW_RESTORE: la muestra y la restaura.
          bringWindowToTop(hwnd);
          setForegroundWindow(hwnd);
          // Refuerzo extra: es el mismo cambio de foco que hace Alt+Tab.
          switchToThisWindow(hwnd, 1);
          if (attached) {
            attachThreadInput(currentThread, foregroundThread, 0);
          }
        }
      } finally {
        malloc.free(className);
        malloc.free(windowTitle);
      }
    } catch (_) {}
  } else if (Platform.isLinux) {
    try {
      await Process.run('wmctrl', ['-a', 'jiruhub']);
    } catch (_) {}
  }
}

/// Muestra/enfoca la ventana de escritorio cuando ya hay contenido que pintar.
///
/// En Windows el runner nativo recién hace visible la ventana cuando Flutter
/// dibujó el primer frame; esperar a `isVisible()` evita el destello blanco
/// que provoca mostrarla antes de tiempo. En Linux la ventana ya está visible
/// desde que arranca GTK, así que solo se enfoca y maximiza.
Future<void> _revealDesktopWindow() async {
  if (Platform.isWindows) {
    var visible = false;
    for (var i = 0; i < 300; i++) {
      visible = await windowManager.isVisible();
      if (visible) break;
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    if (!visible) await windowManager.show();
    // Dejar que Flutter rasterice y presente el primer frame (el póster) en la
    // ventana aún invisible; si se hace visible antes, Windows alcanza a
    // mostrar un destello blanco mientras llega la primera textura.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    await windowManager.setOpacity(1);
  } else {
    await windowManager.show();
  }

  if (kPhonePreview) {
    await windowManager.setMinimumSize(const Size(320, 480));
    await windowManager.focus();
    return;
  }
  // Arrancar maximizado (pantalla completa nativa con F11).
  await windowManager.maximize();
  await windowManager.focus();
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
    if (!Get.isRegistered<DownloadService>()) {
      Get.put(DownloadService());
    }
    if (!Get.isRegistered<WatchedService>()) {
      Get.put(WatchedService());
    }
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
    // El splash (video de intro) ya se reprodujo en StartupSplashApp antes de
    // montar MainApp, así que aquí se muestra directamente la app sin repetirlo.
    return PlatformBuildWidget(
      androidBuilder: _buildMobileMain,
      desktopBuilder: _buildDesktopMain,
    );
  }
}
