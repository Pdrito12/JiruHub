import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:jiruhub/router/router.dart';
import 'package:jiruhub/utils/phone_preview.dart';

class RouterUtils {
  /// Cierra la pantalla actual (reproductor, visor de cómic/novela, ajustes de
  /// extensión...). Esas pantallas se abren con `Navigator.push`, no con rutas
  /// de GoRouter, así que hay que usar el Navigator. Antes se llamaba a
  /// `router.pop()` y reventaba cuando no había rutas de GoRouter que cerrar.
  static void pop() {
    // En Android (y en la vista previa de teléfono, que usa el mismo árbol de
    // widgets) la app no usa GoRouter: todo cuelga del Navigator de GetMaterialApp.
    if (Platform.isAndroid || kPhonePreview) {
      return Get.back();
    }
    final context = rootNavigatorKey.currentContext;
    if (context != null) {
      final navigator = Navigator.of(context);
      if (navigator.canPop()) {
        navigator.pop();
        return;
      }
    }
    // Último recurso: si la ruta sí pertenece a GoRouter.
    if (router.canPop()) {
      router.pop();
    }
  }
}
