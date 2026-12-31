// ignore_for_file: use_build_context_synchronously
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_i18n/flutter_i18n.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/utils/request.dart';
import 'package:jiruhub/utils/router.dart';
import 'package:jiruhub/utils/version_utils.dart';
import 'package:jiruhub/views/widgets/button.dart';
import 'package:jiruhub/views/widgets/messenger.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

late PackageInfo packageInfo;
late AndroidDeviceInfo androidDeviceInfo;
late WindowsDeviceInfo windowsDeviceInfo;
late LinuxDeviceInfo linuxDeviceInfo;

class ApplicationUtils {
  static const MethodChannel _androidUpdates =
      MethodChannel('com.jiruhub.app/updates');
  static const String _releasesUrl =
      'https://api.github.com/repos/Pdrito12/JiruHub/releases?per_page=50';

  /// Evita que dos comprobaciones/actualizaciones automáticas se solapen.
  static bool _updateInProgress = false;

  static String? get _androidAbi {
    if (!Platform.isAndroid) return null;
    for (final abi in const ['arm64-v8a', 'armeabi-v7a', 'x86_64']) {
      if (androidDeviceInfo.supportedAbis.contains(abi)) return abi;
    }
    return null;
  }

  static Future ensureInitialized() async {
    packageInfo = await PackageInfo.fromPlatform();
    final deviceInfo = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      androidDeviceInfo = await deviceInfo.androidInfo;
      return packageInfo;
    }
    if (Platform.isLinux) {
      linuxDeviceInfo = await deviceInfo.linuxInfo;
      return packageInfo;
    }
    if (Platform.isWindows) {
      windowsDeviceInfo = await deviceInfo.windowsInfo;
    }
    return packageInfo;
  }

  static String get _desktopAssetName => Platform.isWindows
      ? 'JiruHub-windows-x64.zip'
      : 'JiruHub-linux-x64.tar.gz';

  /// Nombre del asset que corresponde a este dispositivo.
  static String? get _expectedAssetName {
    if (Platform.isAndroid) {
      final abi = _androidAbi;
      return abi == null ? null : 'JiruHub-$abi.apk';
    }
    return _desktopAssetName;
  }

  /// Convierte el tag de la release (`v0.1.11-android`) en versión limpia
  /// (`0.1.11`) para comparar y mostrar.
  static String _versionFromTag(String tag) {
    var value = tag.trim().replaceFirst(RegExp(r'^[vV]+'), '');
    value = value.replaceFirst(
      RegExp(r'-(android|windows|linux|pc|desktop)$', caseSensitive: false),
      '',
    );
    return value;
  }

  static Map<String, dynamic>? _assetForRelease(
    Map<String, dynamic> release,
  ) {
    final expectedName = _expectedAssetName;
    if (expectedName == null) return null;
    final assets = (release['assets'] as List?) ?? const [];
    for (final item in assets) {
      if (item is Map && item['name'] == expectedName) {
        return Map<String, dynamic>.from(item);
      }
    }
    return null;
  }

  /// Busca la release publicada más nueva que corresponda a esta plataforma.
  /// En escritorio exige que incluya el paquete de PC; en Android exige el
  /// sufijo `-android`.
  static Future<Map<String, dynamic>?> _findLatestRelease() async {
    final res = await dio.get(_releasesUrl);
    final data = res.data;
    if (data is! List) return null;

    Map<String, dynamic>? best;
    var bestVersion = '';
    for (final item in data) {
      if (item is! Map) continue;
      final candidate = Map<String, dynamic>.from(item);
      if (candidate['draft'] == true) continue;
      final tag = candidate['tag_name']?.toString() ?? '';
      if (tag.isEmpty) continue;

      if (Platform.isAndroid) {
        if (!tag.endsWith('-android')) continue;
      } else {
        if (_assetForRelease(candidate) == null) continue;
      }

      final version = _versionFromTag(tag);
      if (VersionUtils.isNewer(version, bestVersion)) {
        best = candidate;
        bestVersion = version;
      }
    }
    return best;
  }

  static checkUpdate(BuildContext context, {bool showSnackbar = false}) async {
    if (Platform.isAndroid) {
      return _checkUpdateAndroid(context, showSnackbar: showSnackbar);
    }
    return _checkUpdateDesktop(context, showSnackbar: showSnackbar);
  }

  /// Android: avisa de la nueva versión y abre el instalador del APK.
  static Future<void> _checkUpdateAndroid(
    BuildContext context, {
    required bool showSnackbar,
  }) async {
    try {
      final release = await _findLatestRelease();
      if (release == null) {
        if (showSnackbar) {
          showPlatformSnackbar(
            context: context,
            title: 'upgrade.check-update'.i18n,
            content: 'upgrade.error'.i18n,
          );
        }
        return;
      }
      final remoteVersion =
          _versionFromTag(release['tag_name']?.toString() ?? '');
      debugPrint('remoteVersion: $remoteVersion');
      final asset = _assetForRelease(release);

      if (!VersionUtils.isNewer(remoteVersion, packageInfo.version)) {
        if (showSnackbar && context.mounted) {
          showPlatformSnackbar(
            context: context,
            title: 'upgrade.check-update'.i18n,
            content: FlutterI18n.translate(
              context,
              'upgrade.no-update',
              translationParams: {'version': packageInfo.version},
            ),
          );
        }
        return;
      }

      if (!context.mounted) return;
      Get.to(
        Scaffold(
          appBar: AppBar(
            title: Text(
              FlutterI18n.translate(
                context,
                'upgrade.new-version',
                translationParams: {
                  'version': remoteVersion,
                },
              ),
            ),
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  FlutterI18n.translate(
                    context,
                    'settings.upgrade-subtitle',
                    translationParams: {'version': packageInfo.version},
                  ),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: Markdown(data: release['body']?.toString() ?? ''),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: PlatformFilledButton(
                    onPressed: () {
                      RouterUtils.pop();
                      if (asset != null) {
                        _downloadAndInstallAndroid(
                          context,
                          asset,
                          remoteVersion,
                        );
                      } else {
                        launchUrl(
                          Uri.parse(release['html_url'].toString()),
                          mode: LaunchMode.externalApplication,
                        );
                      }
                    },
                    child: Text(
                      asset != null
                          ? 'upgrade.install'.i18n
                          : 'upgrade.download'.i18n,
                    ),
                  ),
                )
              ],
            ),
          ),
        ),
        transition: Transition.rightToLeftWithFade,
      );
    } catch (e) {
      if (showSnackbar && context.mounted) {
        showPlatformSnackbar(
          context: context,
          title: 'upgrade.check-update'.i18n,
          content: 'upgrade.error'.i18n,
        );
      }
    }
  }

  /// Escritorio: si hay una versión nueva se descarga, se instala y la app se
  /// reinicia sola (en Windows y Linux). Si falla, se avisa sin cerrar la app.
  static Future<void> _checkUpdateDesktop(
    BuildContext context, {
    required bool showSnackbar,
  }) async {
    if (_updateInProgress) return;
    try {
      final release = await _findLatestRelease();
      if (release == null) {
        if (showSnackbar && context.mounted) {
          showPlatformSnackbar(
            context: context,
            title: 'upgrade.check-update'.i18n,
            content: 'upgrade.error'.i18n,
          );
        }
        return;
      }
      final remoteVersion =
          _versionFromTag(release['tag_name']?.toString() ?? '');
      debugPrint('remoteVersion: $remoteVersion');
      final asset = _assetForRelease(release);
      if (asset == null ||
          !VersionUtils.isNewer(remoteVersion, packageInfo.version)) {
        if (showSnackbar && context.mounted) {
          showPlatformSnackbar(
            context: context,
            title: 'upgrade.check-update'.i18n,
            content: FlutterI18n.translate(
              context,
              'upgrade.no-update',
              translationParams: {'version': packageInfo.version},
            ),
          );
        }
        return;
      }
      if (!context.mounted) return;
      await _autoUpdateDesktop(context, asset, remoteVersion);
    } catch (e) {
      if (showSnackbar && context.mounted) {
        showPlatformSnackbar(
          context: context,
          title: 'upgrade.check-update'.i18n,
          content: 'upgrade.error'.i18n,
        );
      }
    }
  }

  static Future<void> _autoUpdateDesktop(
    BuildContext context,
    Map<String, dynamic> asset,
    String version,
  ) async {
    if (_updateInProgress) return;
    _updateInProgress = true;

    final progress = ValueNotifier<_UpdateProgress>(
      _UpdateProgress('Descargando v$version...', 0),
    );
    var dialogOpen = true;

    void closeDialog() {
      if (!dialogOpen) return;
      dialogOpen = false;
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    final dialog = _UpdateProgressDialog(
      state: progress,
      currentVersion: packageInfo.version,
      targetVersion: version,
    );
    if (kMobileUi) {
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => dialog,
      );
    } else {
      fluent.showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => dialog,
      );
    }

    try {
      final url = asset['browser_download_url']?.toString() ?? '';
      final rawName = asset['name']?.toString() ?? '';
      final assetName = p.basename(rawName);
      if (url.isEmpty || assetName.isEmpty) {
        throw 'Datos de la actualización incompletos';
      }
      final expectedSize = asset['size'] is num
          ? (asset['size'] as num).toInt()
          : null;

      final tempRoot = Directory.systemTemp.createTempSync('jiruhub_update_');
      final downloadPath = p.join(tempRoot.path, assetName);

      progress.value = _UpdateProgress('Descargando v$version...', 0);
      await dio.download(
        url,
        downloadPath,
        deleteOnError: true,
        onReceiveProgress: (received, total) {
          final full = total > 0
              ? total
              : (expectedSize != null && expectedSize > 0
                  ? expectedSize
                  : -1);
          final fraction = full > 0
              ? (received / full).clamp(0.0, 1.0).toDouble()
              : null;
          progress.value = _UpdateProgress(
            'Descargando v$version...',
            fraction,
          );
        },
      );

      final downloaded = File(downloadPath);
      if (!downloaded.existsSync()) {
        throw 'No se descargó el archivo de actualización';
      }
      if (expectedSize != null &&
          expectedSize > 0 &&
          downloaded.lengthSync() != expectedSize) {
        throw 'El archivo descargado está incompleto '
            '(${downloaded.lengthSync()} de $expectedSize bytes)';
      }

      progress.value = const _UpdateProgress('Preparando la instalación...');
      final currentExe = Platform.resolvedExecutable;
      final exeName = p.basename(currentExe);
      final installDir = Directory(p.dirname(currentExe));

      final stagingDir = Directory(p.join(tempRoot.path, 'new'));
      stagingDir.createSync(recursive: true);

      if (Platform.isLinux) {
        final res = await Process.run(
          'tar',
          ['-xzf', downloadPath, '-C', stagingDir.path],
        );
        if (res.exitCode != 0) {
          throw 'No se pudo extraer la actualización (tar ${res.exitCode})';
        }
      } else if (Platform.isWindows) {
        final script = 'Expand-Archive -LiteralPath '
            "'${_psQuote(downloadPath)}' -DestinationPath "
            "'${_psQuote(stagingDir.path)}' -Force";
        final res = await Process.run(
          'powershell',
          ['-NoProfile', '-NonInteractive', '-Command', script],
        );
        if (res.exitCode != 0) {
          throw 'No se pudo extraer la actualización '
              '(PowerShell ${res.exitCode})';
        }
      } else {
        throw 'Plataforma no soportada';
      }

      if (!File(p.join(stagingDir.path, exeName)).existsSync()) {
        throw 'La actualización no contiene $exeName';
      }

      // Comprobar antes de salir que la carpeta de instalación se puede
      // escribir; si no, se avisa y la app sigue abierta.
      final probe = File(p.join(installDir.path, '.jiruhub_update_probe'));
      try {
        probe.writeAsStringSync('ok', flush: true);
        probe.deleteSync();
      } catch (e) {
        throw 'No se puede escribir en la carpeta de instalación '
            '(${installDir.path})';
      }

      progress.value =
          _UpdateProgress('Instalando v$version y reiniciando...');

      if (Platform.isWindows) {
        final updaterDir = Directory.systemTemp.createTempSync('jiruhub_updater_');
        final scriptPath = p.join(updaterDir.path, 'update.ps1');
        // BOM UTF-8 para que Windows PowerShell 5.1 lea bien rutas con acentos.
        File(scriptPath).writeAsBytesSync([
          0xEF,
          0xBB,
          0xBF,
          ...utf8.encode(_windowsUpdaterScript),
        ], flush: true);

        // Se lanza a través de cmd: en Windows, `powershell.exe` iniciado
        // directamente en modo detached termina sin ejecutar el script.
        await Process.start(
          'cmd.exe',
          [
            '/c',
            'powershell.exe',
            '-NoProfile',
            '-ExecutionPolicy',
            'Bypass',
            '-WindowStyle',
            'Hidden',
            '-File',
            scriptPath,
            '-WaitPid',
            '$pid',
            '-Source',
            stagingDir.path,
            '-Destination',
            installDir.path,
            '-ExeName',
            exeName,
          ],
          workingDirectory: installDir.path,
          mode: ProcessStartMode.detached,
        );
      } else {
        final updaterDir = Directory.systemTemp.createTempSync('jiruhub_updater_');
        final scriptPath = p.join(updaterDir.path, 'update.sh');
        File(scriptPath).writeAsStringSync(_linuxUpdaterScript, flush: true);
        await Process.run('chmod', ['+x', scriptPath]);
        await Process.start(
          '/bin/sh',
          [
            scriptPath,
            '$pid',
            stagingDir.path,
            installDir.path,
            exeName,
          ],
          workingDirectory: installDir.path,
          mode: ProcessStartMode.detached,
        );
      }

      // El actualizador externo espera a que este proceso termine, reemplaza
      // los archivos y vuelve a abrir JiruHub (que mostrará el intro de nuevo).
      await Future<void>.delayed(const Duration(milliseconds: 200));
      exit(0);
    } catch (e) {
      closeDialog();
      _updateInProgress = false;
      if (context.mounted) {
        showPlatformSnackbar(
          context: context,
          title: 'upgrade.check-update'.i18n,
          content: '${'upgrade.error'.i18n}\n$e',
          severity: fluent.InfoBarSeverity.error,
        );
      }
    }
  }

  /// Android: descarga el APK y pide al código nativo que abra el instalador.
  static Future<void> _downloadAndInstallAndroid(
    BuildContext context,
    Map<String, dynamic> asset,
    String version,
  ) async {
    var loadingDialogVisible = true;
    Get.dialog(
      const Center(
        child: Card(
          child: Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Downloading update...'),
              ],
            ),
          ),
        ),
      ),
      barrierDismissible: false,
    );

    try {
      final url = asset['browser_download_url'] as String;
      final tempDir = await getTemporaryDirectory();
      final downloadDir = Directory('${tempDir.path}/updates');
      await downloadDir.create(recursive: true);
      final downloadPath = '${downloadDir.path}/${asset['name']}';

      await dio.download(url, downloadPath);

      Get.back();
      loadingDialogVisible = false;
      final status = await _androidUpdates.invokeMethod<String>(
        'installApk',
        {'path': downloadPath},
      );
      if (status == 'permission_requested' && context.mounted) {
        showPlatformSnackbar(
          context: context,
          title: 'upgrade.install'.i18n,
          content: 'upgrade.allow-install'.i18n,
        );
      }
    } catch (e) {
      if (loadingDialogVisible) Get.back();
      if (context.mounted) {
        showPlatformSnackbar(
          context: context,
          title: 'Update failed',
          content: e.toString(),
        );
      }
    }
  }

  static String _psQuote(String value) => value.replaceAll("'", "''");

  /// Actualizador de Windows: espera a que la app termine, copia los archivos
  /// nuevos con robocopy (reintentando si algo sigue bloqueado), abre la nueva
  /// versión y borra los temporales.
  static const String _windowsUpdaterScript = r'''
param(
  [int]$WaitPid,
  [string]$Source,
  [string]$Destination,
  [string]$ExeName
)
$ErrorActionPreference = 'SilentlyContinue'
$deadline = (Get-Date).AddSeconds(45)
while ((Get-Process -Id $WaitPid -ErrorAction SilentlyContinue) -and ((Get-Date) -lt $deadline)) {
  Start-Sleep -Milliseconds 200
}
Start-Sleep -Milliseconds 600
$ok = $false
for ($i = 0; $i -lt 20; $i++) {
  & robocopy $Source $Destination /E /IS /IT /R:2 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -lt 8) { $ok = $true; break }
  Start-Sleep -Milliseconds 500
}
Start-Process -FilePath (Join-Path $Destination $ExeName) -WorkingDirectory $Destination
Start-Sleep -Milliseconds 700
if ($ok) {
  $root = Split-Path -Parent $Source
  if ($root -and (Test-Path -LiteralPath $root)) {
    Remove-Item -LiteralPath $root -Recurse -Force
  }
}
$updater = $PSScriptRoot
Start-Process -FilePath 'cmd.exe' -ArgumentList '/c', ('ping -n 3 127.0.0.1 >nul & rmdir /s /q "' + $updater + '"') -WindowStyle Hidden
''';

  /// Actualizador de Linux: espera a que la app termine, copia la versión
  /// nueva sobre la carpeta de instalación, la vuelve a abrir y limpia.
  static const String _linuxUpdaterScript = r'''
#!/bin/sh
PID="$1"
SRC="$2"
DST="$3"
EXE="$4"
i=0
while kill -0 "$PID" 2>/dev/null; do
  i=$((i+1))
  [ "$i" -ge 180 ] && break
  sleep 0.25
done
sleep 0.5
j=0
while [ "$j" -lt 20 ]; do
  if cp -a "$SRC"/. "$DST"/ 2>/dev/null; then break; fi
  j=$((j+1))
  sleep 0.5
done
chmod +x "$DST/$EXE" 2>/dev/null
cd "$DST" || exit 0
nohup "./$EXE" >/dev/null 2>&1 &
ROOT=$(dirname "$SRC")
UPDIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
nohup sh -c 'sleep 2; rm -rf "$1" "$2"' sh "$ROOT" "$UPDIR" >/dev/null 2>&1 &
exit 0
''';
}

class _UpdateProgress {
  const _UpdateProgress(this.message, [this.progress]);

  final String message;
  final double? progress;
}

class _UpdateProgressDialog extends StatelessWidget {
  const _UpdateProgressDialog({
    required this.state,
    required this.currentVersion,
    required this.targetVersion,
  });

  final ValueNotifier<_UpdateProgress> state;
  final String currentVersion;
  final String targetVersion;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_UpdateProgress>(
      valueListenable: state,
      builder: (context, value, _) {
        final fraction = value.progress;
        final content = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Versión actual: v$currentVersion'),
            const SizedBox(height: 4),
            Text(
              'Nueva versión: v$targetVersion',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            Text(value.message),
            const SizedBox(height: 10),
            LinearProgressIndicator(value: fraction),
            if (fraction != null) ...[
              const SizedBox(height: 8),
              Text(
                '${(fraction * 100).clamp(0, 100).toStringAsFixed(0)} %',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ],
        );
        if (kMobileUi) {
          return AlertDialog(
            title: const Text('Actualización de JiruHub'),
            content: content,
            actions: const [],
          );
        }
        return fluent.ContentDialog(
          constraints: const BoxConstraints(maxWidth: 420),
          title: const Text('Actualización de JiruHub'),
          content: content,
          actions: const [],
        );
      },
    );
  }
}
