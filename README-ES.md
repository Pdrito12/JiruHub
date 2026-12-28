<p align="center">
  <a href="#jiruhub"><img src="./assets/icon/logo.png" width="150" alt="JiruHub"/></a>
</p>

<div align="center">

# JiruHub

### Tu puerta de entrada al anime, manga y películas en español

Aplicación multiplataforma basada en **Miru App**, optimizada para la comunidad hispanohablante mediante un sistema de extensiones en JavaScript.

**🇪🇸 Español** | [🇺🇸 English](./README-EN.md)

<br>

[![Repositorio](https://img.shields.io/badge/Repositorio-JiruHub-5865F2?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Pdrito12/JiruHub)
[![Extensiones](https://img.shields.io/badge/Extensiones-165-23A55A?style=for-the-badge&logo=javascript&logoColor=white)](./index.json)
[![Español](https://img.shields.io/badge/Contenido-Espa%C3%B1ol-F5C518?style=for-the-badge)](./index.json)
[![Licencia](https://img.shields.io/github/license/Pdrito12/JiruHub?style=for-the-badge)](LICENSE)
[![Stars](https://img.shields.io/github/stars/Pdrito12/JiruHub?style=for-the-badge)](https://github.com/Pdrito12/JiruHub/stargazers)
[![Android APK](https://img.shields.io/badge/Android-APK-3DDC84?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest)
[![Issues](https://img.shields.io/github/issues/Pdrito12/JiruHub?style=for-the-badge)](https://github.com/Pdrito12/JiruHub/issues)

</div>

<br>

<p align="center">
  <img src="./assets/images/jirufondo.webp" width="100%" alt="Arte de JiruHub"/>
</p>

---

## ✨ Vista previa

<p align="center">
  <img src="./assets/screenshot/JiruHub_imagenes_unidas.jpg" width="100%" alt="Capturas de JiruHub"/>
</p>

---

## 🚀 ¿Qué es JiruHub?

JiruHub es una versión personalizada de **Miru App**, pensada para ofrecer una experiencia limpia, rápida y enfocada en contenido en español. Todas las fuentes se instalan como **extensiones independientes**, descargables y actualizables desde la propia aplicación.

| 💎 Característica | Detalle |
|---|---|
| 📺 Anime y más | Catálogo de anime, manga y películas/series desde una sola app |
| 🧩 Extensiones | **165 fuentes** en el repositorio (`bangumi`, `manga`, `fikushon`) |
| 🇪🇸 En español | Fuentes latinas y españolizadas listas para usar |
| ⬆️ Actualizables | Actualiza cada extensión desde **Extensiones → Repositorio** |
| ⚡ Reproducción fluida | Carga optimizada de episodios y cambio rápido de servidores |
| 🛠️ Abierta | Escribe tus propias extensiones en JavaScript |

---

## 📦 Cómo agregar este repositorio

1. Abre **JiruHub**
2. Ve a **Ajustes → Extensiones → Repositorios**
3. Pulsa el botón **＋**
4. Pega esta URL:

```txt
https://raw.githubusercontent.com/Pdrito12/JiruHub/main/index.json
```

5. Pulsa **Recargar**
6. Descarga las extensiones que quieras usar desde **Extensiones → Repositorio** 🎉

> Las extensiones se descargan antes de utilizarse; cuando publicamos una mejora, la app te permite actualizarla con un toque sin reinstalar nada.

---

## 🇪🇸 Extensiones destacadas en español

| Extensión | Tipo | Versión | Sitio |
|---|---|---|---|
| **TioAnime** | `bangumi` | v0.2.3 | https://tioanime.com |
| **MonosChinos** | `bangumi` | v0.4.5 | https://monoschinos.st |
| **Anime Premium** | `bangumi` | v0.3.0 | https://animeav1.com |
| **JiruPlus** | `bangumi` | v0.1.10 | — |
| **ZonaTMO** | `manga` | v0.1.3 | https://zonatmo.org |
| **JiruHub Latino** | `bangumi` | v0.3.5 | — |

---

## 📲 Descargar para teléfono (Android)

Descarga el APK y ábrelo en tu teléfono (permite «Instalar aplicaciones desconocidas» si Android lo pide):

<div align="center">

[![Descargar APK arm64-v8a](https://img.shields.io/badge/Descargar-APK%20arm64--v8a%20(64%20bits)-23A55A?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-arm64-v8a.apk)
[![Descargar APK armeabi-v7a](https://img.shields.io/badge/APK-armeabi--v7a%20(32%20bits)-0078D6?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-armeabi-v7a.apk)
[![Descargar APK x86_64](https://img.shields.io/badge/APK-x86__64%20(emulador)-FF9500?style=for-the-badge&logo=android&logoColor=white)](https://github.com/Pdrito12/JiruHub/releases/latest/download/JiruHub-x86_64.apk)

</div>

> La mayoría de los teléfonos modernos usan **arm64-v8a**. Si no sabes cuál elegir, descarga ese. Después de instalar, abre **Ajustes → Extensiones → Repositorios** y agrega `https://raw.githubusercontent.com/Pdrito12/JiruHub/main/index.json`.
>
> **Primera actualización con firma estable:** desde v0.1.6, las nuevas versiones se pueden instalar encima. Para pasar desde v0.1.4 o v0.1.5 puede ser necesario desinstalar una vez; eso borra los datos locales de la app.

---

## 💻 Instalador

### Windows (PowerShell)

<img src="https://img.shields.io/badge/Windows-Supported-0078D6?style=for-the-badge&logo=windows&logoColor=white">

```powershell
irm https://raw.githubusercontent.com/Pdrito12/JiruHub/main/jiru-install/install.ps1 | iex
```

### Linux

<img src="https://img.shields.io/badge/Linux-Supported-2ea043?style=for-the-badge&logo=linux&logoColor=white">

```bash
curl -fsSL https://raw.githubusercontent.com/Pdrito12/JiruHub/main/jiru-install/install.sh | bash
```

<details>
<summary>Assets esperados en GitHub Releases</summary>

| Plataforma | Asset |
|---|---|
| Linux x64 | `JiruHub-<tag>-linux-x64.tar.gz` o `JiruHub-<tag>-linux.tar.gz` |
| Linux arm64 | `JiruHub-<tag>-linux-arm64.tar.gz` |
| Windows x64 | `JiruHub-<tag>-windows-x64.zip` o `JiruHub-<tag>-windows.zip` |

</details>

---

## 🧩 Desarrollo de extensiones

Cada archivo `.js` en [`extensions/`](./extensions) es una extensión independiente y se lista en [`index.json`](./index.json).

```js
// ==MiruExtension==
// @name         Mi Extensión
// @version      v0.1.0
// @author       TuNombre
// @lang         es
// @license      MIT
// @package      miextension
// @type         bangumi
// @webSite      https://ejemplo.com
// @nsfw         false
// ==/MiruExtension==

export default class extends Extension {
  async latest(page) { /* últimos estrenos */ }
  async search(kw, page, filter) { /* búsqueda */ }
  async detail(url) { /* título, portada, sinopsis y episodios */ }
  async watch(url) { /* enlaces de reproducción */ }
}
```

| Función | Descripción |
|---|---|
| `latest(page)` | Obtiene los últimos contenidos agregados |
| `search(kw, page, filter)` | Busca por palabra clave y filtros |
| `detail(url)` | Devuelve título, portada, descripción y episodios |
| `watch(url)` | Devuelve los enlaces de reproducción válidos |

> El motor es **QuickJS**: evita APIs no disponibles como `new URL()` y usa `this.request(url, { headers: { "Miru-Url": ... } })`.

---

## 📁 Estructura del proyecto

```txt
JiruHub/
├── index.json                 # Catálogo de extensiones y versiones
├── README.md                  # Documentación (Español)
├── README-EN.md               # Documentación (English)
├── extensions/                # Scripts .js de extensiones
├── assets/
│   ├── icon/logo.png          # Logo de JiruHub
│   ├── images/jirufondo.webp  # Arte de fondo
│   └── screenshot/            # Capturas de la aplicación
├── icons/                     # Iconos de fuentes y app
├── jiru-install/              # Instaladores Windows / Linux
└── .github/workflows/         # CI y publicación
```

---

## 📜 Licencia

Este proyecto está bajo la licencia [**AGPL-3.0**](LICENSE).

---

## 🌐 Comunidad

- 🐛 [Reportar un problema](https://github.com/Pdrito12/JiruHub/issues)
- ⭐ [Dar una estrella al proyecto](https://github.com/Pdrito12/JiruHub/stargazers)

---

<div align="center">

### ❤️ Hecho con amor para la comunidad hispanohablante

**JiruHub — Anime, manga y películas en español, en un solo lugar**

</div>
