import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:jiruhub/utils/theme.dart';

/// Imagen de fondo de la app (assets/images/jirufondo.png).
const String kJiruBackgroundAsset = 'assets/images/jirufondo.png';

/// Fondo global: la ilustración de la mascota con un degradado suave solo
/// en la parte inferior, para que el arte se vea y el contenido se lea.
class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.child,
    this.alignment = Alignment.topRight,
    this.dim = 0.0,
  });

  final Widget child;

  /// Punto de la imagen que se mantiene visible al recortar.
  final Alignment alignment;

  /// Velo negro extra (0.0 - 1.0) para mejorar la legibilidad sobre el arte.
  final double dim;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: JiruColors.black),
        Image.asset(
          kJiruBackgroundAsset,
          fit: BoxFit.cover,
          alignment: alignment,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) {
            debugPrint('No se pudo cargar el fondo: $error');
            return const SizedBox.shrink();
          },
        ),
        if (dim > 0) ColoredBox(color: Colors.black.withValues(alpha: dim)),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x00000000),
                Color(0x00000000),
                Color(0x99000000),
              ],
              stops: [0.0, 0.55, 1.0],
            ),
          ),
        ),
        child,
      ],
    );
  }
}
