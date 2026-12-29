<p align="center">
  <a href="#jiruhub"><img src="./assets/icon/logo.png" width="150" alt="JiruHub"/></a>
</p>

<div align="center">

# JiruHub

### Your gateway to anime, manga and movies in Spanish

Cross-platform app based on **Miru App**, built for the Spanish-speaking community with a flexible JavaScript extension system.

[Español](./README.md) | **🇺🇸 English**

<br>

[![Repository](https://img.shields.io/badge/Repository-JiruHub-5865F2?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Pdrito12/JiruHub)
[![Extensions](https://img.shields.io/badge/Extensions-165-23A55A?style=for-the-badge&logo=javascript&logoColor=white)](./index.json)
[![Spanish](https://img.shields.io/badge/Content-Spanish-F5C518?style=for-the-badge)](./index.json)
[![License](https://img.shields.io/github/license/Pdrito12/JiruHub?style=for-the-badge)](LICENSE)
[![Stars](https://img.shields.io/github/stars/Pdrito12/JiruHub?style=for-the-badge)](https://github.com/Pdrito12/JiruHub/stargazers)
[![Android APK](https://img.shields.io/badge/Android-APK-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest)
[![PC Windows and Linux](https://img.shields.io/badge/PC-Windows%20%7C%20Linux-0078D6?style=for-the-badge&logo=windows&logoColor=white)](#-download-for-pc-windows-and-linux)
[![Issues](https://img.shields.io/github/issues/Pdrito12/JiruHub?style=for-the-badge)](https://github.com/Pdrito12/JiruHub/issues)

</div>

<br>

<p align="center">
  <img src="./assets/images/jirufondo.webp" width="100%" alt="JiruHub artwork"/>
</p>

---

## ✨ Preview

<p align="center">
  <img src="./assets/screenshot/JiruHub_imagenes_unidas.jpg" width="100%" alt="JiruHub screenshots"/>
</p>

---

## 🚀 What is JiruHub?

JiruHub is a customized version of **Miru App** designed to deliver a clean, fast experience focused on Spanish-language content. Every source is installed as an **independent extension** that can be downloaded and updated right inside the app.

| 💎 Feature | Details |
|---|---|
| 📺 Anime & more | Anime, manga, movies and series in one app |
| 🧩 Extensions | **165 sources** in the repository (`bangumi`, `manga`, `fikushon`) |
| 🇪🇸 Spanish | Latin and Spanish-localized sources ready to use |
| ⬆️ Updatable | Update any extension from **Extensions → Repository** |
| ⚡ Smooth playback | Optimized episode loading and fast server switching |
| 🛠️ Open | Write your own extensions in JavaScript |

---

## 📦 Add this repository

1. Open **JiruHub**
2. Go to **Settings → Extensions → Repositories**
3. Tap the **＋** button
4. Paste this URL:

```txt
https://raw.githubusercontent.com/Pdrito12/JiruHub/main/index.json
```

5. Tap **Reload**
6. Download the extensions you want from **Extensions → Repository** 🎉

> Extensions are downloaded before use; whenever a new version is published, you can update it in one tap without reinstalling.

---

## 🇪🇸 Featured Spanish extensions

| Extension | Type | Version | Site |
|---|---|---|---|
| **TioAnime** | `bangumi` | v0.2.4 | https://tioanime.com |
| **MonosChinos** | `bangumi` | v0.4.6 | https://monoschinos.st |
| **Anime Premium** | `bangumi` | v0.3.1 | https://animeav1.com |
| **JiruPlus** | `bangumi` | v0.1.10 | — |
| **ZonaTMO** | `manga` | v0.1.3 | https://zonatmo.org |
| **JiruHub Latino** | `bangumi` | v0.3.6 | — |

---

## 📲 Download for phone (Android)

Download the APK and open it on your phone (allow "Install unknown apps" if Android asks):

<div align="center">

[![Download APK arm64-v8a](https://img.shields.io/badge/Download-APK%20arm64--v8a%20(64--bit)-23A55A?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-arm64-v8a.apk)
[![Download APK armeabi-v7a](https://img.shields.io/badge/APK-armeabi--v7a%20(32--bit)-0078D6?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-armeabi-v7a.apk)
[![Download APK x86_64](https://img.shields.io/badge/APK-x86__64%20(emulator)-FF9500?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-x86_64.apk)

</div>

> Most modern phones use **arm64-v8a**; pick that one if unsure. After installing, open **Settings → Extensions → Repositories** and add `https://raw.githubusercontent.com/Pdrito12/JiruHub/main/index.json`.
>
> **First update with a stable signing key:** from v0.1.6 onward, new versions can install over the existing app. Moving from v0.1.4 or v0.1.5 may require one uninstall, which erases local app data.

---

## 💻 Download for PC (Windows and Linux)

Download the package for your system from the latest GitHub Release:

<div align="center">

[![Download Windows x64](https://img.shields.io/badge/Download-Windows%20(x64)-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-windows-x64.zip)
[![Download Linux x64](https://img.shields.io/badge/Download-Linux%20(x64)-FCC624?style=for-the-badge&logo=linux&logoColor=black)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-linux-x64.tar.gz)
[![Automatic installer](https://img.shields.io/badge/Installer-Windows%20%7C%20Linux-23A55A?style=for-the-badge&logo=github&logoColor=white)](#-automatic-installer-windows-and-linux)

</div>

### Windows

1. Download `JiruHub-windows-x64.zip`, extract it and run `jiruhub.exe`.
2. Or use the automatic installer from PowerShell:

```powershell
irm https://raw.githubusercontent.com/Pdrito12/JiruHub/main/jiru-install/install.ps1 | iex
```

### Linux

1. Download `JiruHub-linux-x64.tar.gz`, extract it and run `./jiruhub` (requires `gtk3` and `mpv`).
2. Or use the automatic installer from a terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/Pdrito12/JiruHub/main/jiru-install/install.sh | bash
```

### Automatic installer (Windows and Linux)

The installer looks for the latest GitHub Release, which includes the **Android, Windows and Linux** packages, and lets you install, update or uninstall JiruHub.

<details>
<summary>Files published in each Release</summary>

| Platform | File |
|---|---|
| Android arm64 | `JiruHub-arm64-v8a.apk` |
| Android 32-bit | `JiruHub-armeabi-v7a.apk` |
| Android x86_64 | `JiruHub-x86_64.apk` |
| Windows x64 | `JiruHub-windows-x64.zip` |
| Linux x64 | `JiruHub-linux-x64.tar.gz` |

</details>

---

## 🧩 Extension development

Each `.js` file in [`extensions/`](./extensions) is an independent extension listed in [`index.json`](./index.json).

```js
// ==MiruExtension==
// @name         My Extension
// @version      v0.1.0
// @author       YourName
// @lang         es
// @license      MIT
// @package      myextension
// @type         bangumi
// @webSite      https://example.com
// @nsfw         false
// ==/MiruExtension==

export default class extends Extension {
  async latest(page) { /* latest releases */ }
  async search(kw, page, filter) { /* search */ }
  async detail(url) { /* title, cover, description and episodes */ }
  async watch(url) { /* playable stream links */ }
}
```

| Function | Description |
|---|---|
| `latest(page)` | Returns the latest added content |
| `search(kw, page, filter)` | Searches by keyword and filters |
| `detail(url)` | Returns title, cover, description and episodes |
| `watch(url)` | Returns valid playback links |

> The runtime is **QuickJS**: avoid APIs such as `new URL()` and use `this.request(url, { headers: { "Miru-Url": ... } })`.

---

## 📁 Project structure

```txt
JiruHub/
├── index.json                 # Extension catalog and versions
├── README.md                  # Documentation (Español)
├── README-EN.md               # Documentation (English)
├── extensions/                # Extension .js scripts
├── assets/
│   ├── icon/logo.png          # JiruHub logo
│   ├── images/jirufondo.webp  # Background artwork
│   └── screenshot/            # App screenshots
├── icons/                     # App and source icons
├── jiru-install/              # Windows / Linux installers
└── .github/workflows/         # CI and publishing
```

---

## 📜 License

Licensed under [**AGPL-3.0**](LICENSE).

---

## 🌐 Community

- 🐛 [Report an issue](https://github.com/Pdrito12/JiruHub/issues)
- ⭐ [Star the project](https://github.com/Pdrito12/JiruHub/stargazers)

---

<div align="center">

### ❤️ Made with love for the Spanish-speaking community

**JiruHub — Anime, manga and movies in Spanish, all in one place**

</div>
