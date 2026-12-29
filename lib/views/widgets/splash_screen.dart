import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Animación de entrada de JiruHub.
///
/// Deja UNO de estos archivos dentro de `assets/splash/`:
///   - jirucarga.mp4 / entrada.mp4   (video, se reproduce con media_kit)
///   - jirucarga.gif / entrada.gif   (GIF animado)
///   - jirucarga.webp / entrada.webp (WebP animado)
///
/// Si no existe ninguno, se muestran los tres puntos animados de siempre.
const List<String> kSplashVideoAssets = [
  'assets/splash/jirucarga.mp4',
  'assets/splash/entrada.mp4',
];
const List<String> kSplashImageAssets = [
  'assets/splash/jirucarga.gif',
  'assets/splash/jirucarga.webp',
  'assets/splash/entrada.gif',
  'assets/splash/entrada.webp',
];

/// Devuelve el primer asset que exista en el bundle.
String? _firstExistingAsset(Set<String> assets, List<String> candidates) {
  for (final candidate in candidates) {
    if (assets.contains(candidate)) return candidate;
  }
  return null;
}

/// Reproductor del splash que vive durante toda la sesión.
///
/// IMPORTANTE: no se debe destruir tras el splash. En Windows con GPU Intel,
/// liberar la textura de video de media_kit provoca un crash posterior en
/// dcomp.dll (DirectComposition). Mantenerlo vivo y en silencio es estable.
class SplashVideoHolder {
  static final SplashVideoHolder instance = SplashVideoHolder._();
  SplashVideoHolder._();

  Player? player;
  VideoController? controller;

  void ensure() {
    if (player != null) return;
    final p = Player();
    player = p;
    controller = VideoController(p);
  }
}

/// Primera pantalla Flutter: se monta antes de inicializar bases de datos,
/// red y reproductor para que nunca aparezca un frame vacío al abrir Android.
class StartupSplashApp extends StatefulWidget {
  const StartupSplashApp({super.key});

  @override
  State<StartupSplashApp> createState() => _StartupSplashAppState();
}

class _StartupSplashAppState extends State<StartupSplashApp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        backgroundColor: const Color(0xFF101014),
        body: SafeArea(
          child: Center(child: _FloatingDots(animation: _dots)),
        ),
      ),
    );
  }
}

/// Pantalla de carga: reproduce la animación de la mascota si existe.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.onFinished});

  /// Se llama cuando la animación terminó (o falló) y el splash ya puede ocultarse.
  final VoidCallback? onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dots;

  Player? _player;
  VideoController? _videoController;
  StreamSubscription<bool>? _completedSubscription;
  StreamSubscription<String>? _errorSubscription;

  String? _imageAsset;
  bool _waitingVideo = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _loadIntro();
  }

  Future<void> _loadIntro() async {
    if (Platform.isAndroid) {
      // El splash nativo y StartupSplashApp ya mantienen los puntos visibles
      // durante el arranque; evita abrir media_kit o esperar al manifiesto.
      await Future<void>.delayed(const Duration(milliseconds: 450));
      _finish();
      return;
    }

    final Set<String> assets;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      assets = manifest.listAssets().toSet();
    } catch (_) {
      _finish();
      return;
    }
    if (!mounted) return;

    final videoAsset = _firstExistingAsset(assets, kSplashVideoAssets);
    if (videoAsset != null) {
      // Fondo negro mientras el reproductor carga el primer frame.
      setState(() => _waitingVideo = true);
      await _startVideo(videoAsset);
      return;
    }

    final imageAsset = _firstExistingAsset(assets, kSplashImageAssets);
    if (imageAsset != null) {
      setState(() => _imageAsset = imageAsset);
      // No conocemos la duración de un GIF/WebP: tiempo fijo.
      Future<void>.delayed(const Duration(milliseconds: 3000), _finish);
      return;
    }

    // Sin animación personalizada: el gate sigue de inmediato.
    _finish();
  }

  Future<void> _startVideo(String asset) async {
    try {
      SplashVideoHolder.instance.ensure();
      final player = SplashVideoHolder.instance.player!;
      final controller = SplashVideoHolder.instance.controller!;

      await player.setVolume(0);
      await player.open(Media('asset:///$asset'), play: true);

      if (!mounted) return;

      _completedSubscription = player.stream.completed.listen((completed) {
        if (completed) _finish();
      });
      _errorSubscription = player.stream.error.listen((_) => _finish());

      _player = player;
      _videoController = controller;
      setState(() {});
    } catch (_) {
      _finish();
    }
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    // No se destruye el reproductor (ver SplashVideoHolder): solo se pausa.
    _player?.pause();
    widget.onFinished?.call();
  }

  @override
  void dispose() {
    _completedSubscription?.cancel();
    _errorSubscription?.cancel();
    // El reproductor se conserva a propósito; no llamar a dispose() aquí.
    _dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (_videoController != null) {
      content = Video(
        controller: _videoController!,
        fit: BoxFit.contain,
        fill: Colors.black,
        controls: (_) => const SizedBox.shrink(),
        subtitleViewConfiguration: const SubtitleViewConfiguration(
          visible: false,
        ),
      );
    } else if (_imageAsset != null) {
      content = Image.asset(
        _imageAsset!,
        fit: BoxFit.contain,
        gaplessPlayback: true,
      );
    } else if (_waitingVideo) {
      // Aún cargando el video: solo fondo negro.
      content = const SizedBox.shrink();
    } else {
      content = _FloatingDots(animation: _dots);
    }

    return Directionality(
      textDirection: TextDirection.ltr,
      child: ColoredBox(
        color: Colors.black,
        child: SizedBox.expand(
          child: Center(
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Tres puntos que flotan arriba/abajo en cascada, como "cargando".
class _FloatingDots extends StatelessWidget {
  const _FloatingDots({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            // Desfase por punto + onda triangular 0 -> -8 -> 0.
            final t = (animation.value + i * 0.2) % 1.0;
            final dy = -8.0 * (t < 0.5 ? t * 2 : (1 - t) * 2);
            return Transform.translate(
              offset: Offset(0, dy),
              child: Container(
                width: 14,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

/// Muestra [SplashScreen] sobre [child] durante un mínimo de [minDuration],
/// espera a que la animación termine (o hasta [maxDuration]) y luego la oculta
/// con una animación de salida. Sirve en móvil y escritorio.
class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.child,
    this.minDuration = const Duration(milliseconds: 300),
    this.maxDuration = const Duration(milliseconds: 30000),
    this.fadeOutDuration = const Duration(milliseconds: 450),
  });

  final Widget child;
  final Duration minDuration;
  final Duration maxDuration;
  final Duration fadeOutDuration;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> {
  bool _showSplash = true;
  bool _minElapsed = false;
  bool _contentDone = false;
  bool _capElapsed = false;

  Timer? _minTimer;
  Timer? _capTimer;

  @override
  void initState() {
    super.initState();
    _minTimer = Timer(widget.minDuration, () {
      _minElapsed = true;
      _maybeHide();
    });
    _capTimer = Timer(widget.maxDuration, () {
      _capElapsed = true;
      _maybeHide();
    });
  }

  void _onContentDone() {
    _contentDone = true;
    _maybeHide();
  }

  void _maybeHide() {
    if (!_showSplash) return;
    // Nunca menos de minDuration; si hay video, se espera a que acabe
    // (con maxDuration como límite de seguridad).
    if (_minElapsed && (_contentDone || _capElapsed)) {
      setState(() => _showSplash = false);
    }
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _capTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // SplashGate va por ENCIMA de la app (que aún no provee Directionality),
    // así que lo proveemos aquí.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Positioned.fill(child: widget.child),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedSwitcher(
                duration: widget.fadeOutDuration,
                child: _showSplash
                    ? SplashScreen(
                        key: const ValueKey('splash'),
                        onFinished: _onContentDone,
                      )
                    : const SizedBox.shrink(key: ValueKey('no-splash')),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
