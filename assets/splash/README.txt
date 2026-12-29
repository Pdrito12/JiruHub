Animación de entrada de JiruHub
==============================

Coloca aquí UN archivo de animación (se muestra al abrir la app):

  jirucarga.mp4        Video actual (se reproduce con media_kit). Recomendado.
  jirucarga_poster.jpg Primer fotograma del video; se muestra al instante
                       mientras el reproductor abre el archivo.
  jirucarga.gif        GIF animado.
  jirucarga.webp       WebP animado.

También se aceptan los nombres "entrada.*" como alternativa
(para "entrada.mp4" el póster opcional es "entrada_poster.jpg").

Comportamiento
--------------
1. Fondo negro y póster del primer fotograma desde el primer frame de Flutter.
2. Se reproduce el video (sin audio, sin controles) y el video sustituye al
   póster con un fundido de 140 ms en cuanto sale su primer fotograma.
3. Al terminar (o si falla) se pasa a la app.
   - Si el video no muestra su primer fotograma en 6 s, se pasa a la app.
   - Límite máximo: 15 s.
   - Si no hay video ni imagen, se muestran los tres puntos animados.

Video actual (jirucarga.mp4)
----------------------------
- códec H.264 High, perfil yuv420p (máximo soporte en Windows, Linux y Android).
- 2162x2816 (vertical, relación ~0.77), 30 fps, 150 fotogramas, 5 s.
- ~31 Mbps, sin pista de audio.
- MP4 con "faststart" (moov al inicio) para arrancar sin retraso.
- jirucarga_poster.jpg se extrae del primer fotograma:

  ffmpeg -i jirucarga.mp4 -frames:v 1 -q:v 2 jirucarga_poster.jpg

Requisitos recomendados
-----------------------
- MP4 con códec H.264 y pixel format yuv420p, sin pista de audio.
- Resolución vertical (p. ej. 1440x1876 o 2162x2816) o horizontal. Se ajusta
  con BoxFit.contain sobre fondo negro, sin recortar al personaje.
- 30 fps y unos 5 s; cuanto más corto, más rápido se entra a la app.
- Calidad alta (CRF 14-18 o bitrate alto) para que se vea nítido en pantallas
  grandes.
- "faststart" obligatorio:

  ffmpeg -i original.mp4 -c copy -movflags +faststart jirucarga.mp4

- El video se empaqueta en el APK/ZIP de PC: un archivo de ~20 MB aumenta las
  descargas en la misma medida.

Importante: los assets se empaquetan al compilar. Tras cambiar el video y su
póster hay que cerrar la app y volver a ejecutar `flutter run` (el hot reload
no los ve).
