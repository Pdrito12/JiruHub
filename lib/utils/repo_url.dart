/// Normaliza las URLs que apuntan al repositorio de extensiones de JiruHub.
///
/// El repositorio se trasladó de `jephersonRD/JiruHub` (cuenta que ya no
/// existe) a `Pdrito12/JiruHub`. Algunos `index.json` y varias extensiones
/// antiguas todavía conservan las URLs del usuario anterior, así que las
/// reescribimos al vuelo para que las descargas y los iconos funcionen.
String normalizeRepoUrl(String value) {
  var url = value.replaceAll(
    RegExp(r'jephersonrd/jiruhub', caseSensitive: false),
    'Pdrito12/JiruHub',
  );
  // `@icon` a veces apunta a la página de GitHub en vez del archivo raw.
  url = url.replaceFirst(
    RegExp(r'^https://github\.com/Pdrito12/JiruHub/blob/main/'),
    'https://raw.githubusercontent.com/Pdrito12/JiruHub/main/',
  );
  return url;
}
