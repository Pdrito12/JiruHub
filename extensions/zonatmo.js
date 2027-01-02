// ==MiruExtension==
// @name         ZonaTMO
// @version      v0.1.7
// @author       YeaniFlix
// @lang         es
// @license      MIT
// @package      zonatmo
// @type         manga
// @icon         https://zonatmo.org/favicon/apple-touch-icon.png
// @webSite      https://zonatmo.org
// @nsfw         false
// ==/MiruExtension==

export default class extends Extension {
  constructor() {
    super();
    this.siteUrl = "https://zonatmo.org";
    // Catálogo general: el contenido +18 se ofrece en una extensión aparte.
  }

  async req(targetUrl) {
    return await this.request("", {
      headers: {
        "Miru-Url": targetUrl,
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Referer": "https://zonatmo.org/",
        "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8",
        "Accept-Language": "es-ES,es;q=0.9"
      }
    });
  }

  isAdultCard(cardHtml) {
    return (
      cardHtml.includes("book-meta-mature") ||
      cardHtml.includes("Contenido para mayores de 18") ||
      cardHtml.includes(">+18<") ||
      cardHtml.includes(">+19<") ||
      cardHtml.includes('data-zt-adult="1"')
    );
  }

  parseCards(html) {
    const cards = [];
    const cardRegex = /<div[^>]*class="[^"]*element[^"]*"[\s\S]*?<a[^>]+href="([^"]+)"[\s\S]*?<\/a>\s*<\/div>/gi;
    let match;

    while ((match = cardRegex.exec(html)) !== null) {
      const cardHtml = match[0];
      const url = match[1];

      // El catálogo general nunca incluye obras +18.
      if (this.isAdultCard(cardHtml)) {
        continue;
      }

      // Título
      const titleMatch = cardHtml.match(/<h4[^>]*title="([^"]+)"/i) || cardHtml.match(/<h4[^>]*>([\s\S]*?)<\/h4>/i);
      const rawTitle = titleMatch ? (titleMatch[1] || titleMatch[2]).replace(/<[^>]+>/g, "").trim() : "";
      if (!rawTitle) {
        continue;
      }

      // Tipo de obra
      const typeMatch = cardHtml.match(/<span[^>]*class="[^"]*book-type[^"]*"[^>]*>([\s\S]*?)<\/span>/i);
      const rawType = typeMatch ? typeMatch[1].replace(/<[^>]+>/g, "").trim().toUpperCase() : "MANGA";

      // Portada
      const coverMatch = cardHtml.match(/data-bg="([^"]+)"/i) || cardHtml.match(/src="([^"]+)"/i);
      const cover = coverMatch ? coverMatch[1] : "";

      // Estado
      const statusMatch = cardHtml.match(/<span[^>]*class="[^"]*book-meta-status[^"]*"[^>]*>([\s\S]*?)<\/span>/i);
      const status = statusMatch ? statusMatch[1].replace(/<[^>]+>/g, "").trim() : "";

      // Identificación de categoría original
      let typeLabel = "Manga";
      if (rawType.includes("NOVEL")) {
        typeLabel = "Novela";
      } else if (rawType.includes("MANHWA")) {
        typeLabel = "Manhwa";
      } else if (rawType.includes("MANHUA")) {
        typeLabel = "Manhua";
      } else if (rawType.includes("ONE_SHOT")) {
        typeLabel = "One Shot";
      }

      // Etiqueta visible en el título
      let displayTitle = "";
      if (typeLabel === "Novela") {
        displayTitle = `[Novela] ${rawTitle}`;
      } else if (typeLabel === "Manhwa") {
        displayTitle = `[Manhwa] ${rawTitle}`;
      } else {
        displayTitle = `[${typeLabel}] ${rawTitle}`;
      }

      cards.push({
        title: displayTitle,
        url: url,
        cover: cover,
        update: status ? `${typeLabel} • ${status}` : typeLabel
      });
    }

    return cards;
  }

  async createFilter() {
    return {
      type: {
        title: "Tipo de contenido",
        max: 1,
        min: 0,
        default: "",
        options: {
          "": "Todos",
          "manga": "Manga",
          "manhwa": "Manhwa",
          "novel": "Novela",
          "manhua": "Manhua"
        }
      },
      order: {
        title: "Ordenar por",
        max: 1,
        min: 0,
        default: "recently_updated",
        options: {
          "recently_updated": "Actualizados",
          "likes_count": "Populares",
          "creation": "Nuevos",
          "alphabetically": "Alfabético"
        }
      },
      status: {
        title: "Estado",
        max: 1,
        min: 0,
        default: "",
        options: {
          "": "Todos",
          "ongoing": "En emisión",
          "completed": "Completado",
          "ended": "Finalizado",
          "hiatus": "En pausa"
        }
      },
      demography: {
        title: "Demografía",
        max: 1,
        min: 0,
        default: "",
        options: {
          "": "Todas",
          "shounen": "Shounen",
          "seinen": "Seinen",
          "shoujo": "Shoujo",
          "josei": "Josei",
          "kodomo": "Kodomo"
        }
      }
    };
  }

  async latest(page = 1, filter = null) {
    return this.search("", page, filter);
  }

  async search(kw, page = 1, filter = null) {
    const pageNum = page || 1;
    const type = filter?.type?.[0] || "";
    const order = filter?.order?.[0] || "recently_updated";
    const demography = filter?.demography?.[0] || "";
    const status = filter?.status?.[0] || "";

    let url = `${this.siteUrl}/biblioteca?order_item=${order}&order_dir=desc&page=${pageNum}`;
    if (kw && kw.trim()) {
      url += `&title=${encodeURIComponent(kw.trim())}`;
    }
    if (type) url += `&type=${encodeURIComponent(type)}`;
    if (demography) {
      url += `&demography=${encodeURIComponent(demography)}`;
    }
    if (status) url += `&status=${encodeURIComponent(status)}`;

    const res = await this.req(url);
    return this.parseCards(res);
  }

  async detail(url) {
    const res = await this.req(url);

    // El catálogo general no abre obras +18 (se ofrecen en ZonaTMO ADLT).
    if (
      /href="https:\/\/zonatmo\.org\/tag\/18"/i.test(res) ||
      /zt-hd__genre[^>]*>\s*\+18\s*</i.test(res)
    ) {
      throw new Error("Contenido +18 no disponible en este catálogo.");
    }

    // 1. Tags oficiales de la obra (solo informativos)
    const tags = [...res.matchAll(/href="https:\/\/zonatmo\.org\/tag\/[a-zA-Z0-9_\-]+"[^>]*>([\s\S]*?)<\/a>/gi)].map((m) =>
      m[1].replace(/<[^>]+>/g, "").trim()
    );

    // 2. Encabezado principal de la obra (excluyendo navbar y carruseles recomendados del footer)
    const headerMatch = res.match(/<div[^>]*class="[^"]*element-header-content-text[^"]*"[\s\S]*?<\/div>/i) ||
                        res.match(/<section[^>]*class="[^"]*element-header[^"]*"[\s\S]*?<\/section>/i);
    const headerHtml = headerMatch ? headerMatch[0] : "";

    // 3. Título de la obra
    const titleMatch = (headerHtml || res).match(/<h1[^>]*class="[^"]*element-title[^"]*"[^>]*>([\s\S]*?)<\/h1>/i) ||
                       (headerHtml || res).match(/<h1[^>]*>([\s\S]*?)<\/h1>/i);
    let title = titleMatch ? titleMatch[1].replace(/<small[\s\S]*?<\/small>/gi, "").replace(/<[^>]+>/g, "").trim() : "";

    if (!title) {
      throw new Error("No se pudo obtener el título de la obra.");
    }

    // 4. Identificación de tipo de contenido
    let typeLabel = "Manga";
    if (url.includes("/novel/")) {
      typeLabel = "Novela";
    } else if (url.includes("/manhwa/")) {
      typeLabel = "Manhwa";
    } else if (url.includes("/manhua/")) {
      typeLabel = "Manhua";
    } else {
      const typeBadge = (headerHtml || res).match(/<h1[^>]*class="[^"]*book-type[^"]*"[^>]*>([\s\S]*?)<\/h1>/i) ||
                        (headerHtml || res).match(/<span[^>]*class="[^"]*book-type[^"]*"[^>]*>([\s\S]*?)<\/span>/i);
      if (typeBadge) {
        const rawT = typeBadge[1].replace(/<[^>]+>/g, "").trim().toUpperCase();
        if (rawT.includes("NOVEL")) typeLabel = "Novela";
        else if (rawT.includes("MANHWA")) typeLabel = "Manhwa";
        else if (rawT.includes("MANHUA")) typeLabel = "Manhua";
      }
    }

    if (typeLabel === "Novela" && !title.startsWith("[Novela]")) {
      title = `[Novela] ${title}`;
    } else if (typeLabel === "Manhwa" && !title.startsWith("[Manhwa]")) {
      title = `[Manhwa] ${title}`;
    } else if (!title.startsWith(`[${typeLabel}]`)) {
      title = `[${typeLabel}] ${title}`;
    }

    // 5. Portada
    const coverMatch = (headerHtml || res).match(/<img[^>]+src=["'](https:\/\/zonatmo\.org\/storage\/[^"']+)["']/i) ||
                       (headerHtml || res).match(/<img[^>]+src=["'](https:\/\/storage\d*\.zonatmo\.org\/[^"']+)["']/i) ||
                       (headerHtml || res).match(/data-bg=["']([^"']+)["']/i);
    const cover = coverMatch ? coverMatch[1] : "";

    // 6. Sinopsis
    const descMatch = res.match(/<p[^>]*class="[^"]*element-description[^"]*"[^>]*>([\s\S]*?)<\/p>/i) ||
                      res.match(/<div[^>]*class="[^"]*synopsis[^"]*"[^>]*>([\s\S]*?)<\/div>/i);
    const rawDesc = descMatch ? descMatch[1].replace(/<[^>]+>/g, "").trim() : "";

    let infoHeader = `Tipo: ${typeLabel}`;
    if (typeLabel === "Manhwa") {
      infoHeader += "\n\n💡 Modo Webtoon: Para leer las tiras en ancho completo y sin bordes estrechos, toca la pantalla, abre Ajustes (⚙️) y selecciona 'Webtoon'.";
    }
    if (tags.length > 0) {
      infoHeader += `\nGéneros: ${tags.join(", ")}`;
    }

    // 7. Lista de capítulos
    const chapterItems = [...res.matchAll(/<li[^>]*class="[^"]*upload-link[^"]*"[^>]*>([\s\S]*?)<\/li>/gi)];
    const episodes = [];

    for (const ci of chapterItems) {
      const content = ci[1];
      const numMatch = content.match(/<span[^>]*class="[^"]*chapter-number[^"]*"[^>]*>([\s\S]*?)<\/span>/i);
      const name = numMatch ? numMatch[1].replace(/<[^>]+>/g, "").trim() : "";

      const linkMatch = content.match(/href="(https:\/\/zonatmo\.org\/view_uploads\/\d+)"/i);
      if (linkMatch) {
        episodes.push({
          name: name || `Capítulo ${episodes.length + 1}`,
          url: linkMatch[1]
        });
      }
    }
    // La web lista del capitulo mas nuevo al mas antiguo. La app recorre la
    // lista con siguiente/anterior, asi que se entrega en orden ascendente
    // (1 -> ultimo). Sin esto "siguiente" abria el capitulo anterior.
    episodes.sort((a, b) => {
      const number = (ep) => {
        const match = String(ep.name || "").match(/(\d+(?:[.,]\d+)?)/);
        const value = parseFloat(String(match ? match[1] : "").replace(",", "."));
        return Number.isFinite(value) ? value : Number.MAX_SAFE_INTEGER;
      };
      return number(a) - number(b);
    });

    return {
      title,
      cover,
      desc: `${infoHeader}\n\n${rawDesc}`,
      episodes: [
        {
          title: "Capítulos",
          urls: episodes
        }
      ]
    };
  }

  async watch(url) {
    const res = await this.req(url);

    const images = [];
    // Extracción de imágenes del capítulo (almacenamiento CDN ZonaTMO)
    const regex = /<img[^>]+(?:src|data-src)=["']([^"']*(?:storage\d*\.zonatmo\.org\/chapters\/[^"']+))["']/gi;
    let match;
    while ((match = regex.exec(res)) !== null) {
      const imgUrl = match[1];
      if (!images.includes(imgUrl)) {
        images.push(imgUrl);
      }
    }

    // Fallback: lectores con clase reader-image
    if (images.length === 0) {
      const fallbackRegex = /<img[^>]+class="[^"]*reader-image[^"]*"[^>]+(?:src|data-src)=["']([^"']+)["']/gi;
      while ((match = fallbackRegex.exec(res)) !== null) {
        const imgUrl = match[1];
        if (!images.includes(imgUrl)) {
          images.push(imgUrl);
        }
      }
    }

    return {
      urls: images,
      headers: {
        "Referer": "https://zonatmo.org/",
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
      }
    };
  }
}
