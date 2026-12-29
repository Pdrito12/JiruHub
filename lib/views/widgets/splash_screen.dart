import 'dart:async';
import 'dart:ui' as ui;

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

/// Primer fotograma del video. Se muestra al instante mientras el reproductor
/// abre el archivo, para que nunca se vea una pantalla negra esperando.
const String kSplashDefaultPosterAsset = 'assets/splash/jirucarga_poster.jpg';

/// Devuelve el primer asset que exista en el bundle.
String? _firstExistingAsset(Set<String> assets, List<String> candidates) {
  for (final candidate in candidates) {
    if (assets.contains(candidate)) return candidate;
  }
  return null;
}

/// Controla la animación de entrada una sola vez por sesión.
///
/// Se empieza a reproducir desde el primer momento (antes de inicializar Hive,
/// la red o las extensiones). Cuando termina, [done] se completa y la app puede
/// mostrarse. El reproductor NO se destruye después: en Windows con GPU Intel
/// liberar la textura de video de media_kit provoca un crash posterior en
/// dcomp.dll (DirectComposition). Mantenerlo vivo y en silencio es estable.
class SplashIntro extends ChangeNotifier {
  static final SplashIntro instance = SplashIntro._();
  SplashIntro._();

  Player? player;
  VideoController? controller;

  String? videoAsset;
  String? imageAsset;
  String? posterAsset = kSplashDefaultPosterAsset;

  ui.Image? _posterImage;
  Future<void>? _prepareFuture;
  bool _finished = false;
  bool _firstFrameReady = false;
  Future<void>? _startFuture;
  final Completer<void> _done = Completer<void>();

  Timer? _openTimer;
  Timer? _maxTimer;
  Timer? _posterTimer;
  StreamSubscription<bool>? _completedSubscription;
  StreamSubscription<String>? _errorSubscription;
  StreamSubscription<Duration>? _positionSubscription;

  bool get finished => _finished;
  bool get firstFrameReady => _firstFrameReady;

  /// Póster ya decodificado en memoria (se pinta desde el primer frame).
  ui.Image? get posterImage => _posterImage;

  /// Se completa cuando el video terminó (o falló y hay que pasar a la app).
  Future<void> get done => _done.future;

  /// Detecta los assets del intro y decodifica el póster. Se llama antes de
  /// `runApp` para que el primer frame de Flutter ya muestre la imagen nítida
  /// del intro en lugar de un fondo negro.
  Future<void> prepare() => _prepareFuture ??= _prepare();

  Future<void> _prepare() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final assets = manifest.listAssets().toSet();

      final video = _firstExistingAsset(assets, kSplashVideoAssets);
      if (video != null) {
        videoAsset = video;
        posterAsset = _posterForVideo(video, assets);
      } else {
        final image = _firstExistingAsset(assets, kSplashImageAssets);
        if (image != null) {
          imageAsset = image;
          posterAsset = null;
        } else {
          posterAsset = null;
        }
      }
    } catch (_) {
      posterAsset = null;
    }

    await _decodePoster();
  }

  Future<void> _decodePoster() async {
    final asset = posterAsset;
    if (asset == null || imageAsset != null) return;
    try {
      final data = await rootBundle.load(asset);
      // A 720 px de ancho sobra para el splash y ocupa mucha menos memoria
      // que decodificar el póster a su resolución completa.
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        targetWidth: 720,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      _posterImage = frame.image;
    } catch (_) {
      _posterImage = null;
    }
  }

  Future<void> start() => _startFuture ??= _start();

  Future<void> _start() async {
    await prepare();
    if (_finished) return;

    final video = videoAsset;
    if (video != null) {
      notifyListeners();
      // Dejar que Flutter pinte el primer frame (el póster ya está decodificado)
      // antes de crear el reproductor: inicializar libmpv bloquea el hilo de UI
      // y si ocurre antes del primer frame la ventana tarda en mostrar imagen.
      await WidgetsBinding.instance.endOfFrame;
      if (_finished) return;
      await _openVideo(video);
      return;
    }

    if (imageAsset != null) {
      notifyListeners();
      // No conocemos la duración de un GIF/WebP: tiempo fijo.
      _maxTimer = Timer(const Duration(milliseconds: 2800), finish);
      return;
    }

    finish();
  }

  String? _posterForVideo(String video, Set<String> assets) {
    if (video.contains('entrada')) {
      for (final candidate in const [
        'assets/splash/entrada_poster.jpg',
        kSplashDefaultPosterAsset,
      ]) {
        if (assets.contains(candidate)) return candidate;
      }
      return null;
    }
    return assets.contains(kSplashDefaultPosterAsset)
        ? kSplashDefaultPosterAsset
        : null;
  }

  Future<void> _openVideo(String video) async {
    try {
      final p = Player();
      player = p;
      final c = VideoController(p);
      controller = c;

      _completedSubscription = p.stream.completed.listen((completed) {
        if (completed) finish();
      });
      _errorSubscription = p.stream.error.listen((_) => finish());
      _positionSubscription = p.stream.position.listen((position) {
        if (position > Duration.zero) _markFirstFrameReady();
      });

      // Aviso fiable de que la textura ya dibujó el primer fotograma.
      c.waitUntilFirstFrameRendered
          .then((_) => _markFirstFrameReady())
          .catchError((_) {});

      // Montar el widget Video antes de abrir para que la textura esté lista.
      notifyListeners();

      // Límites de seguridad: si el video no arranca en 6 s se pasa a la app;
      // si se queda colgado a mitad, como máximo 15 s en total.
      _openTimer = Timer(const Duration(seconds: 6), () {
        if (!_firstFrameReady) finish();
      });
      _maxTimer = Timer(const Duration(seconds: 15), finish);

      await p.setVolume(0);
      await p.open(Media('asset:///$video'), play: true);

      // Si se agotó el tiempo mientras abría, no debe seguir sonando/avanzando
      // por detrás de la pantalla principal.
      if (_finished) await p.pause();
    } catch (_) {
      finish();
    }
  }

  void _markFirstFrameReady() {
    if (_firstFrameReady || _finished) return;
    _firstFrameReady = true;
    _openTimer?.cancel();
    notifyListeners();
    // Esperar a que termine el fundido del póster antes de liberar su memoria.
    _posterTimer = Timer(const Duration(milliseconds: 400), _releasePoster);
  }

  void _releasePoster() {
    _posterTimer?.cancel();
    _posterTimer = null;
    final image = _posterImage;
    _posterImage = null;
    posterAsset = null;
    image?.dispose();
  }

  void finish() {
    if (_finished) return;
    _finished = true;
    _openTimer?.cancel();
    _maxTimer?.cancel();
    _completedSubscription?.cancel();
    _errorSubscription?.cancel();
    _positionSubscription?.cancel();
    // El reproductor se conserva a propósito (ver comentario de la clase).
    player?.pause();
    _releasePoster();
    if (!_done.isCompleted) _done.complete();
    notifyListeners();
  }
}

/// Primera pantalla Flutter: se monta antes de inicializar bases de datos,
/// red y extensiones para que el video (o su primer fotograma) aparezca de
/// inmediato al abrir la app.
class StartupSplashApp extends StatelessWidget {
  const StartupSplashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const Scaffold(
        backgroundColor: Colors.black,
        body: _SplashIntroView(),
      ),
    );
  }
}

/// Visual del splash: video con póster encima hasta el primer fotograma,
/// imagen animada o los tres puntos de carga.
class _SplashIntroView extends StatefulWidget {
  const _SplashIntroView();

  @override
  State<_SplashIntroView> createState() => _SplashIntroViewState();
}

class _SplashIntroViewState extends State<_SplashIntroView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  SplashIntro get _intro => SplashIntro.instance;

  @override
  void initState() {
    super.initState();
    // Idempotente: si main.dart ya lo inició, devuelve el mismo Future.
    unawaited(_intro.start());
  }

  @override
  void dispose() {
    _dots.dispose();
    super.dispose();
  }

  Widget _image(String asset) {
    return Image.asset(
      asset,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => _dotsView(),
    );
  }

  Widget _poster() {
    final image = _intro.posterImage;
    if (image != null) {
      return RawImage(
        image: image,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
      );
    }
    final asset = _intro.posterAsset;
    if (asset != null) {
      return _image(asset);
    }
    return const SizedBox.shrink();
  }

  bool get _hasPoster =>
      _intro.posterImage != null || _intro.posterAsset != null;

  Widget _dotsView() {
    return Center(child: _FloatingDots(animation: _dots));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _intro,
      builder: (context, _) {
        final controller = _intro.controller;
        if (controller != null) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Video(
                controller: controller,
                fit: BoxFit.contain,
                fill: Colors.black,
                filterQuality: FilterQuality.high,
                wakelock: false,
                pauseUponEnteringBackgroundMode: false,
                controls: (_) => const SizedBox.shrink(),
                subtitleViewConfiguration:
                    const SubtitleViewConfiguration(visible: false),
              ),
              if (_hasPoster)
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: _intro.firstFrameReady ? 0 : 1,
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOut,
                    child: _poster(),
                  ),
                ),
            ],
          );
        }

        if (_intro.imageAsset != null) {
          return _image(_intro.imageAsset!);
        }

        if (_hasPoster) {
          return _poster();
        }

        return _dotsView();
      },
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
                  color: Color(0xFFFFC107),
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
