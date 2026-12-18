Animación de entrada de JiruHub
==============================

Coloca aquí UN archivo de animación (se muestra al abrir la app):

  jirucarga.mp4    Video actual (se reproduce con media_kit). Recomendado.
  jirucarga.gif    GIF animado.
  jirucarga.webp   WebP animado.

También se aceptan los nombres "entrada.*" como alternativa.

Comportamiento
--------------
1. Fondo negro.
2. Se reproduce el video (sin audio, sin controles).
3. Al terminar, se hace un fundido y aparece la app.
   - Límite de seguridad: 30 s.
   - Si el video falla o no existe, la app aparece de inmediato.

Requisitos recomendados
-----------------------
- MP4 con códec H.264 (máximo soporte en Windows, Linux y Android).
- Resolución 1080x1920 (vertical) o 1920x1080 (horizontal). Se ajusta con
  BoxFit.contain sobre fondo negro, sin recortar al personaje.
- Sin pista de audio (se silencia igualmente).
- Tamaño ideal: menos de 10 MB.

Importante: los assets se empaquetan al compilar. Tras cambiar el video hay
que cerrar la app y volver a ejecutar `flutter run` (el hot reload no lo ve).
