// ==JiruHubExtension==
// @name         Nhentai
// @version      v0.0.4
// @author       OshekharO
// @lang         all
// @license      MIT
// @package      nhentai.to
// @type         manga
// @icon         https://nhentai.to/favicon.ico
// @webSite      https://nhentai.to
// @nsfw         true
// ==/JiruHubExtension==

export default class extends Extension {
  async latest() {
    const res = await this.request("/");
    const bsxList = await this.querySelectorAll(res, "div.gallery");
    const novel = [];
    for (const element of bsxList) {
      const html = await element.content;
      const url = await this.getAttributeText(html, "a", "href");
      const title = await this.querySelector(html, "div.caption").text;
      const cover = await this.querySelector(html, "img").getAttributeText("data-src");
      novel.push({
        title: title.trim(),
        url,
        cover,
      });
    }
    return novel;
  }

  async search(kw, page) {
    const res = await this.request(`/search?q=${kw}`);
    const bsxList = await this.querySelectorAll(res, "div.gallery");
    const novel = [];

    for (const element of bsxList) {
      const html = await element.content;
      const url = await this.getAttributeText(html, "a", "href");
      const title = await this.querySelector(html, "div.caption").text;
      const cover = await this.querySelector(html, "img").getAttributeText("src");
      novel.push({
        title: title.trim(),
        url,
        cover,
      });
    }
    return novel;
  }

  async detail(url) {
    const res = await this.request(`${url}`, {
      headers: {
        "miru-referer": "https://nhentai.to/",
      },
    });

    const title = (await this.querySelector(res, "h1").text).trim();
    const coverMatch = res.match(
      /https:\/\/[^"'\s]+\/cover\.(?:webp|jpg|jpeg|png)/i
    );
    const cover = coverMatch ? coverMatch[0] : "";
    const descEl = await this.querySelector(res, "h2");
    const descText = descEl ? await descEl.text : "";
    const desc = descText ? String(descText).trim() : "";

    const episodes = [];
    const epiList = await this.querySelectorAll(res, "#info-block");

    for (const element of epiList) {
      const html = await element.content;
      const name = (await this.querySelector(html, "h1").text).trim();
      const rawUrl = await this.querySelector(html, "h3#gallery_id").text;
      const url = rawUrl.replace("#", "").trim();

      episodes.push({
        name,
        url,
      });
    }

    if (episodes.length === 0) {
      const gidMatch = res.match(/gallery_id[^>]*>[\s\S]*?#<\/span>\s*(\d+)/);
      if (gidMatch) {
        episodes.push({ name: title, url: gidMatch[1] });
      }
    }

    return {
      title,
      cover,
      desc,
      episodes: [
        {
          title: "Chapters",
          urls: episodes,
        },
      ],
    };
  }

  async watch(url) {
    const id = String(url).replace(/[^0-9A-Za-z_-]/g, "");
    const detail = await this.request(`/g/${id}/`);
    const mediaMatch = detail.match(/"media_id":\s*"(\d+)"/);
    const pagesMatch = detail.match(/"num_pages":\s*(\d+)/);
    if (!mediaMatch || !pagesMatch) {
      return { urls: [] };
    }
    const pageCount = parseInt(pagesMatch[1], 10);
    const firstPage = await this.request(`/g/${id}/1/`);
    const imgMatch = firstPage.match(
      /https:\/\/[^"'\s]+\/galleries\/\d+\/1\.(webp|jpg|jpeg|png)/i
    );
    if (!imgMatch) {
      return { urls: [] };
    }
    const ext = imgMatch[1];
    const base = imgMatch[0].replace(/1\.(webp|jpg|jpeg|png)$/i, "");
    const urls = [];
    for (let i = 1; i <= pageCount; i++) {
      urls.push(`${base}${i}.${ext}`);
    }
    return { urls };
  }
}
