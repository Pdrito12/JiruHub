import 'dart:io';

/// Vista previa del diseño de teléfono en Windows.
///
/// Se activa compilando con:
///   flutter run -d windows --dart-define=PHONE_PREVIEW=true
///
/// Hace que la app use las variantes "android" de los widgets y abre la
/// ventana con proporciones de teléfono, sin necesitar un emulador.
const bool kPhonePreview = bool.fromEnvironment('PHONE_PREVIEW');

/// Indica si la app debe comportarse como la versión de teléfono: en Android y
/// también en la vista previa de Windows. Sirve para elegir widgets Material,
/// navegación con GetX y diálogos propios del móvil. No usar para plugins que
/// solo existen en Android (brillo, volumen, galería...).
bool get kMobileUi => kPhonePreview || Platform.isAndroid;
