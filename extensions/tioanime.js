// ==JiruHubExtension==
// @name         TioAnime
// @version      v0.2.4
// @author       JiruHub
// @lang         es
// @license      MIT
// @icon         https://tioanime.com/favicon.ico
// @package      tioanime
// @type         bangumi
// @webSite      https://tioanime.com
// @description  Anime en español Latino vía TioAnime (scraping directo)
// ==/JiruHubExtension==

const UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36";

// Prioriza reproductores que suelen entregar el enlace en una sola petición;
// deja los que requieren redirecciones encadenadas para después.
const PRIORITY = [
  /mp4upload/i,
  /yourupload/i,
  /ok\.?ru/i,
  /filemoon|filemoon\.sx/i,
  /streamtape/i,
  /voe/i,
  /dood/i,
  /mixdrop/i,
  /hqq|netu/i,
  /mega/i,
];

const VOE_RE =
  /(voe\.sx|v-?o-?e\.|voe-video|brittanytotalunder|johnfullwonder|charlestoughrace|derricknationtop|timmaybealready|richardquestionbuilding|nicolehappyoutside|rebeccapracticeloss|jenniferperformer|reitshof|ashleyhardat)/i;
// Dominio activo actual + canonical. El dominio real se descubre además
// dinámicamente desde el redirect JS de voe.sx (los espejos viejos ahora
// solo generan bucles de redirect / No encontrado).
const VOE_MIRRORS = [
  "brittanytotalunder.com",
  "voe.sx",
];

export default class extends Extension {
  async load() {
    this.registerSetting({
      title: "Dominio de TioAnime",
      key: "tioanime",
      type: "input",
      description: "Dominio base del sitio (cámbialo si cambian de dominio)",
      defaultValue: "https://tioanime.com",
    });
  }

  async createFilter() {
    return {};
  }

  // ---------- utilidades ----------

  async _base() {
    let b = await this.getSetting("tioanime");
    b = String(b || "").trim();
    if (!b) b = "https://tioanime.com";
    if (!/^https?:\/\//i.test(b)) b = "https://" + b;
    return b.replace(/\/+$/, "");
  }

  _abs(url, base) {
    const u = String(url || "").trim();
    if (!u) return "";
    if (/^https?:\/\//i.test(u)) return u;
    if (u.startsWith("//")) return "https:" + u;
    if (u.startsWith("/")) return base + u;
    return base + "/" + u;
  }

  async _get(url, referer) {
    const headers = {
      "Miru-Url": url,
      "User-Agent": UA,
      "Accept":
        "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,*/*;q=0.8",
      "Accept-Language": "es-ES,es;q=0.9,en;q=0.8",
    };
    if (referer) headers["Referer"] = referer;
    try {
      return await this.request("", {
        headers,
        connectTimeoutMs: 4000,
        receiveTimeoutMs: 7000,
        sendTimeoutMs: 4000,
      });
    } catch (_) {
      return "";
    }
  }

  // QuickJS no implementa new URL(): usar regex para funcionar en la app.
  _refererFor(url) {
    const m = String(url || "").match(/^(https?:\/\/[^/]+)/i);
    if (!m) return "https://tioanime.com/";
    const origin = m[1];
    if (/^https?:\/\/[^/]*mega\.nz$/i.test(origin)) return "https://mega.nz/";
    return origin + "/";
  }

  _err(tag, extra) {
    return { type: "hls", url: "error://" + tag, headers: extra || {} };
  }

  // ---------- listados ----------

  async latest(page) {
    const base = await this._base();
    const p = Number(page) > 0 ? Number(page) : 1;
    const html = await this._get(base + "/directorio?p=" + p, base + "/directorio");
    return this._parseList(html, base);
  }

  async search(kw, page) {
    const base = await this._base();
    const p = Number(page) > 0 ? Number(page) : 1;
    const q = encodeURIComponent(String(kw || "").trim());
    const html = await this._get(
      base + "/directorio?q=" + q + "&p=" + p,
      base + "/directorio"
    );
    return this._parseList(html, base);
  }

  async trending(page) {
    return this.latest(page);
  }

  _parseList(html, base) {
    const out = [];
    if (!html || typeof html !== "string") return out;
    const seen = new Set();
    const blocks =
      html.match(/<article[^>]*class="[^"]*anime[^"]*"[^>]*>[\s\S]*?<\/article>/gi) || [];
    for (const block of blocks) {
      const href =
        (block.match(/href="([^"]*\/anime\/[^"]+)"/i) || [])[1] ||
        (block.match(/href="([^"]+)"/i) || [])[1];
      const url = this._abs(href, base);
      if (!url || !/\/anime\//i.test(url) || seen.has(url)) continue;
      seen.add(url);

      const titleRaw =
        (block.match(/<h3[^>]*>([\s\S]*?)<\/h3>/i) || [])[1] ||
        (block.match(/<a[^>]*title="([^"]+)"/i) || [])[1] ||
        "";
      const title = this._clean(titleRaw);
      if (!title) continue;

      const coverRaw =
        (block.match(/<img[^>]+src="([^"]+)"/i) || [])[1] ||
        (block.match(/<img[^>]+data-src="([^"]+)"/i) || [])[1] ||
        "";
      const cover = this._abs(coverRaw, base);

      const eps = (block.match(/<span[^>]*class="[^"]*episodes[^"]*"[^>]*>([\s\S]*?)<\/span>/i) || [])[1];
      const type = (block.match(/<span[^>]*class="[^"]*type[^"]*"[^>]*>([\s\S]*?)<\/span>/i) || [])[1];

      out.push({
        title,
        url,
        cover,
        update: eps ? this._clean(eps) : (type ? this._clean(type) : ""),
      });
    }
    return out;
  }

  _clean(s) {
    return String(s || "")
      .replace(/<[^>]*>/g, " ")
      .replace(/&amp;/g, "&")
      .replace(/&quot;/g, '"')
      .replace(/&#39;/g, "'")
      .replace(/&nbsp;/g, " ")
      .replace(/\s+/g, " ")
      .trim();
  }

  // ---------- detalle ----------

  async detail(url) {
    const base = await this._base();
    const pageUrl = this._abs(url, base);
    const html = await this._get(pageUrl, base + "/directorio");
    if (!html || typeof html !== "string") {
      return { title: "", url: pageUrl, episodes: [] };
    }

    const titleRaw =
      (html.match(/<h1[^>]*class="[^"]*title[^"]*"[^>]*>([\s\S]*?)<\/h1>/i) || [])[1] ||
      (html.match(/<meta[^>]+property="og:title"[^>]+content="([^"]+)"/i) || [])[1] ||
      (html.match(/<title[^>]*>([\s\S]*?)<\/title>/i) || [])[1] ||
      "";
    const title = this._clean(titleRaw).replace(/\s*-\s*TioAnime\s*$/i, "");

    const coverRaw =
      (html.match(/<meta[^>]+property="og:image"[^>]+content="([^"]+)"/i) || [])[1] ||
      (html.match(/<img[^>]+class="[^"]*thumb[^"]*"[^>]+src="([^"]+)"/i) || [])[1] ||
      "";
    const cover = this._abs(coverRaw, base);

    const descRaw =
      (html.match(/<p[^>]*class="[^"]*sinopsis[^"]*"[^>]*>([\s\S]*?)<\/p>/i) || [])[1] || "";
    const description = this._clean(descRaw);

    const statusRaw =
      (html.match(/<span[^>]*class="[^"]*status[^"]*"[^>]*>([\s\S]*?)<\/span>/i) || [])[1] || "";
    const status = this._clean(statusRaw);

    const genres = [];
    const genreRe = /<a[^>]+href="[^"]*\/genero\/[^"]*"[^>]*>([\s\S]*?)<\/a>/gi;
    let gm;
    while ((gm = genreRe.exec(html)) !== null) {
      const g = this._clean(gm[1]);
      if (g && !genres.includes(g)) genres.push(g);
    }

    // Episodios: cualquier enlace /ver/ del documento.
    const episodes = [];
    const seen = new Set();
    const linkRe = /<a[^>]+href="([^"]*\/ver\/[^"]+)"[^>]*>([\s\S]*?)<\/a>/gi;
    let m;
    while ((m = linkRe.exec(html)) !== null) {
      const epUrl = this._abs(m[1], base);
      if (!epUrl || seen.has(epUrl)) continue;
      seen.add(epUrl);
      const num = Number((epUrl.match(/-(\d+)(?:[\/?#]|$)/) || [])[1] || 0);
      const label = this._clean(m[2]) || (num ? "Episodio " + num : "Episodio");
      episodes.push({ number: num, title: label, url: epUrl });
    }

    // Respaldo: var anime_info + var episodes del propio HTML.
    if (!episodes.length) {
      const slug = (html.match(/var\s+anime_info\s*=\s*\[[^\]]*?,\s*"([^"]+)"/i) || [])[1];
      const arrRaw = (html.match(/var\s+episodes\s*=\s*(\[[^\]]*\])/i) || [])[1];
      if (slug && arrRaw) {
        try {
          const nums = JSON.parse(arrRaw);
          if (Array.isArray(nums)) {
            for (const n of nums) {
              const epUrl = base + "/ver/" + slug + "-" + n;
              if (seen.has(epUrl)) continue;
              seen.add(epUrl);
              episodes.push({ number: Number(n) || 0, title: "Episodio " + n, url: epUrl });
            }
          }
        } catch (_) {}
      }
    }

    episodes.sort((a, b) => a.number - b.number);

    const epGroup = {
      title: "Episodios",
      urls: episodes.map((ep) => ({ name: ep.title, url: ep.url })),
    };

    return { title, cover, desc: description, status, genres, url: pageUrl, episodes: [epGroup] };
  }

  // ---------- reproducción ----------

  async watch(url) {
    const base = await this._base();
    const pageUrl = this._abs(url, base);
    const html = await this._get(pageUrl, base + "/directorio");
    if (!html || typeof html !== "string") return this._err("watch-page");

    const servers = this._parseServers(html);
    if (!servers.length) return this._err("no-servers");

    const embedUrls = {};
    const referers = {};
    for (const s of servers) {
      if (!s.name || !s.url) continue;
      if (embedUrls[s.name]) continue;
      embedUrls[s.name] = s.url;
      referers[s.name] = this._refererFor(s.url);
    }

    const names = this._orderNames(Object.keys(embedUrls));
    const baseHeaders = {
      "X-Servers": JSON.stringify(embedUrls),
      "X-Server-Referers": JSON.stringify(referers),
    };

    for (const name of names) {
      const embedUrl = embedUrls[name];
      if (!embedUrl) continue;
      let result = null;
      try {
        result = await this._extract(name, embedUrl);
      } catch (_) {
        result = null;
      }
      if (result && result.url && !String(result.url).startsWith("error://")) {
        const rh = result.headers || {};
        const referer =
          rh["Referer"] || rh["referer"] || referers[name] || this._refererFor(embedUrl);
        return {
          type: result.type || "hls",
          url: result.url,
          headers: {
            ...rh,
            "Referer": referer,
            "X-Primary-Server": name,
            ...baseHeaders,
          },
        };
      }
    }

    // Nada extraíble: devolvemos la lista para que se elija a mano.
    return {
      type: "hls",
      url: "error://no-playable-server",
      headers: { ...baseHeaders, "X-Primary-Server": names[0] || "" },
    };
  }

  _orderNames(names) {
    const used = new Set();
    const ordered = [];
    for (const re of PRIORITY) {
      for (const n of names) {
        if (used.has(n)) continue;
        if (re.test(n) || re.test(this._hostOf(n))) {
          used.add(n);
          ordered.push(n);
        }
      }
    }
    for (const n of names) if (!used.has(n)) ordered.push(n);
    return ordered;
  }

  _hostOf(name) {
    return String(name || "");
  }

  _parseServers(html) {
    const out = [];
    const arr = (html.match(/var\s+videos\s*=\s*(\[[\s\S]*?\])\s*;/i) || [])[1];
    if (!arr) return out;
    const rowRe = /\[\s*"([^"]+)"\s*,\s*"([^"]+)"\s*(?:,\s*"?[^",\]]*"?\s*,\s*"?[^",\]]*"?\s*)?\]/g;
    let m;
    while ((m = rowRe.exec(arr)) !== null) {
      const name = this._clean(m[1]);
      const url = m[2].trim();
      if (!name || !url) continue;
      if (out.some((s) => s.name === name)) continue;
      out.push({ name, url });
    }
    return out;
  }

  async _extract(name, embedUrl) {
    const n = String(name || "").toLowerCase();
    const u = String(embedUrl || "").toLowerCase();
    if (u.includes("voe") || n.includes("voe")) return this._watchVoe(embedUrl);
    if (u.includes("ok.ru") || u.includes("okru") || n.includes("okru")) return this._watchOkru(embedUrl);
    if (u.includes("filemoon") || n.includes("filemoon")) return this._watchFilemoon(embedUrl);
    if (u.includes("streamtape") || n.includes("streamtape")) return this._watchStreamtape(embedUrl);
    if (u.includes("yourupload") || n.includes("yourupload")) return this._watchYourUpload(embedUrl);
    if (u.includes("mp4upload") || n.includes("mp4upload")) return this._watchMp4Upload(embedUrl);
    if (u.includes("dood") || n.includes("dood")) return this._watchDood(embedUrl);
    if (u.includes("hqq") || u.includes("netu") || n.includes("netu") || n.includes("hqq"))
      return this._watchNetu(embedUrl);
    if (u.includes("mega.nz") || n.includes("mega")) return this._watchMega(embedUrl);
    return this._watchGeneric(embedUrl, this._refererFor(embedUrl));
  }

  _fromHtml(html, referer) {
    if (!html || typeof html !== "string") return null;
    const hls =
      html.match(/["']([^"']+\.m3u8[^"']*)["']/i) ||
      html.match(/https?:\/\/[^"'\s<>]+\.m3u8[^"'\s<>]*/i);
    if (hls) {
      const url = hls[1] || hls[0];
      if (/^https?:\/\//i.test(url)) {
        return { type: "hls", url, headers: { "Referer": referer, "Origin": this._origin(referer) } };
      }
    }
    const mp4 =
      html.match(/["']([^"']+\.mp4[^"']*)["']/i) ||
      html.match(/https?:\/\/[^"'\s<>]+\.mp4[^"'\s<>]*/i);
    if (mp4) {
      const url = mp4[1] || mp4[0];
      if (/^https?:\/\//i.test(url)) {
        return { type: "mp4", url, headers: { "Referer": referer, "Origin": this._origin(referer) } };
      }
    }
    return null;
  }

  _origin(url) {
    const m = String(url || "").match(/^(https?:\/\/[^/]+)/i);
    return m ? m[1] + "/" : "";
  }

  // Devuelve HTML, "404" si el archivo no existe, o "" si falló la red.
  async _voeFetch(page, referer, retries) {
    for (let attempt = 0; attempt <= retries; attempt++) {
      try {
        return await this.request("", {
          headers: {
            "Miru-Url": page,
            "User-Agent": UA,
            "Accept":
              "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
            "Accept-Language": "es-ES,es;q=0.9,en;q=0.8",
            "Referer": referer || "https://google.com/",
          },
          connectTimeoutMs: 4000,
          receiveTimeoutMs: 6000,
          sendTimeoutMs: 4000,
        });
      } catch (e) {
        // dio lanza antes de devolver el body cuando el status es 404.
        if (/\b404\b/.test(String(e))) return "404";
        // ddos-guard corta conexiones esporádicamente; reintento breve.
      }
    }
    return "";
  }

  // Sigue hasta 3 redirects JS (voe.sx → dominio rotativo → config).
  async _voeResolve(page, retries) {
    let html = await this._voeFetch(page, "https://google.com/", retries);
    let current = page;
    for (let hop = 0; hop < 3 && typeof html === "string" && html && html !== "404"; hop++) {
      if (html.indexOf("application/json") !== -1) break;
      const red = html.match(
        /window\.location\.href\s*=\s*['"](https?:\/\/[^'"]+)['"]/i
      );
      if (!red) break;
      const next = red[1].replace(/\\\//g, "/");
      if (next === current) break;
      current = next;
      html = await this._voeFetch(next, page, retries);
    }
    return { html, finalUrl: current };
  }

  async _watchVoe(embedUrl) {
    const src = String(embedUrl || "").trim();
    const id = (src.split("?")[0].split("/").filter(Boolean).pop() || "").trim();
    const search = (src.match(/\?[^#]*/) || [""])[0];
    const host = ((src.match(/^https?:\/\/([^\/]+)/i) || [])[1] || "").toLowerCase();
    const hosts = [];
    for (const h of [host].concat(VOE_MIRRORS)) {
      if (h && !hosts.includes(h)) hosts.push(h);
    }
    const seen = {};
    for (let i = 0; i < hosts.length; i++) {
      const h = hosts[i];
      if (seen[h]) continue;
      seen[h] = true;
      // Los dos primeros hosts son los activos: merecen un reintento.
      const retries = i < 2 ? 1 : 0;
      const page = "https://" + h + "/e/" + id + search;
      const res = await this._voeResolve(page, retries);
      const html = res.html;
      // Si el archivo fue borrado en VOE, los dominios comparten el mismo
      // backend: no pierdas tiempo probándolos, pasa al siguiente servidor.
      if (html === "404" ||
          (typeof html === "string" &&
            (/<title[^>]*>\s*404\b/i.test(html) || /404\s*-\s*No encontrado/i.test(html)))) {
        return this._err("voe-404");
      }
      if (typeof html !== "string" || !html) continue;
      const finalHost =
        ((res.finalUrl.match(/^https?:\/\/([^\/]+)/i) || [])[1] || h).toLowerCase();
      // Si el redirect descubrió un dominio nuevo, añádelo a la lista.
      if (finalHost && !hosts.includes(finalHost)) hosts.splice(i + 1, 0, finalHost);
      let url = "";
      const jm = html.match(/<script type="application\/json">\["([^"]+)"\]<\/script>/i);
      if (jm) {
        const cfg = this._voeDecode(jm[1]);
        if (cfg) url = cfg.source || cfg.direct_access_url || cfg.file || cfg.url || "";
      }
      if (!url) {
        const d = html.match(/decodeURI\(['"]([^'"]+)['"]\)/i);
        if (d) {
          try {
            const str = decodeURIComponent(d[1]);
            let off = "";
            for (let i = 0; i < str.length; i++) off += String.fromCharCode(str.charCodeAt(i) - 3);
            const rev = off.split("").reverse().join("");
            const b = rev.match(/[A-Za-z0-9+/=_-]{50,}/);
            if (b) {
              const cfg = JSON.parse(this._utf8(this._b64u(b[0])));
              url = cfg.source || cfg.file || cfg.direct_access_url || cfg.url || "";
            }
          } catch (_) {}
        }
      }
      if (!url) {
        const dm = html.match(/['"](https?:\/\/[^'"]+\.m3u8[^'"]*)['"]/i);
        if (dm) url = dm[1];
      }
      if (url) {
        url = url.replace(/\\\//g, "/");
        if (search && url.indexOf("t=") === -1) {
          url += (url.indexOf("?") === -1 ? "?" : "&") + search.substring(1);
        }
        return {
          type: /\.m3u8/i.test(url) ? "hls" : "mp4",
          url: url,
          headers: { "Referer": "https://" + finalHost + "/", "User-Agent": UA },
        };
      }
    }
    return this._err("voe");
  }

  _voeDecode(encoded) {
    try {
      const rot = String(encoded || "").replace(/[a-zA-Z]/g, (c) => {
        const code = c.charCodeAt(0);
        return String.fromCharCode((c <= "Z" ? 90 : 122) >= code + 13 ? code + 13 : code - 13);
      });
      let str = rot;
      for (const tag of ["@$", "^^", "~@", "%?", "*~", "!!", "#&"]) str = str.split(tag).join("");
      const first = this._b64u(str);
      let off = "";
      for (let i = 0; i < first.length; i++) off += String.fromCharCode(first.charCodeAt(i) - 3);
      const rev = off.split("").reverse().join("");
      return JSON.parse(this._utf8(this._b64u(rev)));
    } catch (_) { return null; }
  }

  _b64u(s) {
    let v = String(s || "").replace(/-/g, "+").replace(/_/g, "/");
    while (v.length % 4) v += "=";
    try { return atob(v); } catch (_) { return this._b64(v); }
  }

  _b64(s) {
    const A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    s = String(s || "").replace(/=+$/, "").replace(/[^A-Za-z0-9+/]/g, "");
    let bits = "";
    for (let i = 0; i < s.length; i++) { const v = A.indexOf(s.charAt(i)); if (v < 0) continue; bits += ("000000" + v.toString(2)).slice(-6); }
    let out = "";
    for (let i = 0; i + 8 <= bits.length; i += 8) out += String.fromCharCode(parseInt(bits.substr(i, 8), 2));
    return out;
  }

  _utf8(bin) {
    let out = ""; let i = 0;
    while (i < bin.length) {
      const c = bin.charCodeAt(i++);
      if (c < 0x80) out += String.fromCharCode(c);
      else if (c < 0xe0) out += String.fromCharCode(((c & 0x1f) << 6) | (bin.charCodeAt(i++) & 0x3f));
      else if (c < 0xf0) out += String.fromCharCode(((c & 0x0f) << 12) | ((bin.charCodeAt(i++) & 0x3f) << 6) | (bin.charCodeAt(i++) & 0x3f));
      else { const cp = ((c & 0x07) << 18) | ((bin.charCodeAt(i++) & 0x3f) << 12) | ((bin.charCodeAt(i++) & 0x3f) << 6) | (bin.charCodeAt(i++) & 0x3f); out += String.fromCodePoint(cp); }
    }
    return out;
  }
  async _watchOkru(embedUrl) {
    const html = await this._get(embedUrl, "https://ok.ru/");
    if (!html) return this._err("okru");
    const hls =
      html.match(/hlsMasterPlaylistUrl\\?"\s*:\s*\\?"([^"\\]+)/i) ||
      html.match(/hlsMasterPlaylistUrl"\s*:\s*"([^"]+)/i);
    if (hls && hls[1]) {
      const url = hls[1].replace(/\\\//g, "/");
      return { type: "hls", url, headers: { "Referer": embedUrl, "Origin": "https://ok.ru/" } };
    }
    const mp4 =
      html.match(/\\?"url\\?"\s*:\s*\\?"(https:[^"\\]+\.mp4[^"\\]*)/i) ||
      html.match(/"url"\s*:\s*"(https:[^"]+\.mp4[^"]*)"/i);
    if (mp4 && mp4[1]) {
      const url = mp4[1].replace(/\\\//g, "/");
      return { type: "mp4", url, headers: { "Referer": embedUrl, "Origin": "https://ok.ru/" } };
    }
    return this._err("okru");
  }

  async _watchFilemoon(embedUrl) {
    const html = await this._get(embedUrl, this._refererFor(embedUrl));
    const m =
      (html && html.match(/file\s*:\s*["']([^"']+)["']/i)) ||
      (html && html.match(/sources\s*:\s*\[\s*\{\s*file\s*:\s*["']([^"']+)["']/i));
    if (!m || !m[1]) return this._err("filemoon");
    const url = m[1].replace(/\\\//g, "/");
    return {
      type: /\.m3u8/i.test(url) ? "hls" : "mp4",
      url,
      headers: { "Referer": embedUrl, "Origin": this._origin(embedUrl) },
    };
  }

  async _watchStreamtape(embedUrl) {
    const html = await this._get(embedUrl, "https://streamtape.com/");
    if (!html) return this._err("streamtape");
    let link =
      (html.match(/id=["']ideoolink["'][^>]*>([^<]+)</i) || [])[1] ||
      (html.match(/id=["']robotlink["'][^>]*>([^<]+)</i) || [])[1];
    if (!link) return this._err("streamtape");
    link = link.replace(/^\s+|\s+$/g, "");
    if (link.includes("' + '")) {
      const parts = link.split("' + '").map((p) => p.replace(/['"]/g, ""));
      link = parts.join("");
    }
    if (link.startsWith("//")) link = "https:" + link;
    if (!/^https?:\/\//i.test(link)) link = "https:" + link;
    return {
      type: "mp4",
      url: link,
      headers: { "Referer": embedUrl, "Origin": "https://streamtape.com/" },
    };
  }

  async _watchYourUpload(embedUrl) {
    const html = await this._get(embedUrl, "https://www.yourupload.com/");
    if (!html) return this._err("yourupload");
    const m =
      (html.match(/file\s*:\s*["']?(https?:\/\/[^'"<>\s]+\.mp4[^'"<>\s]*)/i) ||
      (html.match(/["'](https?:\/\/[^"'<>\s]+\.mp4[^"'<>\s]*)/i)));
    const url = m && (m[1] || m[0]);
    if (!url) return this._err("yourupload");
    return {
      type: "mp4",
      url,
      headers: { "Referer": embedUrl, "Origin": "https://www.yourupload.com/" },
    };
  }

  async _watchMp4Upload(embedUrl) {
    const html = await this._get(embedUrl, "https://www.mp4upload.com/");
    if (!html) return this._err("mp4upload");
    const m =
      (html.match(/src\s*:\s*["'](https?:\/\/[^"']+\.mp4[^"']*)/i) ||
      (html.match(/["'](https?:\/\/[^"']+\.mp4[^"']*)/i)));
    const url = m && (m[1] || m[0]);
    if (!url) return this._err("mp4upload");
    return {
      type: "mp4",
      url,
      headers: { "Referer": embedUrl, "Origin": "https://www.mp4upload.com/" },
    };
  }

  async _watchDood(embedUrl) {
    const html = await this._get(embedUrl, this._refererFor(embedUrl));
    if (!html) return this._err("dood");
    const pass = (html.match(/pass_md5\/([^"']+)/i) || [])[1];
    const token = (html.match(/token=([^"'&]+)/i) || [])[1];
    if (!pass) return this._fromHtml(html, embedUrl) || this._err("dood");
    const host = this._origin(embedUrl).replace(/\/$/, "");
    const tokenPath = pass.split("/").slice(0, -1).join("/");
    const body = await this._get(host + "/pass_md5/" + pass, embedUrl);
    if (!body || typeof body !== "string") return this._err("dood");
    const rnd = Math.random().toString(36).slice(2, 12);
    const url = body.trim() + rnd + (token ? "?token=" + token + "&" : "?") + "ip=0.0.0.0&token=" + (token || tokenPath);
    return {
      type: "mp4",
      url,
      headers: { "Referer": embedUrl, "Origin": host + "/" },
    };
  }

  async _watchNetu(embedUrl) {
    const vid = (embedUrl.match(/[?&]vid=([A-Za-z0-9]+)/) || [])[1];
    let html = "";
    try {
      html = await this.request("", {
        method: "POST",
        headers: {
          "Miru-Url": "https://hqq.tv/player/embed_player.php?vid=" + (vid || ""),
          "Content-Type": "application/x-www-form-urlencoded",
          "User-Agent": UA,
          "Referer": embedUrl,
          "Origin": "https://hqq.tv",
        },
        body: "vid=" + (vid || "") + "&ads=1&b=1",
      });
    } catch (_) {}
    if (!html) html = await this._get(embedUrl, "https://hqq.tv/");
    const m =
      (html && html.match(/file\s*:\s*["']([^"']+\.m3u8[^"']*)/i)) ||
      (html && html.match(/file\s*:\s*["']([^"']+)["']/i));
    if (!m || !m[1]) return this._err("netu");
    const url = m[1].replace(/\\\//g, "/");
    return {
      type: /\.m3u8/i.test(url) ? "hls" : "mp4",
      url,
      headers: { "Referer": embedUrl, "Origin": "https://hqq.tv" },
    };
  }

  // Mega: embed HTML cifrado. Sigue al último recurso, pero si otro servidor
  // responde antes, esto ni se ejecuta.
  async _watchMega(embedUrl) {
    const html = await this._get(embedUrl, "https://mega.nz/");
    if (!html) return this._err("mega");
    // Si por casualidad el embed ya trae una pista directa, la usamos.
    const direct = this._fromHtml(html, embedUrl);
    if (direct) return direct;
    // Si no, intentamos el endpoint público de metadatos.
    const id = (embedUrl.match(/\/embed\/(?:file\/)?([^!\/]+)/) || [])[1];
    if (id) {
      try {
        const api = "https://g.api.mega.co.nz/cs?id=0&n=" + encodeURIComponent(id);
        const json = await this.request("", {
          headers: { "Miru-Url": api, "User-Agent": UA, "Referer": "https://mega.nz/" },
        });
        const text = typeof json === "string" ? json : JSON.stringify(json || "");
        const g = (text.match(/"g"\s*:\s*"([^"]+)"/) || [])[1];
        if (g && /^https?:\/\//i.test(g)) {
          return { type: "mp4", url: g, headers: { "Referer": "https://mega.nz/" } };
        }
      } catch (_) {}
    }
    return this._err("mega");
  }

  async _watchGeneric(embedUrl, referer) {
    const html = await this._get(embedUrl, referer);
    if (!html) return this._err("generic");
    const direct = this._fromHtml(html, embedUrl);
    if (direct) return direct;
    // Un nivel de iframe anidado.
    const iframe =
      (html.match(/<iframe[^>]+src=["']([^"']+)["']/i) || [])[1] ||
      (html.match(/<embed[^>]+src=["']([^"']+)["']/i) || [])[1];
    if (iframe) {
      const next = this._abs(iframe, this._origin(embedUrl));
      if (next && next !== embedUrl) {
        const inner = await this._get(next, embedUrl);
        const found = this._fromHtml(inner, next);
        if (found) return found;
      }
    }
    return this._err("generic");
  }
}
