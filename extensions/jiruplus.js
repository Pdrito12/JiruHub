// ==MiruExtension==
// @name         JiruPlus
// @version      v0.1.11
// @author       JephMD
// @lang         es
// @license      MIT
// @package      latanime
// @type         bangumi
// @icon         https://raw.githubusercontent.com/Pdrito12/JiruHub/main/icons/jiruplus.png
// @description  Anime en Español Latino vía Latanime
// @tags         anime,español,latino
// @webSite      https://latanime.org
// @nsfw         false
// ==/MiruExtension==

// Latanime (https://latanime.org) - Laravel + Cloudflare (proxied, SIN challenge).
//
//   Populares / catalogo : /emision?p=<page>   -> tarjetas "div.row > div"
//   Busqueda             : /buscar?q=<q>&p=<page>
//   Detalle serie        : /anime/<slug>       -> titulo, portada, sinopsis, episodios
//   Episodio             : /ver/<slug>         -> lista de servidores
//
// El reproductor de /ver no trae el video: trae botones
//   <a class="play-video" data-player="<base64 del embed>">
// El embed (playmogo=Dood, mixdrop, mp4upload, filemoon, voe, ...) se resuelve
// aparte. La app solo acepta hls/mp4/torrent (no iframes), asi que hay que
// sacar la URL directa del stream.

const SITE = "https://latanime.org";
const UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36";

// Byse/Filemoon resuelven el video por API (respuesta cifrada AES-256-GCM).
const BYSE_RE =
  /(byse[a-z0-9]*\.|filemoon\.|filemooon|moonplayer|398fitus)/i;
// VOE ofusca su configuracion en un <script type="application/json">.
const VOE_RE =
  /(voe\.sx|v-?o-?e\.|voe-video|johnfullwonder|charlestoughrace|derricknationtop|timmaybealready|richardquestionbuilding|nicolehappyoutside|rebeccapracticeloss|jenniferperformer|reitshof|ashleyhardat)/i;
const VOE_MIRRORS = [
  "ashleyhardat.com",
  "derricknationtop.com",
  "johnfullwonder.com",
  "charlestoughrace.com",
  "timmaybealready.com",
  "richardquestionbuilding.com",
  "nicolehappyoutside.com",
  "rebeccapracticeloss.com",
];

export default class extends Extension {
  // ------------------------------------------------------------------ listas
  // Una respuesta 403 de Cloudflare no es "catálogo vacío": hay que avisar
  // para que la app conserve la lista anterior en vez de borrarla.
  blocked(res) {
    return typeof res === "string" &&
      /(<title>\s*(Just a moment|Attention Required|429|Too Many Requests)|cf-chl|attention required|you have been blocked|checking your browser|google\.com\/sorry|sorry\/index|unusual traffic|Our systems have detected|showcaptcha|Are you not a robot)/i.test(res);
  }

  // Valida que la respuesta sea una página real de Latanime (no error/CF).
  hasContent(res) {
    if (typeof res !== "string" || res.length < 400) return false;
    return /\/anime\/|\/ver\/|data-player|class="play-video"|<article\b|\/buscar\?/i.test(res);
  }

  // ---- fetchPage: directo -> proxies -------------------------------------
  // En algunas redes Cloudflare bloquea latanime.org (403) y Google Translate
  // limita por IP (429). Se combinan varios caminos con cache, dedupe de
  // peticiones simultaneas y enfriamiento por proveedor para que la extensión
  // siga respondiendo rapido y no dependa de un solo proxy.
  _state() {
    if (!this._cache) {
      this._cache = {};
      this._inflight = {};
      this._cool = {};
      this._fails = {};
      this._hard = {};
      this._cacheSeq = 0;
    }
    return this;
  }

  cooling(name) {
    this._state();
    return Date.now() < (this._cool[name] || 0);
  }

  pen(name, ms, hard) {
    this._state();
    const n = (this._fails[name] || 0) + 1;
    this._fails[name] = n;
    const wait = Math.min(ms * Math.pow(2, Math.min(n - 1, 3)), 30 * 60 * 1000);
    this._cool[name] = Date.now() + wait;
    this._hard[name] = hard ? true : false;
  }

  good(name) {
    this._state();
    this._fails[name] = 0;
    this._cool[name] = 0;
    this._hard[name] = false;
  }

  cacheGet(url) {
    this._state();
    const c = this._cache[url];
    if (c && c.exp > Date.now()) return c.html;
    if (c) delete this._cache[url];
    return "";
  }

  cachePut(url, html) {
    this._state();
    this._cache[url] = { html: html, exp: Date.now() + 3 * 60 * 1000 };
    this._cacheSeq++;
    if (this._cacheSeq % 8 === 0) {
      const now = Date.now();
      const keys = Object.keys(this._cache);
      if (keys.length > 48) {
        keys.sort((a, b) => this._cache[a].exp - this._cache[b].exp);
        for (let i = 0; i < keys.length - 32; i++) delete this._cache[keys[i]];
      } else {
        for (const k of keys) if (this._cache[k].exp <= now) delete this._cache[k];
      }
    }
    return html;
  }

  async httpText(url, extraHeaders, timeoutMs) {
    const headers = Object.assign(this.reqHeaders(url), extraHeaders || {});
    const res = await this.request("", {
      headers: headers,
      connectTimeoutMs: 6000,
      receiveTimeoutMs: timeoutMs || 14000,
      sendTimeoutMs: 6000,
    });
    return typeof res === "string" ? res : "";
  }

  async fetchDirect(url) {
    const alt = url.indexOf("https://www.latanime.org") === 0
      ? url.replace("https://www.latanime.org", "https://latanime.org")
      : url.replace("https://latanime.org", "https://www.latanime.org");
    const targets = [url, alt];
    let blockedSeen = false;
    for (const target of targets) {
      try {
        const res = await this.httpText(target, null, 9000);
        if (this.blocked(res)) { blockedSeen = true; continue; }
        if (this.hasContent(res)) { this.good("direct"); return res; }
      } catch (e) {
        const msg = String((e && e.message) || e || "");
        if (/403|503|blocked|cloudflare/i.test(msg)) blockedSeen = true;
      }
    }
    if (blockedSeen) this.pen("direct", 10 * 60 * 1000, true);
    else this.pen("direct", 30 * 1000, false);
    return "";
  }

  async fetchGoogle(url) {
    const enc = encodeURIComponent(url);
    const altEnc = encodeURIComponent(url.replace("https://latanime.org", "https://www.latanime.org"));
    const variants = [
      "https://translate.google.com/translate?sl=auto&tl=es&hl=es&u=" + enc,
      "https://translate.google.com/translate?sl=es&tl=en&hl=en&u=" + enc,
      "https://translate.google.com/translate?sl=auto&tl=en&hl=en&u=" + altEnc,
    ];
    for (const g of variants) {
      try {
        const res = await this.httpText(g, null, 12000);
        if (this.blocked(res)) {
          this.pen("google", 6 * 60 * 1000, true);
          return "";
        }
        if (this.hasContent(res)) { this.good("google"); return res; }
      } catch (e) {
        const msg = String((e && e.message) || e || "");
        if (/429|too many/i.test(msg)) {
          this.pen("google", 6 * 60 * 1000, true);
          return "";
        }
      }
    }
    this.pen("google", 45 * 1000, false);
    return "";
  }

  async fetchYandex(url) {
    const g = "https://translate.yandex.ru/translate?url=" + encodeURIComponent(url) + "&lang=es-es";
    try {
      const res = await this.httpText(g, null, 16000);
      if (!this.blocked(res) && this.hasContent(res)) { this.good("yandex"); return res; }
    } catch (_) {}
    this.pen("yandex", 45 * 1000, false);
    return "";
  }

  async fetchMicrolink(url) {
    const api = "https://api.microlink.io/?url=" + encodeURIComponent(url) +
      "&meta=false&data.html.selector=html&data.html.attr=outerHTML";
    try {
      const res = await this.httpText(api, null, 16000);
      let j = res;
      if (typeof res === "string") {
        try { j = JSON.parse(res); } catch (_) { j = null; }
      }
      const html = j && j.data && typeof j.data.html === "string" ? j.data.html : "";
      if (html && !this.blocked(html) && this.hasContent(html)) { this.good("microlink"); return html; }
    } catch (_) {}
    this.pen("microlink", 10 * 60 * 1000, true);
    return "";
  }

  async fetchAllOrigins(url) {
    const api = "https://api.allorigins.win/raw?url=" + encodeURIComponent(url);
    try {
      const res = await this.httpText(api, null, 9000);
      if (res && !this.blocked(res) && this.hasContent(res)) { this.good("allorigins"); return res; }
    } catch (_) {}
    this.pen("allorigins", 4 * 60 * 1000, false);
    return "";
  }

  async fetchJina(url) {
    try {
      const res = await this.httpText("https://r.jina.ai/" + url, { "x-respond-with": "html" }, 9000);
      if (res && !this.blocked(res) && this.hasContent(res)) { this.good("jina"); return res; }
    } catch (_) {}
    this.pen("jina", 15 * 60 * 1000, true);
    return "";
  }

  async fetchPage(path) {
    this._state();
    const url = this.norm(path);
    const hit = this.cacheGet(url);
    if (hit) return hit;
    if (this._inflight[url]) return this._inflight[url];
    const task = this._fetchUncached(url).then(
      (html) => { delete this._inflight[url]; return html; },
      (e) => { delete this._inflight[url]; throw e; }
    );
    this._inflight[url] = task;
    return task;
  }

  async _fetchUncached(url) {
    this._state();
    const providers = [
      { name: "direct", run: () => this.fetchDirect(url) },
      { name: "google", run: () => this.fetchGoogle(url) },
      { name: "yandex", run: () => this.fetchYandex(url) },
      { name: "microlink", run: () => this.fetchMicrolink(url) },
      { name: "allorigins", run: () => this.fetchAllOrigins(url) },
      { name: "jina", run: () => this.fetchJina(url) },
    ];
    const tried = {};
    for (const p of providers) {
      if (this.cooling(p.name)) continue;
      tried[p.name] = true;
      let html = "";
      try { html = await p.run(); } catch (_) { html = ""; }
      if (html && !this.blocked(html) && this.hasContent(html)) return this.cachePut(url, html);
    }
    // Si todos estaban en pausa o fallaron, dar una segunda oportunidad al
    // proveedor que lleva mas tiempo esperando (salvo los bloqueos duros).
    const now = Date.now();
    const pending = providers
      .filter((p) => {
        if (tried[p.name]) return false;
        const left = (this._cool[p.name] || 0) - now;
        return !this._hard[p.name] || left < 120 * 1000;
      })
      .sort((a, b) => (this._cool[a.name] || 0) - (this._cool[b.name] || 0));
    for (const p of pending.slice(0, 1)) {
      let html = "";
      try { html = await p.run(); } catch (_) { html = ""; }
      if (html && !this.blocked(html) && this.hasContent(html)) return this.cachePut(url, html);
    }
    throw new Error("Latanime bloqueó la conexión (403). Intenta de nuevo en unos segundos.");
  }

  async latest(page) {
    const p = Math.max(1, parseInt(page) || 1);
    const res = await this.fetchPage("/emision?p=" + p);
    return await this.parseCards(res);
  }

  async search(kw, page) {
    const q = encodeURIComponent(((kw || "") + "").trim());
    const p = Math.max(1, parseInt(page) || 1);
    const res = await this.fetchPage("/buscar?q=" + q + "&p=" + p);
    return await this.parseCards(res);
  }

  async createFilter() {
    return [];
  }

  async parseCards(res) {
    if (!res || typeof res !== "string") return [];
    const out = [];
    let items = [];
    try {
      // Latanime pasó de "div.row > div" a tarjetas <article>.
      items = await this.querySelectorAll(res, "article");
    } catch (_) {
      items = [];
    }
    if (!items.length) {
      try {
        items = await this.querySelectorAll(res, "div.row > div");
      } catch (_) {
        items = [];
      }
    }
    for (const el of items) {
      const html = el.content;
      const rawUrl = await this.getAttributeText(html, "a", "href");
      const url = rawUrl ? this.norm(this.fix(rawUrl)) : "";
      if (!url || url.indexOf("/anime/") === -1) continue;

      let title = "";
      for (const selector of ["div.seriedetails > h2", "h2", "div.seriedetails > h3", "h3"]) {
        if (title) break;
        try {
          title = ((await this.querySelector(html, selector).text) || "").trim();
        } catch (_) {}
      }
      if (!title) {
        const heading = html.match(/<h[23][^>]*>([\s\S]*?)<\/h[23]>/i);
        if (heading) {
          title = heading[1].replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
        }
      }

      let cover = await this.getAttributeText(html, "img", "data-src");
      if (!cover) cover = await this.getAttributeText(html, "img", "src");
      cover = this.fix(cover || "");

      if (title) out.push({ title: title, url: url, cover: cover });
    }
    return out;
  }

  // ------------------------------------------------------------------ detalle
  async detail(url) {
    const full = this.norm(url);
    let res = "";
    try {
      res = await this.fetchPage(full);
    } catch (e) {
      throw new Error((e && e.message) || "No se pudo cargar el detalle de Latanime.");
    }
    if (!res || typeof res !== "string") {
      throw new Error("No se pudo cargar el detalle de Latanime.");
    }

    let title = "";
    try {
      title = ((await this.querySelector(res, "div.row > div > h2").text) || "").trim();
    } catch (_) {}
    if (!title) title = this.meta(res, "og:title");

    let cover = this.meta(res, "og:image");
    if (!cover) cover = await this.getAttributeText(res, "img", "src");
    cover = this.fix(cover || "");

    let desc = "";
    try {
      desc = ((await this.querySelector(res, "p.my-2").text) || "").replace(/\s+/g, " ").trim();
    } catch (_) {}

    // Episodios: enlaces /ver/<slug>-episodio-N
    const eps = [];
    const seen = {};
    const re = /<a\b[^>]*href=["']([^"']*\/ver\/[^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
    let m;
    while ((m = re.exec(res))) {
      const href = this.norm(this.fix(m[1]));
      if (!href || href.indexOf("/ver/") === -1 || seen[href]) continue;
      seen[href] = 1;
      const name = m[2].replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
      eps.push({ name: name || ("Episodio " + (eps.length + 1)), url: href });
    }
    eps.reverse();

    const groups = [];
    if (eps.length > 0) {
      groups.push({ title: "Episodios", urls: eps });
    } else {
      groups.push({ title: "Ver", urls: [{ name: "Reproducir", url: full }] });
    }

    return { title: (title || "Latanime").trim(), cover: cover || "", desc: desc, episodes: groups };
  }

  // ------------------------------------------------------------------ watch
  async watch(url) {
    const full = this.norm(url);

    // La app llama watch(embedUrl) al cambiar/failover de servidor.
    if (this.isEmbed(full)) {
      if (/\/reproductor/i.test(full)) {
        const m = full.match(/[?&]url=([^&]+)/i);
        if (m) return (await this.resolveEmbed(decodeURIComponent(m[1]), full)) || this.err("Servidor no resoluble");
      }
      return (await this.resolveEmbed(full, full)) || this.err("Servidor no resoluble");
    }

    let res = "";
    try {
      res = await this.fetchPage(full);
    } catch (e) {
      return this.err((e && e.message) || "No se pudo cargar el episodio");
    }
    if (!res || typeof res !== "string") return this.err("No se pudo cargar el episodio");

    const servers = this.servers(res);
    if (!servers.length) {
      const inline = this.findStream(res, full);
      return inline || this.err("No se encontraron servidores");
    }

    // Mapa para el selector de servidores y el failover automatico de la app.
    // Se ordena por fiabilidad para que el failover pruebe mixdrop antes.
    const ranked = servers
      .slice()
      .sort((a, b) => this.rankHost(a.url) - this.rankHost(b.url));
    const map = {};
    const refs = {};
    for (const s of ranked) {
      map[s.name] = s.url;
      refs[s.name] = full;
    }
    const extra = {
      "X-Servers": JSON.stringify(map),
      "X-Server-Referers": JSON.stringify(refs),
    };

    // Primario: probar primero los hosts mas fiables (mp4upload, mixdrop, ...).
    const ordered = servers.slice().sort((a, b) => this.rankHost(a.url) - this.rankHost(b.url));
    for (const s of ordered.slice(0, 4)) {
      let r = null;
      try {
        r = await this.limit(this.resolveEmbed(s.url, full), 2000, null);
      } catch (_) {
        r = null;
      }
      if (r && r.url && !String(r.url).startsWith("error://")) {
        r.headers = Object.assign({}, r.headers, extra, { "X-Primary-Server": s.name });
        return r;
      }
    }

    return { type: "hls", url: "error://Ningun servidor resoluble", headers: extra };
  }

  err(msg) {
    return { type: "hls", url: "error://" + msg };
  }

  limit(p, ms, fallback) {
    const done = Promise.resolve(p).catch(() => fallback);
    if (typeof setTimeout !== "function") return done;
    return Promise.race([
      done,
      new Promise((res) => setTimeout(() => res(fallback), ms)),
    ]);
  }

  swFirst(tasks) {
    return new Promise((resolve) => {
      let pending = tasks.length;
      let done = false;
      if (!pending) return resolve(null);
      for (const t of tasks) {
        Promise.resolve(t)
          .then((r) => {
            if (!done && r) {
              done = true;
              resolve(r);
            }
          }, () => {})
          .then(() => {
            pending--;
            if (!pending && !done) resolve(null);
          });
      }
    });
  }

  // Una URL "embed" (de terceros) frente a una pagina /ver del sitio.
  isEmbed(u) {
    const m = u.match(/^https?:\/\/([^\/]+)/i);
    const host = m ? m[1].toLowerCase() : "";
    if (host.indexOf("latanime.org") !== -1) return /\/reproductor/i.test(u);
    return true;
  }

  // Prioridad de servidores: preferir MP4 directos (más compatibles con mpv)
  // y dejar HLS/byse como respaldo. Evita casos de "audio sin imagen".
  rankHost(u) {
    const h = (String(u || "").match(/^https?:\/\/([^\/]+)/i) || ["", ""])[1].toLowerCase();
    if (h.indexOf("mixdrop") !== -1 || h.indexOf("mxdrop") !== -1) return 0;
    if (h.indexOf("mp4upload") !== -1) return 1;
    if (h.indexOf("voe") !== -1 || h.indexOf("derricknationtop") !== -1 || h.indexOf("ashleyhardat") !== -1) return 2;
    if (h.indexOf("byse") !== -1 || h.indexOf("filemoon") !== -1) return 3;
    if (h.indexOf("dood") !== -1 || h.indexOf("playmogo") !== -1 || h.indexOf("ds2") !== -1) return 4;
    return 9;
  }

  // Lista de servidores desde los botones data-player (base64).
  servers(html) {
    const out = [];
    let re = /<a\b[^>]*\bdata-player=["']([^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
    let m;
    while ((m = re.exec(html))) {
      const u = this.fix(this.b64(m[1]));
      if (!u) continue;
      const name = m[2].replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
      out.push({ name: name || ("Servidor " + (out.length + 1)), url: u });
    }
    if (!out.length) {
      re = /<a\b[^>]*\bdata-video=["']([^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
      while ((m = re.exec(html))) {
        const u = this.fix(this.b64(m[1]));
        if (u) out.push({ name: "Servidor", url: u });
      }
    }
    return out;
  }

  // Resuelve un embed de terceros a una URL directa de stream.
  async resolveEmbed(embed, referer) {
    const src = this.fix(embed);
    if (!src) return null;
    if (/\.m3u8(\?|#|$)/i.test(src)) {
      return { type: "hls", url: src, headers: { Referer: referer, "User-Agent": UA } };
    }
    if (/\.mp4(\?|#|$)/i.test(src)) {
      return { type: "mp4", url: src, headers: { Referer: referer, "User-Agent": UA } };
    }

    // Byse/Filemoon y VOE se resuelven aqui (sin proxy), igual que mixdrop.
    if (BYSE_RE.test(src)) {
      const r = await this.byse(src);
      if (r) return r;
    }
    if (VOE_RE.test(src)) {
      const r = await this.voe(src);
      if (r) return r;
    }

    let html = "";
    try {
      html = await this.request("", {
        headers: { "Miru-Url": src, Referer: referer, "User-Agent": UA },
      });
    } catch (_) {
      html = "";
    }
    if (typeof html !== "string" || !html) return null;

    // DoodStream (playmogo, ds2play, ...): data.pass_md5
    if (html.indexOf("/pass_md5/") !== -1) {
      const r = await this.dood(src, html);
      if (r) return r;
    }
    // MixDrop: MDCore + JS empaquetado
    if (html.indexOf("MDCore") !== -1) {
      const r = this.mixdrop(html);
      if (r) return r;
    }
    // Filemoon y clones: eval(...) con m3u8
    if (html.indexOf("eval(function(p,a,c,k,e") !== -1) {
      const r = this.filemoon(html, src);
      if (r) return r;
    }
    // mp4upload (videojs con video/mp4) y generico
    const r = this.findStream(html, src);
    if (r) return r;

    return null;
  }

  // ---- DoodStream --------------------------------------------------------
  async dood(embed, html) {
    try {
      const host = (embed.match(/^https?:\/\/[^\/]+/) || [""])[0];
      const after = html.split("/pass_md5/")[1];
      if (!after) return null;
      const md5 = after.split(/['")\s]/)[0];
      if (!md5) return null;
      const token = md5.split("/").pop();

      const base = await this.request("", {
        headers: { "Miru-Url": host + "/pass_md5/" + md5, Referer: embed, "User-Agent": UA },
      });
      if (typeof base !== "string" || !base || base.indexOf("RELOAD") !== -1) return null;

      const url = base.replace(/\s+$/, "") + this.rnd(10) + "?token=" + token + "&expiry=" + Date.now();
      return { type: "mp4", url: url, headers: { Referer: host + "/", "User-Agent": UA } };
    } catch (_) {
      return null;
    }
  }

  // ---- MixDrop -----------------------------------------------------------
  mixdrop(html) {
    const region = this.locate(html, "MDCore");
    const un = this.unpack(region);
    if (!un) return null;
    let u = (un.match(/Core\.wurl\s*=\s*["']([^"']+)["']/) || [])[1];
    if (!u) u = (un.match(/wurl\s*=\s*["']([^"']+)["']/) || [])[1];
    if (!u) return null;
    u = this.fix(u);
    return { type: "mp4", url: u, headers: { Referer: "https://mixdrop.co/", "User-Agent": UA } };
  }

  // ---- Byse / Filemoon (API nueva con playback AES-256-GCM) --------------
  async byse(embed) {
    try {
      if (typeof CryptoJS === "undefined") return null;
      const src = this.fix(embed);
      const origin = this.originOf(src);
      const idm = src.match(/\/(?:e|v|embed)\/([A-Za-z0-9]+)/);
      if (!origin || !idm) return null;
      const id = idm[1];
      const parent = origin + "/e/" + id;

      const base = {
        "User-Agent": UA,
        "Accept": "application/json, text/plain, */*",
        "Accept-Language": "es-ES,es;q=0.9,en;q=0.8",
        "X-Requested-With": "XMLHttpRequest",
        "Origin": origin,
        "Referer": parent,
      };

      const details = await this.jsonGet(
        origin + "/api/videos/" + id + "/embed/details",
        base
      );
      if (!details || !details.embed_frame_url) return null;

      const iframe = details.embed_frame_url;
      const io = this.originOf(iframe) || origin;
      const frame = Object.assign({}, base, {
        "Origin": io,
        "Referer": iframe,
        "x-embed-parent": parent,
      });

      // El iframe registra la sesion antes de pedir el captcha.
      await this.jsonGet(io + "/api/videos/" + id + "/embed/settings", frame);

      const viewer = this.rnd(16) + this.rnd(16);
      const device = this.rnd(16) + this.rnd(16);
      const auth = Object.assign({}, frame, {
        "Cookie": "byse_viewer_id=" + viewer + "; byse_device_id=" + device,
      });

      const captcha = await this.jsonPost(
        io + "/api/videos/" + id + "/embed/captcha",
        Object.assign({}, auth, { "Content-Type": "application/json" }),
        "{}"
      );
      if (!captcha || !captcha.pow_token) return null;

      // El token del captcha sirve sin resolver el PoW (probado en vivo).
      const token = captcha.pow_token;
      const playback = await this.jsonPost(
        io + "/api/videos/" + id + "/embed/playback",
        Object.assign({}, auth, {
          "Content-Type": "application/json",
          "X-Captcha-Token": token,
        }),
        JSON.stringify({
          fingerprint: { token: token, viewer_id: viewer, device_id: device },
        })
      );
      if (!playback || !playback.playback) return null;

      const data = this.byseDecrypt(playback.playback);
      if (!data) return null;
      const list = data.sources || (data.source ? [data] : []);
      let pick = "";
      let mime = "";
      for (const s of list) {
        const u = s && (s.url || s.file);
        if (!u) continue;
        const mimeType = String((s && s.mime_type) || "");
        if (!pick || /mpegurl/i.test(mimeType)) {
          pick = u;
          mime = mimeType;
        }
        if (/mpegurl/i.test(mime)) break;
      }
      if (!pick) return null;
      const isHls = /\.m3u8/i.test(pick) || /mpegurl/i.test(mime);
      return {
        type: isHls ? "hls" : "mp4",
        url: this.fix(pick),
        headers: { Referer: origin + "/", "User-Agent": UA },
      };
    } catch (_) {
      return null;
    }
  }

  // Descifra el JSON de playback: AES-256-GCM (tag al final) en modo CTR.
  byseDecrypt(pl) {
    try {
      if (!pl || !pl.iv || !pl.payload || !pl.key_parts) return null;
      if (typeof CryptoJS === "undefined") return null;
      const parts = pl.key_parts;
      let sel = parts;
      const v = Number(pl.version);
      if (v >= 1 && v <= 20) {
        const a = v;
        const b = 31 - v;
        if (a <= parts.length && b <= parts.length) {
          sel = [parts[a - 1], parts[b - 1]];
        }
      }
      const keyHex = sel
        .map((p) => this.b64wa(p).toString(CryptoJS.enc.Hex))
        .join("");
      const payload = this.b64wa(pl.payload);
      const ctBytes = payload.sigBytes - 16;
      if (ctBytes <= 0) return null;
      const ct = CryptoJS.lib.WordArray.create(
        payload.words.slice(0, Math.ceil(ctBytes / 4)),
        ctBytes
      );
      // GCM con IV de 12 bytes: primer bloque de datos = IV || 0x00000002.
      const ivHex = this.b64wa(pl.iv).toString(CryptoJS.enc.Hex) + "00000002";
      const dec = CryptoJS.AES.decrypt(
        { ciphertext: ct },
        CryptoJS.enc.Hex.parse(keyHex),
        {
          iv: CryptoJS.enc.Hex.parse(ivHex),
          mode: CryptoJS.mode.CTR,
          padding: CryptoJS.pad.NoPadding,
        }
      );
      return JSON.parse(dec.toString(CryptoJS.enc.Utf8));
    } catch (_) {
      return null;
    }
  }

  b64wa(s) {
    let v = String(s || "").replace(/-/g, "+").replace(/_/g, "/");
    while (v.length % 4) v += "=";
    return CryptoJS.enc.Base64.parse(v);
  }

  async jsonGet(url, headers) {
    const res = await this.request("", {
      headers: Object.assign({ "Miru-Url": url }, headers),
    });
    if (typeof res === "string") {
      try {
        return JSON.parse(res);
      } catch (_) {
        return null;
      }
    }
    return res;
  }

  async jsonPost(url, headers, data) {
    const res = await this.request("", {
      method: "post",
      data: data,
      headers: Object.assign({ "Miru-Url": url }, headers),
    });
    if (typeof res === "string") {
      try {
        return JSON.parse(res);
      } catch (_) {
        return null;
      }
    }
    return res;
  }

  // ---- VOE (config ofuscada en <script type="application/json">) ---------
  async voe(embed) {
    try {
      const src = this.fix(embed);
      const id = (src.split("?")[0].split("/").filter(Boolean).pop() || "").trim();
      if (!id) return null;
      const search = (src.match(/\?[^#]*/) || [""])[0];
      const host = (this.originOf(src) || "").replace(/^https?:\/\//i, "");
      if (!host) return null;

      const hosts = [host].concat(VOE_MIRRORS);
      const seen = {};
      let html = "";
      let origin = this.originOf(src);

      for (const h of hosts) {
        if (seen[h]) continue;
        seen[h] = true;
        const page = "https://" + h + "/e/" + id + search;
        let res = "";
        try {
          res = await this.request("", {
            headers: {
              "Miru-Url": page,
              "Referer": "https://google.com/",
              "User-Agent": UA,
              "Accept":
                "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
              "Accept-Language": "es-ES,es;q=0.9,en;q=0.8",
            },
          });
        } catch (_) {
          continue;
        }
        if (typeof res !== "string" || !res) continue;

        // voe.sx responde con un redirect por JavaScript al espejo real.
        const red = res.match(
          /window\.location\.href\s*=\s*['"](https?:\/\/[^'"]+)['"]/i
        );
        if (red && res.indexOf("application/json") === -1) {
          try {
            const r2 = await this.request("", {
              headers: {
                "Miru-Url": red[1],
                "Referer": page,
                "User-Agent": UA,
              },
            });
            if (typeof r2 === "string" && r2) {
              res = r2;
              origin = this.originOf(red[1]) || origin;
            }
          } catch (_) {}
        }

        if (
          res.indexOf('<script type="application/json">["') !== -1 ||
          /\.m3u8/i.test(res)
        ) {
          html = res;
          break;
        }
      }
      if (!html) return null;

      let url = "";
      const m = html.match(
        /<script type="application\/json">\["([^"]+)"\]<\/script>/
      );
      if (m) {
        const cfg = this.voeDecode(m[1]);
        if (cfg) url = cfg.source || cfg.file || "";
      }

      // Variante 2025: decodeURI(...) con offset -3 y reverse.
      if (!url) {
        const d = html.match(/decodeURI\(['"]([^'"]+)['"]\)/i);
        if (d) {
          try {
            const str = decodeURIComponent(d[1]);
            let off = "";
            for (let i = 0; i < str.length; i++) {
              off += String.fromCharCode(str.charCodeAt(i) - 3);
            }
            const rev = off.split("").reverse().join("");
            const b = rev.match(/[A-Za-z0-9+/=]{50,}/);
            if (b) {
              const cfg = JSON.parse(this.utf8(this.b64u(b[0])));
              url = cfg.file || cfg.source || cfg.url || "";
            }
          } catch (_) {}
        }
      }

      if (!url) {
        const d = html.match(/['"](https?:\/\/[^'"]+\.m3u8[^'"]*)['"]/i);
        if (d) url = d[1];
      }
      if (!url) return null;

      url = this.fix(url);
      if (search && url.indexOf("t=") === -1) {
        url += (url.indexOf("?") === -1 ? "?" : "&") + search.substring(1);
      }
      return {
        type: /\.m3u8/i.test(url) ? "hls" : "mp4",
        url: url,
        headers: { Referer: origin + "/", "User-Agent": UA },
      };
    } catch (_) {
      return null;
    }
  }

  voeDecode(encoded) {
    try {
      const rot = String(encoded || "").replace(/[a-zA-Z]/g, (c) => {
        const code = c.charCodeAt(0);
        return String.fromCharCode(
          (c <= "Z" ? 90 : 122) >= code + 13 ? code + 13 : code - 13
        );
      });
      let str = rot;
      for (const tag of ["@$", "^^", "~@", "%?", "*~", "!!", "#&"]) {
        str = str.split(tag).join("");
      }
      const first = this.b64u(str);
      let off = "";
      for (let i = 0; i < first.length; i++) {
        off += String.fromCharCode(first.charCodeAt(i) - 3);
      }
      const rev = off.split("").reverse().join("");
      return JSON.parse(this.utf8(this.b64u(rev)));
    } catch (_) {
      return null;
    }
  }

  b64u(s) {
    return this.b64(String(s || "").replace(/-/g, "+").replace(/_/g, "/"));
  }

  originOf(u) {
    const m = String(u || "").match(/^(https?:\/\/[^\/]+)/i);
    return m ? m[1] : "";
  }

  utf8(bin) {
    let out = "";
    let i = 0;
    while (i < bin.length) {
      const c = bin.charCodeAt(i++);
      if (c < 0x80) {
        out += String.fromCharCode(c);
      } else if (c < 0xe0) {
        out += String.fromCharCode(((c & 0x1f) << 6) | (bin.charCodeAt(i++) & 0x3f));
      } else if (c < 0xf0) {
        out += String.fromCharCode(
          ((c & 0x0f) << 12) |
            ((bin.charCodeAt(i++) & 0x3f) << 6) |
            (bin.charCodeAt(i++) & 0x3f)
        );
      } else {
        const cp =
          ((c & 0x07) << 18) |
          ((bin.charCodeAt(i++) & 0x3f) << 12) |
          ((bin.charCodeAt(i++) & 0x3f) << 6) |
          (bin.charCodeAt(i++) & 0x3f);
        out += String.fromCodePoint(cp);
      }
    }
    return out;
  }

  // ---- Filemoon y clones -------------------------------------------------
  filemoon(html, referer) {
    const region = this.locate(html, "m3u8");
    const un = this.unpack(region);
    if (!un) return null;
    const f = un.match(/file\s*:\s*["']([^"']+)["']/);
    if (!f) return null;
    return { type: "hls", url: this.fix(f[1]), headers: { Referer: referer, "User-Agent": UA } };
  }

  // ---- generico: m3u8 / mp4 en el HTML o tras desempacar ---------------
  findStream(text, referer) {
    if (!text || typeof text !== "string") return null;
    const headers = { Referer: referer, "User-Agent": UA };

    // Se recogen URLs candidatas y se valida que la RUTA termine en .mp4/.m3u8;
    // asi no se confunde el host "www.mp4upload.com" (o un .css del player)
    // con un archivo .mp4.
    const urls = [];
    const push = (raw) => {
      if (!raw || urls.length > 600) return;
      urls.push(this.fix(raw));
    };
    let m;
    const reSrc = /src\s*:\s*["'](https?:[^"']+)["']/gi;
    while ((m = reSrc.exec(text))) push(m[1]);
    const reQuoted = /["'](https?:(?:\\?\/){2}[^"'<>\s]+)["']/gi;
    while ((m = reQuoted.exec(text))) push(m[1]);
    const reBare = /(https?:\/\/[^"'<>\s]+)/gi;
    while ((m = reBare.exec(text))) push(m[1]);

    for (const u of urls) {
      if (/\.mp4(?:[?#]|$)/i.test(u)) {
        return { type: "mp4", url: u, headers: headers };
      }
    }
    for (const u of urls) {
      if (/\.m3u8(?:[?#]|$)/i.test(u)) {
        return { type: "hls", url: u, headers: headers };
      }
    }

    if (text.indexOf("eval(function(p,a,c,k,e") !== -1) {
      const un = this.unpack(text);
      if (un) {
        const f = un.match(/file\s*:\s*["']([^"']+)["']/);
        if (f) return { type: "hls", url: this.fix(f[1]), headers: headers };
      }
    }
    return null;
  }

  // ------------------------------------------------------------------ utils
  // Extrae el <script> que contiene un marcador (para no desempacar todo).
  locate(html, marker) {
    const re = /<script\b[^>]*>([\s\S]*?)<\/script>/gi;
    let m;
    while ((m = re.exec(html))) {
      if (m[1].indexOf(marker) !== -1 && m[1].indexOf("eval(function(p,a,c,k,e") !== -1) return m[1];
    }
    return html;
  }

  // Desempaqueta el "packer" clasico (Dean Edwards): eval(function(p,a,c,k,e,d){...})
  unpack(src) {
    if (!src || typeof src !== "string") return "";
    const m = src.match(/}\s*\(\s*'((?:[^'\\]|\\.)*)'\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*'((?:[^'\\]|\\.)*)'\.split\(/);
    if (!m) return "";
    let p = this.unesc(m[1]);
    const a = parseInt(m[2], 10);
    const c = parseInt(m[3], 10);
    const k = m[4].split("|");

    const enc = (idx) => {
      let s = "";
      if (idx >= a) s = enc(Math.floor(idx / a));
      const d = idx % a;
      return s + (d > 35 ? String.fromCharCode(d + 29) : d.toString(36));
    };

    for (let i = c - 1; i >= 0; i--) {
      if (k[i]) {
        p = p.replace(new RegExp("\\b" + enc(i) + "\\b", "g"), k[i]);
      }
    }
    return p;
  }

  unesc(s) {
    let o = "";
    for (let i = 0; i < s.length; i++) {
      const ch = s.charAt(i);
      if (ch === "\\" && i + 1 < s.length) {
        const n = s.charAt(i + 1);
        if (n === "n") o += "\n";
        else if (n === "r") o += "\r";
        else if (n === "t") o += "\t";
        else o += n;
        i++;
      } else {
        o += ch;
      }
    }
    return o;
  }

  b64(s) {
    const A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    s = String(s || "").replace(/=+$/, "").replace(/[^A-Za-z0-9+/]/g, "");
    let bits = "";
    for (let i = 0; i < s.length; i++) {
      const v = A.indexOf(s.charAt(i));
      if (v < 0) continue;
      bits += ("000000" + v.toString(2)).slice(-6);
    }
    let out = "";
    for (let i = 0; i + 8 <= bits.length; i += 8) out += String.fromCharCode(parseInt(bits.substr(i, 8), 2));
    return out;
  }

  rnd(n) {
    const A = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";
    let s = "";
    for (let i = 0; i < n; i++) s += A.charAt(Math.floor(Math.random() * A.length));
    return s;
  }

  reqHeaders(ref) {
    return {
      "Miru-Url": ref,
      Referer: ref,
      Accept: "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
      "Accept-Language": "es-ES,es;q=0.9,en;q=0.8",
      "User-Agent": UA,
    };
  }

  // Extrae la URL real si viene envuelta por Google Translate o Yandex.
  unwrapTranslate(url) {
    const s = String(url || "");
    const m = s.match(/[?&](?:u|url)=([^&]+)/i);
    if (m && /translate\.goog/i.test(s)) {
      try { return decodeURIComponent(m[1]); } catch (_) { return m[1]; }
    }
    // https://latanime-org.translate.goog/path?_x_tr...
    const g = s.match(/^https?:\/\/([a-z0-9-]+)\.translate\.goog(\/[^?#]*)?(?:\?([^#]*))?/i);
    if (g) {
      const host = g[1].replace(/-([a-z0-9])/g, ".$1");
      const path = g[2] || "/";
      let q = (g[3] || "").split("&").filter((x) => x && !/^_x_tr_/i.test(x)).join("&");
      return "https://" + host + path + (q ? "?" + q : "");
    }
    // https://translated.turbopages.org/proxy_u/<lang>.<hash>/https/latanime.org/...
    const t = s.match(/^https?:\/\/[^\/]*turbopages\.org\/(?:[^\/]+\/)+(https?)\/(.+)$/i);
    if (t) {
      let rest = t[2];
      if (/%3a/i.test(rest.slice(0, 12))) {
        try { rest = decodeURIComponent(rest); } catch (_) {}
      }
      if (/^https?:\/\//i.test(rest)) return rest;
      return t[1].toLowerCase() + "://" + rest;
    }
    return s;
  }

  norm(url) {
    let u = this.unwrapTranslate(url);
    if (!u) return SITE + "/";
    if (/^https?:/i.test(u)) return u;
    if (u.indexOf("//") === 0) return "https:" + u;
    return SITE + (u.charAt(0) === "/" ? "" : "/") + u;
  }

  fix(u) {
    const s = (u || "")
      .replace(/\\\//g, "/")
      .replace(/\\u0026/gi, "&")
      .replace(/&amp;/gi, "&")
      .replace(/&#0?38;/g, "&")
      .trim();
    if (s.indexOf("//") === 0) return "https:" + s;
    return s;
  }

  meta(html, key) {
    const tags = html.match(/<meta\b[^>]*>/gi) || [];
    for (const t of tags) {
      if (t.indexOf(key) !== -1) {
        const c = t.match(/content=["']([^"']*)["']/i);
        if (c) return c[1];
      }
    }
    return "";
  }
}
