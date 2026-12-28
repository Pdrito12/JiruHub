// ==MiruExtension==
// @name         MonosChinos
// @version      v0.4.6
// @author       JiruHub
// @lang         es
// @license      MIT
// @icon         https://monoschinos.st/img/logo6.png
// @package      monoschinos
// @type         bangumi
// @webSite      https://monoschinos.st
// @description  Catálogo completo de MonosChinos en español
// @nsfw         false
// ==/MiruExtension==

const BASE = "https://monoschinos.st";
const PAGE_SIZE = 24;

function decodeHTML(text) {
  return String(text || "")
    .replace(/&amp;/g, "&")
    .replace(/&quot;/g, '"')
    .replace(/&#39;|&apos;/g, "'")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&#(\d+);/g, (_, n) => String.fromCharCode(Number(n)))
    .replace(/&nbsp;/g, " ")
    .trim();
}

function absolute(url) {
  if (!url) return "";
  const value = decodeHTML(String(url).trim());
  if (value.startsWith("//")) return "https:" + value;
  if (value.startsWith("/")) return BASE + value;
  return value;
}

function getAttr(tag, name) {
  if (!tag) return "";
  const escaped = name.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
  const re = new RegExp("(?:^|\\s)" + escaped + "\\s*=\\s*([\\\"'])(.*?)\\1", "i");
  const match = String(tag).match(re);
  return match ? decodeHTML(match[2]) : "";
}

function stripTags(html) {
  return decodeHTML(
    String(html || "")
      .replace(/<script[\s\S]*?<\/script>/gi, "")
      .replace(/<style[\s\S]*?<\/style>/gi, "")
      .replace(/<[^>]+>/g, " ")
      .replace(/\s+/g, " ")
  );
}

function decodeBase64(value) {
  const input = String(value || "").replace(/[\r\n\t ]/g, "");
  if (!input) return "";

  // Primero intenta el decodificador nativo, si el motor lo incluye.
  if (typeof atob === "function") {
    try {
      return atob(input);
    } catch (_) {}
  }

  // Respaldo compatible con motores JS que no implementan atob().
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  let output = "";
  let buffer = 0;
  let bits = 0;

  for (let i = 0; i < input.length; i++) {
    const char = input.charAt(i);
    if (char === "=") break;
    const valueIndex = alphabet.indexOf(char);
    if (valueIndex < 0) continue;

    buffer = (buffer << 6) | valueIndex;
    bits += 6;

    if (bits >= 8) {
      bits -= 8;
      output += String.fromCharCode((buffer >> bits) & 255);
    }
  }

  return output;
}

function parseCards(html) {
  const results = [];
  const seen = {};
  const anchors = String(html || "").match(/<a\b[^>]*href=["'][^"']*["'][^>]*>[\s\S]*?<\/a>/gi) || [];

  for (const block of anchors) {
    const hrefMatch = block.match(/href=["']([^"']*\/anime\/[^"']+)["']/i);
    if (!hrefMatch) continue;

    const url = absolute(hrefMatch[1]);
    if (seen[url]) continue;

    const heading = block.match(/<h[1-4]\b[^>]*>([\s\S]*?)<\/h[1-4]>/i);
    const img = block.match(/<img\b[^>]*>/i);
    const title = heading ? stripTags(heading[1]) : (img ? getAttr(img[0], "alt") : "");
    const cover = img ? absolute(getAttr(img[0], "data-src") || getAttr(img[0], "src")) : "";

    if (!title || !url) continue;
    seen[url] = true;
    results.push({ title, url, cover });
  }

  return results;
}

function responseToText(raw) {
  if (typeof raw === "string") return raw;
  if (raw == null) return "";
  if (typeof raw.body === "string") return raw.body;
  if (typeof raw.data === "string") return raw.data;
  if (typeof raw.content === "string") return raw.content;
  if (typeof raw.responseText === "string") return raw.responseText;
  if (typeof raw.text === "string") return raw.text;
  return JSON.stringify(raw);
}

export default class extends Extension {
  async getPage(url, referer) {
    const target = absolute(url);
    const raw = await this.request("", {
      headers: {
        "Miru-Url": target,
        "Referer": referer || BASE + "/",
        "Accept": "text/html,application/xhtml+xml,application/json;q=0.9,*/*;q=0.8",
        "User-Agent": "Mozilla/5.0"
      },
      connectTimeoutMs: 4000,
      receiveTimeoutMs: 7000,
      sendTimeoutMs: 4000
    });
    return responseToText(raw);
  }

  async latest(page) {
    // MonosChinos pagina el catálogo con ?p= (no con ?page=).
    // Su catálogo completo usa 187 páginas; JiruHub las recorre llamando latest(1), latest(2), etc.
    const p = Math.max(1, parseInt(page, 10) || 1);
    try {
      const html = await this.getPage(BASE + "/animes?p=" + p);
      return parseCards(html);
    } catch (error) {
      console.log("[MonosChinos] latest:", String(error));
      return [];
    }
  }

  async search(kw, page) {
    // La búsqueda utiliza el mismo parámetro de paginación ?p=.
    const query = String(kw || "").trim();
    if (!query) return [];
    const p = Math.max(1, parseInt(page, 10) || 1);

    try {
      const html = await this.getPage(
        BASE + "/buscar?q=" + encodeURIComponent(query) + "&p=" + p
      );
      return parseCards(html);
    } catch (error) {
      console.log("[MonosChinos] search:", String(error));
      return [];
    }
  }

  async detail(url) {
    try {
      const animeUrl = absolute(url);
      const html = await this.getPage(animeUrl);

      const titleMatch = html.match(/<h1\b[^>]*>([\s\S]*?)<\/h1>/i) ||
        html.match(/<meta\s+property=["']og:title["']\s+content=["']([^"']+)/i);
      const imageMatch = html.match(/<meta\s+property=["']og:image["']\s+content=["']([^"']+)/i);
      const descriptionMatch = html.match(/<meta\s+name=["']description["']\s+content=["']([^"']*)/i);
      const ajaxMatch = html.match(/data-ajax=["']([^"']+)["']/i);

      const title = titleMatch ? stripTags(titleMatch[1]) : "Anime";
      const cover = imageMatch ? absolute(imageMatch[1]) : "";
      const desc = descriptionMatch ? decodeHTML(descriptionMatch[1]) : "";
      let episodes = [];

      if (ajaxMatch) {
        const ajaxUrl = absolute(ajaxMatch[1]);
        const firstResponse = await this.getPage(ajaxUrl, animeUrl);
        let firstData = null;
        try { firstData = JSON.parse(firstResponse); } catch (_) {}

        if (firstData && firstData.paginate_url) {
          const secondUrl = absolute(firstData.paginate_url);
          const secondResponse = await this.getPage(secondUrl, ajaxUrl);
          let secondData = null;
          try { secondData = JSON.parse(secondResponse); } catch (_) {}

          if (secondData && Array.isArray(secondData.caps)) {
            episodes = secondData.caps.map(ep => ({
              name: "Episodio " + ep.episodio,
              url: absolute(ep.url)
            }));
          }
        }
      }

      if (episodes.length === 0) {
        const episodeLinks = html.matchAll(/<a\b[^>]*href=["']([^"']*\/ver\/[^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi);
        for (const ep of episodeLinks) {
          const epUrl = absolute(ep[1]);
          const epName = stripTags(ep[2]) || "Episodio " + (episodes.length + 1);
          if (!episodes.some(item => item.url === epUrl)) {
            episodes.push({ name: epName, url: epUrl });
          }
        }
      }

      return {
        title,
        cover,
        desc,
        episodes: [{ title: "Capítulos", urls: episodes }]
      };
    } catch (error) {
      console.log("[MonosChinos] detail:", String(error));
      return {
        title: "Error al cargar",
        cover: "",
        desc: "No se pudo obtener la información del anime.",
        episodes: []
      };
    }
  }

  extractMedia(html) {
    const source = String(html || "")
      .replace(/\\u0026/gi, "&")
      .replace(/\\\//g, "/")
      .replace(/&amp;/gi, "&")
      .replace(/\\x3a/gi, ":")
      .replace(/\\x2f/gi, "/");

    const candidates = [];
    const add = (value) => {
      if (!value) return;
      let url = String(value).trim();
      url = url.replace(/^['"`]+|['"`,;]+$/g, "");
      url = url.replace(/\\u0026/gi, "&").replace(/\\\//g, "/");
      url = decodeHTML(url);
      if (/^https?:\/\//i.test(url) && !candidates.includes(url)) {
        candidates.push(url);
      }
    };

    // Sources declarados por video.js, JWPlayer y reproductores HTML5.
    const patterns = [
      /(?:file|src|source|hls|url)\s*[:=]\s*["'`]((?:https?:)?\/\/[^"'`\s<>]+\.(?:m3u8|mp4)(?:\?[^"'`\s<>]*)?)["'`]/gi,
      /["'`]((?:https?:)?\/\/[^"'`\s<>]+\.(?:m3u8|mp4)(?:\?[^"'`\s<>]*)?)["'`]/gi,
      /<source\b[^>]*src=["']([^"']+)["'][^>]*>/gi,
      /<video\b[^>]*src=["']([^"']+)["'][^>]*>/gi
    ];

    for (const pattern of patterns) {
      let match;
      while ((match = pattern.exec(source)) !== null) {
        const value = match[1] || "";
        add(value.startsWith("//") ? "https:" + value : value);
      }
    }

    for (const url of candidates) {
      const clean = url.toLowerCase().split(/[?#]/)[0];
      if (clean.endsWith(".m3u8")) return { type: "hls", url };
      if (clean.endsWith(".mp4")) return { type: "mp4", url };
    }

    return null;
  }

  extractFrames(html, baseUrl) {
    const frames = [];
    const source = String(html || "");
    const patterns = [
      /<iframe\b[^>]*src=["']([^"']+)["']/gi,
      /(?:embed|iframe|player)(?:Url|URL|Src|src)?\s*[:=]\s*["'`]((?:https?:)?\/\/[^"'`\s<>]+)["'`]/gi
    ];

    for (const pattern of patterns) {
      let match;
      while ((match = pattern.exec(source)) !== null) {
        let value = decodeHTML(match[1]).replace(/\\\//g, "/");
        if (value.startsWith("//")) value = "https:" + value;
        else if (value.startsWith("/")) {
          const origin = String(baseUrl).match(/^(https?:\/\/[^/]+)/i);
          if (origin) value = origin[1] + value;
        }
        if (/^https?:\/\//i.test(value) && !frames.includes(value)) {
          frames.push(value);
        }
      }
    }
    return frames;
  }

  async resolveMediaPage(startUrl, referer, depth) {
    const level = depth || 0;
    if (level > 3) return null;

    const html = await this.getPage(startUrl, referer);
    const media = this.extractMedia(html);
    if (media) return media;

    const frames = this.extractFrames(html, startUrl);
    for (const frameUrl of frames) {
      // Evita volver al mismo reproductor o a la página de origen.
      if (frameUrl === startUrl || frameUrl === referer) continue;
      try {
        const found = await this.resolveMediaPage(frameUrl, startUrl, level + 1);
        if (found) return found;
      } catch (error) {
        console.log("[MonosChinos] No se pudo resolver iframe:", frameUrl, String(error));
      }
    }

    return null;
  }


  async requestRemote(url, options) {
    const opts = options || {};
    const headers = Object.assign({
      "Miru-Url": url,
      "Accept": "*/*",
      "Accept-Language": "en-US,en;q=0.9",
      "Cache-Control": "no-cache",
      "Pragma": "no-cache",
      "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36"
    }, opts.headers || {});

    const requestOptions = {
      headers,
      connectTimeoutMs: opts.connectTimeoutMs || 4000,
      receiveTimeoutMs: opts.receiveTimeoutMs || 8000,
      sendTimeoutMs: opts.sendTimeoutMs || 4000
    };
    if (opts.method) requestOptions.method = opts.method;
    if (opts.body !== undefined) {
      requestOptions.body = typeof opts.body === "string"
        ? opts.body
        : JSON.stringify(opts.body);
    }

    const raw = await this.request("", requestOptions);
    return responseToText(raw);
  }

  async requestRemoteJSON(url, options) {
    const text = await this.requestRemote(url, options);
    try {
      return JSON.parse(text);
    } catch (error) {
      const preview = String(text || "").slice(0, 220).replace(/\s+/g, " ");
      throw new Error("Respuesta no JSON desde " + url + ": " + preview);
    }
  }

  bytesToBase64Url(bytes) {
    const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    let output = "";
    for (let i = 0; i < bytes.length; i += 3) {
      const a = bytes[i];
      const hasB = i + 1 < bytes.length;
      const hasC = i + 2 < bytes.length;
      const b = hasB ? bytes[i + 1] : 0;
      const c = hasC ? bytes[i + 2] : 0;
      output += alphabet[(a >> 2) & 63];
      output += alphabet[((a & 3) << 4) | (b >> 4)];
      if (hasB) output += alphabet[((b & 15) << 2) | (c >> 6)];
      if (hasC) output += alphabet[c & 63];
    }
    return output;
  }

  base64UrlToBytes(value) {
    const input = String(value || "").replace(/-/g, "+").replace(/_/g, "/");
    const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    const output = [];
    let buffer = 0;
    let bits = 0;
    for (let i = 0; i < input.length; i++) {
      const ch = input.charAt(i);
      if (ch === "=") break;
      const index = alphabet.indexOf(ch);
      if (index < 0) continue;
      buffer = (buffer << 6) | index;
      bits += 6;
      if (bits >= 8) {
        bits -= 8;
        output.push((buffer >> bits) & 255);
      }
    }
    return new Uint8Array(output);
  }

  rawEcdsaToDer(raw) {
    const bytes = raw instanceof Uint8Array ? raw : new Uint8Array(raw);
    if (bytes.length !== 64) throw new Error("Firma ECDSA inesperada: " + bytes.length + " bytes");

    const integer = (part) => {
      let start = 0;
      while (start < part.length - 1 && part[start] === 0) start++;
      let body = Array.from(part.slice(start));
      if (body[0] & 128) body.unshift(0);
      return [2, body.length].concat(body);
    };

    const r = integer(bytes.slice(0, 32));
    const s = integer(bytes.slice(32, 64));
    const body = r.concat(s);
    return new Uint8Array([48, body.length].concat(body));
  }

  async createByseFingerprint() {
    const cryptoApi = typeof globalThis !== "undefined" ? globalThis.crypto : null;
    if (!cryptoApi || !cryptoApi.subtle || !cryptoApi.subtle.generateKey) {
      throw new Error("JiruHub no ofrece WebCrypto para autenticar el servidor Filemoon.");
    }

    const randomHash = () => {
      const bytes = new Uint8Array(32);
      cryptoApi.getRandomValues(bytes);
      return this.bytesToBase64Url(bytes);
    };

    const client = {
      user_agent: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/146.0.0.0 Safari/537.36",
      pixel_ratio: 1,
      screen_width: 1920,
      screen_height: 1080,
      color_depth: 24,
      languages: ["en-US", "en"],
      timezone: "America/New_York",
      hardware_concurrency: 8,
      touch_points: 0,
      webgl_vendor: "Google Inc. (Intel)",
      webgl_renderer: "ANGLE (Intel, Intel(R) UHD Graphics 630, OpenGL 4.5)",
      canvas_hash: randomHash(),
      audio_hash: randomHash(),
      webgl_params_hash: randomHash(),
      fonts_hash: randomHash(),
      codecs_hash: randomHash(),
      media_devices: "ai0ao0vi0",
      pointer_type: "fine,hover",
      extra: { vendor: "", appVersion: "5.0 (X11)" }
    };

    const pair = await cryptoApi.subtle.generateKey(
      { name: "ECDSA", namedCurve: "P-256" },
      true,
      ["sign", "verify"]
    );
    const publicJwk = await cryptoApi.subtle.exportKey("jwk", pair.publicKey);
    return {
      keyPair: pair,
      client,
      publicKey: {
        alg: "ES256",
        crv: "P-256",
        ext: true,
        key_ops: ["verify"],
        kty: "EC",
        x: publicJwk.x,
        y: publicJwk.y
      }
    };
  }

  async solveBysePow(nonce, difficulty, maxIterations) {
    const target = Math.max(0, Math.min(32, Number(difficulty) || 0));
    const max = Number(maxIterations) || 500000;
    if (target === 0) return "0";

    const mask = 511;
    const initConst = 2654435761;
    const finalConst = 2246822519;
    const buffer = new Uint32Array(512);

    const rotl = (value, shift) => ((value << shift) | (value >>> (32 - shift))) >>> 0;

    for (let counter = 0; counter <= max; counter++) {
      const input = String(nonce) + ":" + String(counter);
      let s0 = 1779033703;
      let s1 = 3144134277;
      let s2 = 1013904242;
      let s3 = 2773480762;

      const mix = () => {
        s0 = (s0 + s1) >>> 0;
        s3 = rotl((s3 ^ s0) >>> 0, 16);
        s2 = (s2 + s3) >>> 0;
        s1 = rotl((s1 ^ s2) >>> 0, 12);
        s0 = (s0 + s1) >>> 0;
        s3 = rotl((s3 ^ s0) >>> 0, 8);
        s2 = (s2 + s3) >>> 0;
        s1 = rotl((s1 ^ s2) >>> 0, 7);
      };

      for (let i = 0; i < input.length; i++) {
        s0 = (s0 + (input.charCodeAt(i) & 255)) >>> 0;
        s0 = rotl(s0, 7);
        mix();
      }
      for (let i = 0; i < 8; i++) mix();
      for (let i = 0; i < 512; i++) {
        mix();
        buffer[i] = (s0 ^ s2) >>> 0;
      }

      for (let round = 0; round < 2; round++) {
        for (let i = 0; i < 512; i++) {
          const a = buffer[i] & mask;
          let c = (buffer[i] + buffer[a]) >>> 0;
          c = rotl(c, 13);
          c = (c ^ Math.imul(buffer[(i + 1) & mask], initConst)) >>> 0;
          buffer[i] = c;
          s0 = (s0 ^ c) >>> 0;
          mix();
        }
      }

      mix();
      let out = s0;
      for (let i = 0; i < 64; i++) {
        const d = buffer[i];
        out = (out + d) >>> 0;
        out = rotl(out, 5);
        out = (out ^ Math.imul(d, finalConst)) >>> 0;
      }
      out = (out ^ s2) >>> 0;
      if (Math.clz32(out) >= target) return String(counter);
      // Cede el hilo periódicamente para que JiruHub no se congele mientras calcula.
      if ((counter & 255) === 255 && typeof setTimeout === "function") {
        await new Promise(resolve => setTimeout(resolve, 0));
      }
    }

    throw new Error("No se pudo resolver la prueba PoW (dificultad " + target + ", límite " + max + ").");
  }

  async attestByse(origin, serverUrl, episodeUrl) {
    const challengeUrl = origin + "/api/videos/access/challenge";
    const challenge = await this.requestRemoteJSON(challengeUrl, {
      method: "POST",
      headers: { "Content-Type": "application/json", "Referer": serverUrl, "Origin": origin },
      body: {}
    });
    if (!challenge || !challenge.challenge_id || !challenge.nonce) {
      throw new Error("Filemoon no devolvió el desafío de acceso esperado.");
    }

    const fingerprint = await this.createByseFingerprint();
    const nonceBytes = typeof TextEncoder !== "undefined"
      ? new TextEncoder().encode(String(challenge.nonce))
      : new Uint8Array(Array.from(String(challenge.nonce)).map(ch => ch.charCodeAt(0)));
    const rawSignature = new Uint8Array(await globalThis.crypto.subtle.sign(
      { name: "ECDSA", hash: "SHA-256" },
      fingerprint.keyPair.privateKey,
      nonceBytes
    ));
    const signature = this.bytesToBase64Url(this.rawEcdsaToDer(rawSignature));

    const attest = await this.requestRemoteJSON(origin + "/api/videos/access/attest", {
      method: "POST",
      headers: { "Content-Type": "application/json", "Referer": serverUrl, "Origin": origin },
      body: {
        viewer_id: "",
        device_id: "",
        challenge_id: challenge.challenge_id,
        nonce: challenge.nonce,
        signature,
        public_key: fingerprint.publicKey,
        client: fingerprint.client,
        storage: {},
        attributes: { entropy: "low" }
      }
    });

    if (!attest || !attest.token || !attest.viewer_id || !attest.device_id) {
      throw new Error("Filemoon rechazó la verificación de identidad del reproductor.");
    }

    const fp = {
      token: attest.token,
      viewer_id: attest.viewer_id,
      device_id: attest.device_id,
      confidence: Number(attest.confidence) || 0
    };

    const embedOrigin = (String(episodeUrl).match(/^https?:\/\/([^/]+)/i) || [])[1] || "monoschinos.st";
    return {
      fingerprint: fp,
      headers: {
        "Cookie": "byse_viewer_id=" + attest.viewer_id + "; byse_device_id=" + attest.device_id,
        "X-Embed-Origin": embedOrigin,
        "X-Embed-Referer": episodeUrl,
        "X-Embed-Parent": episodeUrl,
        "Referer": serverUrl,
        "Origin": origin
      }
    };
  }

  async decryptBysePlayback(encrypted) {
    if (!encrypted || !Array.isArray(encrypted.key_parts) || !encrypted.key_parts.length) {
      throw new Error("Filemoon devolvió una fuente sin datos cifrados.");
    }
    const cryptoApi = typeof globalThis !== "undefined" ? globalThis.crypto : null;
    if (!cryptoApi || !cryptoApi.subtle) throw new Error("Este entorno no permite descifrar el reproductor Filemoon.");

    let keyParts = encrypted.key_parts;
    const version = parseInt(encrypted.version, 10);
    if (Number.isFinite(version) && version >= 1 && version <= 20) {
      const left = version;
      const right = 31 - version;
      if (left >= 1 && right >= 1 && left <= keyParts.length && right <= keyParts.length) {
        keyParts = [keyParts[left - 1], keyParts[right - 1]];
      }
    }

    const chunks = keyParts.map(part => this.base64UrlToBytes(part));
    let keyLength = 0;
    for (const chunk of chunks) keyLength += chunk.length;
    const key = new Uint8Array(keyLength);
    let offset = 0;
    for (const chunk of chunks) { key.set(chunk, offset); offset += chunk.length; }

    const iv = this.base64UrlToBytes(encrypted.iv);
    const payload = this.base64UrlToBytes(encrypted.payload);
    if (key.length !== 32) throw new Error("La clave AES de Filemoon tiene un tamaño inesperado: " + key.length + " bytes.");

    const cryptoKey = await cryptoApi.subtle.importKey("raw", key, { name: "AES-GCM" }, false, ["decrypt"]);
    const clear = await cryptoApi.subtle.decrypt({ name: "AES-GCM", iv }, cryptoKey, payload);
    const decoder = typeof TextDecoder !== "undefined" ? new TextDecoder() : null;
    const text = decoder ? decoder.decode(clear) : String.fromCharCode.apply(null, Array.from(new Uint8Array(clear)));
    return JSON.parse(text);
  }

  async resolveBysekoze(serverUrl, episodeUrl) {
    const codeMatch = String(serverUrl).match(/\/(?:e|d)\/([A-Za-z0-9_-]+)/i);
    if (!codeMatch) throw new Error("No pude identificar el código del video Filemoon.");
    const mediaId = codeMatch[1];
    const hostMatch = String(serverUrl).match(/^(https?:\/\/[^/]+)/i);
    if (!hostMatch) throw new Error("La dirección de Filemoon no tiene un dominio válido.");
    const origin = hostMatch[1];
    const auth = await this.attestByse(origin, serverUrl, episodeUrl);
    const baseHeaders = Object.assign({ "Content-Type": "application/json" }, auth.headers);

    // Byse/Filemoon usa el challenge PoW de reproducción para embeds externos.
    // Seguimos el mismo flujo que su extractor de referencia: captcha -> verify -> playback.
    const captcha = await this.requestRemoteJSON(
      origin + "/api/videos/" + encodeURIComponent(mediaId) + "/embed/captcha",
      { method: "POST", headers: baseHeaders, body: { fingerprint: auth.fingerprint } }
    );
    if (!captcha || !captcha.pow_nonce || !captcha.pow_token) {
      throw new Error("Filemoon no entregó los datos de la prueba antiabuso.");
    }
    const difficulty = Number(captcha.pow_difficulty) || 0;
    const solution = await this.solveBysePow(captcha.pow_nonce, difficulty, 2000000);
    const verify = await this.requestRemoteJSON(
      origin + "/api/videos/" + encodeURIComponent(mediaId) + "/embed/captcha/verify",
      {
        method: "POST",
        headers: baseHeaders,
        body: {
          pow_token: captcha.pow_token,
          solution,
          fingerprint: auth.fingerprint
        }
      }
    );
    if (!verify || verify.status !== "ok" || !verify.token) {
      throw new Error("Filemoon no aceptó la prueba de reproducción (" + ((verify && verify.status) || "sin estado") + ").");
    }
    const captchaToken = verify.token;

    const playbackHeaders = Object.assign({}, baseHeaders);
    if (captchaToken) playbackHeaders["X-Captcha-Token"] = captchaToken;
    const playback = await this.requestRemoteJSON(
      origin + "/api/videos/" + encodeURIComponent(mediaId) + "/embed/playback",
      {
        method: "POST",
        headers: playbackHeaders,
        body: { fingerprint: auth.fingerprint }
      }
    );

    const decrypted = await this.decryptBysePlayback(playback && playback.playback);
    const sources = Array.isArray(decrypted.sources) ? decrypted.sources : [];
    const subtitles = (Array.isArray(decrypted.tracks) ? decrypted.tracks : [])
      .map(track => ({
        title: track.label || track.language || "Subtítulos",
        url: track.url || track.file || ""
      }))
      .filter(track => /^https?:\/\//i.test(track.url));

    const playable = sources.map(source => {
      const mediaUrl = source.url || source.file || "";
      const mime = String(source.mime_type || source.mimeType || source.type || "").toLowerCase();
      const path = mediaUrl.toLowerCase().split(/[?#]/)[0];
      let type = "";
      if (path.endsWith(".m3u8") || mime.includes("mpegurl") || mime.includes("x-mpegurl")) type = "hls";
      else if (path.endsWith(".mp4") || mime.includes("video/mp4")) type = "mp4";
      return { url: mediaUrl, type, label: source.label || source.quality || "" };
    }).filter(source => /^https?:\/\//i.test(source.url) && source.type);

    const selected = playable.find(source => source.type === "hls") || playable.find(source => source.type === "mp4");
    if (!selected) throw new Error("Filemoon respondió, pero no publicó una fuente HLS/MP4 compatible.");

    return {
      type: selected.type,
      url: selected.url,
      headers: { "Referer": origin + "/", "Origin": origin },
      subtitles
    };
  }

  async watch(url) {
    const episodeUrl = absolute(url);

    try {
      const html = await this.getPage(episodeUrl, BASE + "/");
      const encodedPlayers = [];
      const playerRe = /data-player\s*=\s*(["'])(.*?)\1/gi;
      let match;

      while ((match = playerRe.exec(html)) !== null) {
        const encoded = match[2].trim();
        const serverUrl = decodeBase64(encoded);
        if (!/^https?:\/\//i.test(serverUrl)) continue;
        if (!encodedPlayers.some(item => item.encoded === encoded)) {
          encodedPlayers.push({ encoded, url: serverUrl });
        }
      }

      if (encodedPlayers.length === 0) {
        const pageTitle = (html.match(/<title[^>]*>([\s\S]*?)<\/title>/i) || [])[1] || "sin título";
        throw new Error(
          "No se encontraron servidores en el HTML del episodio. Título recibido: " +
          stripTags(pageTitle) + ". Revisa si MonosChinos devolvió una página de bloqueo."
        );
      }

      const playerDiv = html.match(/<div\b[^>]*class=["'][^"']*\bplayer\b[^"']*["'][^>]*>/i);
      const keyEncoded = playerDiv ? getAttr(playerDiv[0], "data-key") : "";
      const playerPrefix = keyEncoded
        ? decodeBase64(keyEncoded)
        : BASE + "/reproductor?url=";

      // Primero probar reproductores que suelen exponer el archivo con una
      // petición sencilla. Filemoon/Byse requiere varios pasos y PoW, así que
      // se deja como respaldo si no hay un enlace rápido disponible.
      const byseServer = encodedPlayers.find(item => /bysekoze|filemoon/i.test(item.url));
      const isQuickEmbed = item =>
        /mp4upload|savefiles|mixdrop|voe|doodstream|luluvdo/i.test(item.url);
      const directCandidates = encodedPlayers.filter(
        item => !/bysekoze|filemoon/i.test(item.url) && isQuickEmbed(item)
      );
      const otherCandidates = encodedPlayers.filter(
        item => !/bysekoze|filemoon/i.test(item.url) && !isQuickEmbed(item)
      );
      const resolveCandidate = async server => {
        try {
          const resolved = await this.resolveMediaPage(server.url, episodeUrl, 0);
          if (resolved && (resolved.type === "hls" || resolved.type === "mp4")) {
            return {
              type: resolved.type,
              url: resolved.url,
              headers: { "Referer": server.url },
              subtitles: []
            };
          }
        } catch (error) {
          console.log("[MonosChinos] Falló servidor:", server.url, String(error));
        }
        return null;
      };

      for (const server of directCandidates) {
        const resolved = await resolveCandidate(server);
        if (resolved) return resolved;
      }

      let byseError = "";
      if (byseServer) {
        try {
          const resolved = await this.resolveBysekoze(byseServer.url, episodeUrl);
          if (resolved && (resolved.type === "hls" || resolved.type === "mp4")) return resolved;
        } catch (error) {
          byseError = String(error);
          console.log("[MonosChinos] Bysekoze no pudo resolverse:", byseError);
        }
      }

      for (const server of otherCandidates) {
        const resolved = await resolveCandidate(server);
        if (resolved) return resolved;
      }

      throw new Error(
        "No se pudo obtener un video HLS/MP4 para JiruHub. " +
        (byseError ? "Error de Filemoon/Bysekoze: " + byseError + " " : "") +
        "Los otros servidores siguen siendo páginas embebidas y JiruHub no puede reproducirlas como video directo. " +
        "Servidores encontrados: " + encodedPlayers.map(item => item.url).join(", ")
      );
    } catch (error) {
      console.log("[MonosChinos] watch:", String(error));
      throw new Error("MonosChinos: " + String(error));
    }
  }}
