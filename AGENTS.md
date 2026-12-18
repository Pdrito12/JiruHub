# AGENTS.md

## What this repo is

JiruHub — a **Flutter** app (`pubspec.yaml`, package `jiruhub`, `lib/`, entry `lib/main.dart`, app class `MainApp`; NOT `MyApp`). It is a renamed fork of **Miru App**; `Miru*` leftovers persist (`MiruRequest`, `MiruLog`, `logger` name `Miru`, `==MiruExtension==`, `miru-repo.0n0.dev`, `miru-app`, `Miru-*`/`Miru-App` CI artifact names, `JiruHub-*` elsewhere). Don't "clean these up" assuming they're typos.

One repo, two products:

1. **Flutter app** at repo root. Platforms `android/`, `windows/`, `linux/`, `macos/`, `Web`(see below); no `ios`. Binary name `jiruhub` (`windows/CMakeLists.txt` `BINARY_NAME`, `jiruhub.exe`); Android label `JiruHub`. Desktop `fluent_ui`, mobile `flutter material`, `get` for state, `go_router` (`lib/router/router.dart`); `media_kit`, `flutter_js`, `desktop_multi_window`, `window_manager`.
2. **JS extension repository** (not part of the Flutter build): `extensions/*.js` (~160 Miru-style extensions) + generated `index.json`, `icons/`, served via GitHub Pages / raw GitHub. `index.json` `url` → `https://raw.githubusercontent.com/Pdrito12/JiruHub/main/extensions/<file>.js`. App default repo `SettingKey.jiruhubRepoUrl` = `https://raw.githubusercontent.com/Pdrito12/JiruHub/main` (`lib/utils/jiruhub_storage.dart`).

### `Web/` canonical, root duplicate is stray

`Web/` is a **separate React 19 + Vite + TypeScript + Tailwind v4** marketing site (package name `web`, `Web/src`, `Web/public`, `base: '/JiruHub/'`, `motion`, `lucide-react`, `react-router-dom`). GitHub Pages workflow `.github/workflows/pages.yml` uses `working-directory: Web`, Node 20, `npm ci && npm run build`, publishes `Web/dist`. **Edit `Web/`, not the root copies.**

The repo root ALSO has an **unused duplicate** of that web app: root `src/`, `public/`, `index.html`, `package.json`, `package-lock.json`, `vite.config.ts`, `tsconfig.json`, `tsconfig.app.json`, `tsconfig.node.json`, `eslint.config.js`. No CI or Flutter references it; root `src` ≠ Flutter `lib`. On case-insensitive Windows, note root `Web/` vs conventional `web/` — `Web/` is NOT a Flutter web shell and Flutter web isn't built by CI.

## Toolchain

- **Flutter stable; CI pins Flutter 3.16.8** (`.github/workflows/prbuild.yml`, `release.yml`); pubspec `environment.sdk: ">=3.0.3 <4.0.0"`. Newer local Flutter (e.g. 3.50.x) works but `flutter analyze` gets noisy (`deprecated_member_use`, `package:flutter/material.dart` deprecated, Isar `experimental_member_use`).
- `flutter pub get`. **On Windows it exits 1 unless Windows Developer Mode (symlink support) is on** ("Building with plugins requires symlink support"); `.dart_tool/package_config.json` is still written so `flutter analyze`/`flutter test` then work, but plugin symlinks in `*/flutter/ephemeral/.plugin_symlinks` can't be refreshed. CI/local-Windows builds need Developer Mode.
- `pubspec.yaml` has a **git dependency** `flutter_windows_webview` (`https://github.com/MiaoMint/flutter_windows_webview`, `ref: master`) → `flutter pub get` needs network + git.
- `.isar` **git submodule** (`gitmodules` → isar/isar) is NOT checked out and NOT needed for normal builds; only `scripts/fdroid_build_isar.sh` (F-Droid) uses it (`git submodule update --init`).
- **`flutter pub get` side effects** (also run implicitly by `flutter analyze`/`flutter test`): on newer SDKs it rewrites `pubspec.lock` ("Changed N dependencies") and appends `analyzer.exclude` to `analysis_options.yaml`; revert if unintended. Lints = `flutter_lints`, `analysis_options.yaml` minimal. No pre-commit hooks. **This checkout has no `.git`.**
- Web: `npm ci`; `npm run dev` / `build` (`tsc -b && vite build`) / `lint` / `preview`. CI Node 20. Node 24 locally. `dist/` ignored.

## Commands (Flutter app)

- `flutter pub get`
- `flutter analyze` — **currently exits non-zero**: 213 issues, exactly **1 error**; the rest are warnings/infos (generated Isar `*.g.dart`, deprecations). The only error: **`test/widget_test.dart`**. There is no `dart analyze`-only config.
- `flutter test` — **currently FAILS**: the only test, `test/widget_test.dart`, is the **unmodified stock Flutter "counter" template** referencing `MyApp`, which doesn't exist. Run `flutter test test/<file>.dart`, `flutter test --name '<name>'`. Single test today: `flutter test test/widget_test.dart` (fails until template removed/fixed). **CI does not run `flutter test` or `flutter analyze`.**
- `dart format`. 
- `flutter clean`.
- `flutter build apk --release --split-per-abi`; `flutter build windows --release`; `flutter build linux --release`. Linux build needs `ninja-build build-essential libgtk-3-dev libmpv-dev mpv`; Windows needs VS C++ tools; `flutter build windows`/`linux` only on matching OS. `flutter run`. 
- App args: `-version`/`--version` prints `JiruHub vX` and exits; `multi_window <windowId> <json>` opens secondary window (extension debug).

### Code generation (committed output, do not hand-edit)

`dart run build_runner build --delete-conflicting-outputs` (pkg `build_runner` + `json_serializable` + `isar_generator`). Regenerates **committed `lib/models/*.g.dart`**; `part 'x.g.dart'` + `@JsonSerializable` / `@collection`. Verified reproducible (identical output). Re-run after editing models. Output emits `@Index`, `Isar`, `Schema` etc. Non-fatal warnings about `analyzer` version / `json_annotation` constraint. `lib/models/index.dart` re-exports models. 

## CI (`.github/workflows/`)

- **`prbuild.yml`** (PR→main/dev, push→dev): Android APK `--split-per-abi`, Windows, Linux; `flutter pub get` + build; keystore secrets `KEYSTORE`,`KEYSTORE_PASSWORD`,`KEY_ALIAS`,`KEY_PASSWORD`. **No test/lint/analyze/Web.**
- **`release.yml`** (tag `v*`): changelog (`changelogithub`, `main`), Android/Linux/Windows; Windows **Inno Setup 6** `inno_setup.iss` (`/DMyAppVersion=`, `MyAppExeName JiruHub.exe`, case-insensitive on Win FS; real binary `jiruhub.exe`), output `Output/`, `temp/`, `Miru-*` names (leftover). **Release process is documented in `guia-para-crear-los-ejecutables.txt` — a Spanish instruction file explicitly for AI agents; read it before building executables** (ask version; bump `pubspec.yaml version`; `flutter build linux/windows --release`; `build/linux/x64/release/bundle`, `build/windows/x64/runner/Release`; tar.gz/AppImage/Inno; `icons/app.png`; `windows/runner/resources/app_icon.ico`; `ejecutables/`; SHA256; OS-specific builds; **Linux↔Windows can't cross-build**). 
- **`pages.yml`**: Web Pages above.
- `jiru-install/` (`install.sh`,`install.ps1`,`online_install.ps1`,`PKGBUILD`,`README.md`) installs release assets; `metadata/` F-Droid (en-US,zh-CN); `scripts/fdroid_build_isar.sh`. `.github/ISSUE_TEMPLATE`. 
- No formatter/linter/codegen in CI.

## Extension system (`lib/data/services/extension_service.dart`, `lib/utils/extension.dart`, `extension_jscore_plugin.dart`, `lib/views/widgets/extension/extension_card.dart`, `lib/models/extension.dart`)

- Each `extensions/*.js` = one extension. Metadata header block `==JiruHubExtension==`...`==/JiruHubExtension==` OR `==MiruExtension==`...`==/MiruExtension==` OR just `@package`; parsed with regex `@(\w+)\s+(.*)`. Fields: `@package`,`@name`,`@version`,`@author`,`@lang`,`@license`,`@icon`,`@type`,`@webSite`,`@description`,`@nsfw`. Shipped ~161 use `==JiruHubExtension==`, ~4 `==MiruExtension==`. **`@type` ∈ `ExtensionType { manga, bangumi, fikushon }`**; unknown→`bangumi`. `ExtensionWatchBangumiType { hls, mp4, torrent }`. `@nsfw` bool; repo `index.json` `nsfw` may be string `"false"` (repo page reads raw maps, `Extension.fromJson` needs bool for parsed headers). `scripts/sync_extensions.sh` renames `==MiruExtension==`→`==JiruHubExtension==`; `extensions/*.js` are source, `index.json` generated. Missing header is auto-injected on install.
- JS runtime **`flutter_js` + `JsBridge`**: `var window = global = globalThis`, `DART_BRIDGE_MESSAGE_NAME`, CryptoJS/`jsencrypt`/md5 bundled (`assets/js/*.min.js`); per-platform `QuickJsRuntime2` (Android/Windows, 1MB stack Android) vs `JavascriptCoreRuntime` (macOS/other; **Linux JSCore→QuickJS fallback** if `libjavascriptcoregtk-4.0.so.18` missing). Class name = `package` minus dots; non-alphanumeric → `<name>Renamed`; instantiate `<ClassName>Instance`. 
- **Required extension fns: `latest(page)`, `search(kw, page, filter)`, `detail(url)`, `watch(url)`** (defaults throw `not implement ...`); results `ExtensionListItem`/`ExtensionDetail`/`ExtensionBangumiWatch`/`ExtensionMangaWatch`/`ExtensionFikushonWatch`. Injected JS: base `Extension` + `<ClassName>Instance`, `fetch`, `DartBridge`, `Element`, `XPathNode`, `querySelector(All)`, `queryXPath`, `getAttributeText`, `removeSelector`, `request` (`Miru-Url` header default `webSite`), `registerSetting`/`getSetting`/`cleanSettings`, `setCookie`/`getCookie`/`loadCookieFile`, `stringify`, `console.log`, bundled CryptoJS/jsencrypt/md5.
- Runtime copy installed at `<appDocs>/jiruhub/extensions/<package>.js`; **app watches `extensions/` and auto-reloads `.js` create/modify/delete**. `ExtensionUtils`, `ExtensionService`. `example: @package com.example → class comexample`. 
- Repo fetch fallback `<jiruhubRepoUrl>/repo/<package>.js`; `dio` (`MiruRequest`) + persistent `PersistCookieJar` (`<appDocs>/jiruhub/.cookies`) + SOCKS proxy (`SocksProxy`, `SettingKey.proxy/proxyType`, `DIRECT`).
- `scripts/sync_extensions.sh`: bash, hardcoded `/home/jeph`, `python3`, downloads ~all from `miru-repo.0n0.dev`, **`git commit` + `git push origin main`** — NOT safe to run blindly. Root `fix_netu_alts.js` is an ad-hoc one-off patcher with hardcoded `/home/jeph` paths (and `require` in an ESM package). 

## Storage / platform wiring (`lib/utils/jiruhub_storage.dart`, `jiruhub_directory.dart`, `request.dart`, `log.dart`, `i18n.dart`, `application.dart`, `lib/main.dart`)

- `JiruHubDirectory`: app-documents `.../jiruhub`, cache `.../jiruhub`; creates `extensions/`. 
- **Two stores**: **Hive** `settings` box + **Isar** DB (`default.isar`, `JiruHubStorage.database`); `SettingKey`; `_lastDatabaseVersion=2`, `migrateV1ToV2`; schemas `Favorite, History, ExtensionSetting, MangaSetting, JiruHubDetail, TMDB`. 
- Logs `MiruLog` `jiruhub.log`, release-only file if `SaveLog`, 10MB reset; `logger`. 
- **i18n `flutter_i18n`**: `assets/i18n/<locale>.json` (en,es,...), fallback `en`, forced locale `Language`, `'key'.i18n`, basePath `assets/i18n`; keys in `assets/i18n/en.json`. `I18nString`. 
- `ApplicationUtils`, `MiruRequest`; `PackageInfo`; update check `api.github.com/repos/Pdrito12/JiruHub/releases/latest`, `packageInfo.version` vs `tag_name` minus `v`, `windows.zip`/`linux.tar.gz`. `MainApp` init order + `runZonedGuarded`. 
- Assets `assets/i18n/`, `assets/icon/*`, `assets/js/`, `assets/fonts/`, `icons/` (repo icons, `icons/app.png`); `extensions/` NOT a Flutter asset; `uses-material-design`. 

## Gotchas

- **`test/widget_test.dart` is the stock Flutter counter test and doesn't compile** (`MyApp`); `flutter test`/`flutter analyze` fail because of it even though app code is fine. App class is `MainApp`; entry `lib/main.dart` `main()`. 
- **`flutter analyze` isn't clean on newer Flutter** (213 issues on 3.50.x, mostly deprecations + generated-code warnings); don't add suppressions assuming CI gate (CI doesn't run it). 
- **Generated `lib/models/*.g.dart` is committed**; regenerate, don't hand-edit; `flutter pub get`/build_runner need `.dart_tool`. 
- **Windows Developer Mode required** for `flutter pub get`; `flutter pub get` can mutate `pubspec.lock` + `analysis_options.yaml`. 
- **Mojibake**: many Dart files (`lib/utils/extension.dart`, `lib/models/*`, `lib/data/services/extension_service.dart`, `extension.dart`, `jiruhub_storage.dart`, `log.dart`, `i18n.dart`), `index.json`, `extensions/*.js`, `jiru-install/*`, `guia-para-crear-los-ejecutables.txt`, Spanish `README` contain corrupted UTF-8 (CJK/Chinese comments turned `?`/`�`). Compiler-ignored in comments/strings-not-read, but files aren't clean UTF-8; don't mass-rewrite. 
- **Fork naming**: `Miru*`, `miru`, `Miru-*`, `miru-app`, `miru-repo`, `==MiruExtension==`, `Miru-App`, `Miru-<tag>-*.zip`, logger `Miru`. 
- `README.md`: title "JiruHub Extensions Repository", structure section describes only the extension-repo layout (not `lib/`, `Web/`, platforms); references **`README-ES.md` which doesn't exist**; doesn't list `@type` values (actual `manga/bangumi/fikushon`); Spanish prose has mojibake. Prefer code/config over README. 
- Release artifacts in CI partly `Miru-*`, app title `JiruHub`, `pubspec version 0.1.3+1`, `inno_setup.iss` version `0.1.3`. 
- `extensions/` count ~160; `index.json` ~161. `error/` screenshots. `.flutter-plugins*` generated. `.metadata`. `jiruhub.iml`, `.idea/`. `.github`. `.gitmodules`. 
- **No `opencode.json`, no existing `AGENTS.md`/`CLAUDE.md`/`.cursorrules`**; no CI formatting; no test suite beyond broken template. 

## Existing instruction sources

- `guia-para-crear-los-ejecutables.txt` — Spanish, for AI, release/executable build guide (read before building releases). 
- `README.md`, `jiru-install/README.md`. 
- `.github/workflows/*` — authoritative CI commands. `pubspec.yaml`, `package.json`, `vite.config.ts`, `analysis_options.yaml`, `inno_setup.iss`, `scripts/*`. 
- This file is the only `AGENTS.md`. 
