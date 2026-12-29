// ignore_for_file: use_build_context_synchronously
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_i18n/flutter_i18n.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:jiruhub/utils/i18n.dart';
import 'package:jiruhub/utils/request.dart';
import 'package:jiruhub/utils/phone_preview.dart';
import 'package:jiruhub/utils/router.dart';
import 'package:jiruhub/utils/version_utils.dart';
import 'package:jiruhub/views/widgets/button.dart';
import 'package:jiruhub/views/widgets/messenger.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:path_provider/path_provider.dart';

late PackageInfo packageInfo;
late AndroidDeviceInfo androidDeviceInfo;
late WindowsDeviceInfo windowsDeviceInfo;
late LinuxDeviceInfo linuxDeviceInfo;

class ApplicationUtils {
  static const MethodChannel _androidUpdates =
      MethodChannel('com.jiruhub.app/updates');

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

  static checkUpdate(BuildContext context, {bool showSnackbar = false}) async {
    try {
      const url =
          "https://api.github.com/repos/Pdrito12/JiruHub/releases?per_page=50";
      final res = await dio.get(url);
      Map<String, dynamic>? release;
      if (Platform.isAndroid) {
        for (final item in res.data as List) {
          final candidate = Map<String, dynamic>.from(item as Map);
          final tag = candidate['tag_name']?.toString() ?? '';
          final isAndroidRelease = tag.endsWith('-android');
          if (candidate['draft'] != true &&
              isAndroidRelease == Platform.isAndroid) {
            release = candidate;
            break;
          }
        }
      } else {
        for (final item in res.data as List) {
          final candidate = Map<String, dynamic>.from(item as Map);
          if (candidate['draft'] == true) continue;
          final assets = candidate['assets'] as List? ?? const [];
          final hasDesktopAsset = assets.any(
            (a) => a is Map && a['name'] == _desktopAssetName,
          );
          if (hasDesktopAsset) {
            release = candidate;
            break;
          }
        }
      }
      if (release == null) return;
      final updateRelease = release;
      final tagName = updateRelease["tag_name"] as String;
      final remoteVersion = tagName.replaceFirst('v', '');
      debugPrint('remoteVersion: $remoteVersion');
      // Solo avisar si la versión publicada es MÁS NUEVA. Antes bastaba con
      // que fuese distinta, y al llevar la 0.1.4 con la release 0.1.3 el
      // aviso aparecía en cada arranque.
      if (VersionUtils.isNewer(remoteVersion, packageInfo.version)) {
        final assets = updateRelease['assets'] as List;
        final expectedName = Platform.isAndroid
            ? (_androidAbi == null ? null : 'JiruHub-$_androidAbi.apk')
            : _desktopAssetName;
        Map<String, dynamic>? asset;
        if (expectedName != null) {
          try {
            asset = assets.firstWhere(
              (a) => (a['name'] as String) == expectedName,
            ) as Map<String, dynamic>;
          } catch (_) {
            asset = null;
          }
        }

        if (kMobileUi) {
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
                  children: [
                    Expanded(child: Markdown(data: updateRelease['body'])),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: PlatformFilledButton(
                        onPressed: () {
                          RouterUtils.pop();
                          if (Platform.isAndroid && asset != null) {
                            _downloadAndInstall(context, asset, remoteVersion);
                          } else {
                            launchUrl(
                              Uri.parse(updateRelease['html_url']),
                              mode: LaunchMode.externalApplication,
                            );
                          }
                        },
                        child: Text(
                          Platform.isAndroid && asset != null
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
          return;
        }

        showPlatformDialog(
          context: context,
          title: FlutterI18n.translate(
            context,
            'upgrade.new-version',
            translationParams: {
              'version': remoteVersion,
            },
          ),
          content: Markdown(
            shrinkWrap: true,
            data: updateRelease['body'],
          ),
          actions: [
            PlatformTextButton(
              onPressed: () {
                RouterUtils.pop();
              },
              child: Text('upgrade.not-now'.i18n),
            ),
            PlatformFilledButton(
              onPressed: () {
                RouterUtils.pop();
                if (asset != null) {
                  _downloadAndInstall(context, asset, remoteVersion);
                } else {
                  launchUrl(
                    Uri.parse(updateRelease['html_url']),
                    mode: LaunchMode.externalApplication,
                  );
                }
              },
              child: Text(
                asset != null ? 'upgrade.install'.i18n : 'upgrade.download'.i18n,
              ),
            )
          ],
        );
      } else {
        if (!showSnackbar) {
          return;
        }
        showPlatformSnackbar(
          context: context,
          title: 'upgrade.check-update'.i18n,
          content: "upgrade.no-update".i18n,
        );
      }
    } catch (e) {
      if (!showSnackbar) {
        return;
      }
      showPlatformSnackbar(
        context: context,
        title: 'upgrade.check-update'.i18n,
        content: 'upgrade.error'.i18n,
      );
    }
  }

  static Future<void> _downloadAndInstall(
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
      final tempDir = Platform.isAndroid
          ? await getTemporaryDirectory()
          : Directory.systemTemp.createTempSync('jiruhub_update_');
      final downloadDir = Platform.isAndroid
          ? Directory('${tempDir.path}/updates')
          : tempDir;
      await downloadDir.create(recursive: true);
      final downloadPath = '${downloadDir.path}/${asset['name']}';

      await dio.download(url, downloadPath);

      if (Platform.isAndroid) {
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
        return;
      }

      if (Platform.isLinux) {
        await Process.run('tar', [
          '-xzf',
          downloadPath,
          '-C',
          tempDir.path,
        ]);
      } else if (Platform.isWindows) {
        await Process.run('powershell', [
          'Expand-Archive',
          '-Path',
          downloadPath,
          '-DestinationPath',
          tempDir.path,
          '-Force',
        ]);
      }

      Get.back();
      loadingDialogVisible = false;

      await _replaceAndRestart(tempDir);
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

  static Future<void> _replaceAndRestart(Directory tempDir) async {
    final currentExe = Platform.resolvedExecutable;
    final installDir = Directory(currentExe).parent;
    final exeName = currentExe.split(Platform.pathSeparator).last;

    if (Platform.isLinux) {
      await Process.run('cp', ['-r', '${tempDir.path}/.', installDir.path]);
      Process.start(
        '${installDir.path}/$exeName',
        [],
        mode: ProcessStartMode.normal,
      );
      exit(0);
    } else if (Platform.isWindows) {
      final batchPath = '${tempDir.path}\\update.bat';
      File(batchPath).writeAsStringSync(
        '@echo off\r\n'
        'chcp 65001 >nul\r\n'
        'timeout /t 3 /nobreak >nul\r\n'
        'xcopy /y /e /q "${tempDir.path}\\*.*" "${installDir.path}\\"\r\n'
        'start "" "${installDir.path}\\$exeName"\r\n'
        'rmdir /s /q "${tempDir.path}"\r\n',
      );
      Process.start(
        batchPath,
        [],
        mode: ProcessStartMode.normal,
        runInShell: true,
      );
      exit(0);
    }
  }
}
