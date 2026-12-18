// Pruebas básicas de JiruHub.
//
// Antes este archivo era el del template de Flutter (contador con `MyApp`) y
// no compilaba: `MyApp` no existe en el proyecto. Ahora comprueba cosas
// reales y baratas de verificar, sin levantar la app completa (splash,
// media_kit, base de datos).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/utils/theme.dart';
import 'package:jiruhub/utils/version_utils.dart';

void main() {
  test('kMobileUi es false en escritorio y true en la vista previa', () {
    // En las pruebas se ejecuta en el escritorio, sin --dart-define.
    expect(kPhonePreview, isFalse);
    expect(kMobileUi, Platform.isAndroid);
  });

  test('VersionUtils compara versiones de los repos numéricamente', () {
    expect(VersionUtils.isNewer('v0.0.4', 'v0.0.3'), isTrue);
    expect(VersionUtils.isNewer('vv0.0.1', 'v0.1.0'), isFalse);
    expect(VersionUtils.isNewer('v0.1.0-beta', 'v0.1.0'), isFalse);
    expect(VersionUtils.clean('vv0.0.1'), 'v0.0.1');
  });

  test('el tema de JiruHub usa fondo oscuro y acento amarillo', () {
    final theme = jiruMaterialTheme(Brightness.dark);
    expect(theme.scaffoldBackgroundColor, JiruColors.black);
    expect(theme.colorScheme.primary, JiruColors.yellow);
  });

  testWidgets('un MaterialApp con el tema de JiruHub se dibuja sin errores',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: jiruMaterialTheme(Brightness.dark),
        home: const Scaffold(body: Center(child: Text('JiruHub'))),
      ),
    );

    expect(find.text('JiruHub'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
