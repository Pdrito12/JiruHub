// ==JiruHubExtension==
// @name         AniGoGo
// @version      v0.0.4
// @author       OshekharO
// @lang         en
// @license      MIT
// @icon         https://anilist.co/img/icons/apple-touch-icon.png
// @package      ani.gogo
// @type         bangumi
// @webSite      https://animex.one
// ==/JiruHubExtension==

const ANIGOGO_UA =
  "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0.0.0 Safari/537.36";

export default class extends Extension {
  async req(url, options = {}) {
    const headers = {
      "User-Agent": ANIGOGO_UA,
      Origin: "https://animex.one",
      Referer: "https://animex.one/",
      ...(options.headers || {}),
      "Miru-Url": url,
    };
    return this.request("", {
      ...options,
      headers,
    });
  }

  async latest(page) {
    const p = page || 1;
    let res = null;
    try {
      res = await this.req(`https://graphql.animex.one/api/recent?page=${p}`);
    } catch (e) {
      res = null;
    }
    const results = (res && res.results) || [];
    return results.map((item) => {
      const title =
        item.titleEnglish || item.titleRomaji || item.titleNative || "";
      const cover =
        (item.coverImage &&
          (item.coverImage.extraLarge || item.coverImage.large)) ||
        "";
      return {
        title,
        url: item.id.toString(),
        cover,
      };
    });
  }

  async search(kw, page) {
    const query = `
      query FastSearch($query: String, $limit: Int) {
        catalogAnime(filter: { query: $query }, limit: $limit) {
          items {
            id
            anilistId
            titleEnglish
            titleRomaji
            coverImage
          }
        }
      }
    `;
    const res = await this.req("https://graphql.animex.one/graphql", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
      },
      data: {
        query,
        variables: {
          query: kw,
          limit: 15,
        },
      },
    });

    const items = (res && res.data && res.data.catalogAnime && res.data.catalogAnime.items) || [];
    return items.map((item) => {
      const title = item.titleEnglish || item.titleRomaji || item.id || "N/A";
      let coverObj = item.coverImage || {};
      if (typeof coverObj === "string") {
        try {
          coverObj = JSON.parse(coverObj);
        } catch (e) {
          coverObj = {};
        }
      }
      const cover =
        coverObj.extraLarge || coverObj.large || coverObj.medium || "";
      return {
        title,
        url: item.id.toString(),
        cover,
      };
    });
  }

  async detail(url) {
    const animeId = url;
    let title = animeId;
    let cover = "";
    let desc = "";

    try {
      const query = `
        query GetAnime($id: String!) {
          anime(id: $id) {
            id
            titleEnglish
            titleRomaji
            coverImage
            description
          }
        }
      `;
      const infoRes = await this.req("https://graphql.animex.one/graphql", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
        },
        data: {
          query,
          variables: { id: animeId },
        },
      });
      const item = infoRes && infoRes.data && infoRes.data.anime;
      if (item) {
        title = item.titleEnglish || item.titleRomaji || animeId;
        let coverObj = item.coverImage || {};
        if (typeof coverObj === "string") {
          try {
            coverObj = JSON.parse(coverObj);
          } catch (e) {
            coverObj = {};
          }
        }
        cover = coverObj.extraLarge || coverObj.large || coverObj.medium || "";
        desc = item.description || "";
      }
    } catch (e) {
      // Fallback: seguimos con los episodios
    }

    let episodeUrls = [];
    try {
      const epRes = await this.req(
        `https://pp.animex.one/rest/api/episodes?id=${encodeURIComponent(animeId)}`
      );
      if (Array.isArray(epRes) && epRes.length > 0) {
        episodeUrls = epRes.map((ep) => {
          const epNum = ep.number;
          const titles = ep.titles || {};
          const epTitle =
            titles.en || titles["x-jat"] || titles.ja || `Episode ${epNum}`;
          return {
            name: `Ep ${epNum}: ${epTitle}`,
            url: `${animeId};${epNum}`,
          };
        });
      }
    } catch (e) {
      // Fallback: al menos el episodio 1
    }

    if (episodeUrls.length === 0) {
      episodeUrls = [
        {
          name: "Episode 1",
          url: `${animeId};1`,
        },
      ];
    }

    return {
      title,
      cover,
      desc,
      episodes: [
        {
          title: "Episodes",
          urls: episodeUrls,
        },
      ],
    };
  }

  async watch(url) {
    const parts = url.split(";");
    const animeId = parts[0];
    const epNum = parts[1] || "1";

    let serverRes = null;
    try {
      serverRes = await this.req(
        `https://pp.animex.one/rest/api/servers?id=${encodeURIComponent(
          animeId
        )}&epNum=${encodeURIComponent(epNum)}`
      );
    } catch (e) {
      serverRes = null;
    }

    const types = [];
    if (serverRes && Array.isArray(serverRes.subProviders) && serverRes.subProviders.length > 0) {
      types.push({ type: "sub", list: serverRes.subProviders });
    }
    if (serverRes && Array.isArray(serverRes.dubProviders) && serverRes.dubProviders.length > 0) {
      types.push({ type: "dub", list: serverRes.dubProviders });
    }
    if (types.length === 0) {
      types.push({ type: "sub", list: [{ id: "nero" }, { id: "beep" }] });
    }

    // Se prueban los proveedores en orden (primero el predeterminado). Algunos
    // devuelven URLs cifradas que el reproductor no puede abrir; se saltan.
    for (const t of types) {
      const providers = t.list
        .slice()
        .sort((a, b) => (b.default ? 1 : 0) - (a.default ? 1 : 0));
      for (const prov of providers) {
        try {
          const sourcesRes = await this.req(
            `https://pp.animex.one/rest/api/sources?id=${encodeURIComponent(
              animeId
            )}&epNum=${encodeURIComponent(epNum)}&type=${t.type}&providerId=${encodeURIComponent(
              prov.id
            )}`
          );
          const sources = (sourcesRes && sourcesRes.sources) || [];
          const direct = sources.find(
            (s) => s && typeof s.url === "string" && /^https?:\/\//i.test(s.url)
          );
          if (!direct) continue;
          const subtitles = ((sourcesRes && sourcesRes.tracks) || [])
            .filter(
              (tr) =>
                tr &&
                typeof tr.url === "string" &&
                /^https?:\/\//i.test(tr.url) &&
                (!tr.kind || tr.kind === "captions" || tr.kind === "subtitles")
            )
            .map((tr) => ({
              title: tr.label || tr.lang || "Subtitle",
              url: tr.url,
            }));
          return {
            type: "hls",
            url: direct.url,
            headers: {
              "User-Agent": ANIGOGO_UA,
              Referer: "https://animex.one/",
              Origin: "https://animex.one",
            },
            subtitles,
          };
        } catch (e) {
          // Probamos el siguiente proveedor
        }
      }
    }
    throw new Error("No se encontró un servidor de video disponible");
  }
}
