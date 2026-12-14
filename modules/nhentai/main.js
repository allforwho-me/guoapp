const ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
const exts = { j: "jpg", p: "png", g: "gif", w: "webp" };

function categories() {
  return [{ id: "comic", name: "漫画" }];
}
function catalogPage() {
  return { items: [], hasMore: false };
}
function search() {
  return { items: [], hasMore: false };
}
function detail() {
  throw new Error("请在漫画页打开");
}
function resolveMedia() {
  throw new Error("请在漫画页打开");
}

function ping() {
  return {
    ok: true,
    name: "nhentai",
    orders: [
      { id: "date", name: "最新" },
      { id: "popular-today", name: "今日" },
      { id: "popular-week", name: "本周" },
      { id: "popular", name: "人气" }
    ],
    groups: [
      { id: "doujinshi", name: "doujinshi", children: nhentaiLang("doujinshi") },
      { id: "manga", name: "manga", children: nhentaiLang("manga") },
      { id: "artistcg", name: "artistcg", children: nhentaiLang("artistcg") },
      { id: "gamecg", name: "gamecg", children: nhentaiLang("gamecg") },
      { id: "western", name: "western", children: nhentaiLang("western") },
      { id: "non-h", name: "non-h", children: nhentaiLang("non-h") },
      { id: "imageset", name: "imageset", children: nhentaiLang("imageset") },
      { id: "cosplay", name: "cosplay", children: nhentaiLang("cosplay") },
      { id: "asian", name: "asian", children: nhentaiLang("asian") },
      { id: "misc", name: "misc", children: nhentaiLang("misc") }
    ]
  };
}

function nhentaiLang(category) {
  return [
    { id: category + "/chinese", name: "chinese" },
    { id: category + "/japanese", name: "japanese" },
    { id: category + "/english", name: "english" },
    { id: category + "/translated", name: "translated" }
  ];
}

function browseOf(order) {
  const raw = String(order || "");
  const cut = raw.indexOf("\n");
  if (cut < 0) return { sort: raw, group: "" };
  return { sort: raw.slice(0, cut), group: raw.slice(cut + 1) };
}

function comicSearch(page, query, order) {
  const browse = browseOf(order);
  let text = String(query || "").trim();
  if (browse.group) {
    const parts = browse.group.split("/");
    const bits = ["category:" + parts[0]];
    if (parts[1]) bits.push("language:" + parts[1]);
    text = text ? bits.join(" ") + " " + text : bits.join(" ");
  }
  if (!text) text = "*";
  const sort = browse.sort || "date";
  const data = getJson("/api/v2/search?query=" + encodeURIComponent(text) + "&sort=" + encodeURIComponent(sort) + "&page=" + (Number(page) || 1));
  const list = data.result || data.results || [];
  const items = [];
  for (let i = 0; i < list.length; i++) items.push(book(list[i]));
  return envelope({ items: items });
}

function comicAlbum(id) {
  const data = getJson("/api/v2/galleries/" + encodeURIComponent(String(id || "")));
  const item = book(data);
  return envelope({
    book: {
      id: item.id,
      title: item.title,
      author: item.author,
      tags: item.tags,
      cover: item.cover,
      chapters: [{ id: item.id, title: "整本", sort: 1 }]
    }
  });
}

function comicChapter(id) {
  const data = getJson("/api/v2/galleries/" + encodeURIComponent(String(id || "")));
  const pages = pageUrls(data);
  if (!pages.length) throw new Error("章节没有内容");
  const item = book(data);
  return envelope({
    chapter: {
      id: item.id,
      albumId: item.id,
      title: item.title,
      tags: item.tags,
      scrambleId: 0,
      pages: pages
    }
  });
}

function book(item) {
  const id = String(item && item.id || "");
  return {
    id: id,
    title: titleOf(item) || id,
    author: authorOf(item),
    tags: tagsOf(item),
    cover: media(thumbOf(item), true)
  };
}

function titleOf(item) {
  if (!item) return "";
  if (typeof item.title === "string") return item.title;
  const title = item.title || {};
  return String(item.english_title || title.pretty || title.english || title.japanese || item.japanese_title || "");
}

function authorOf(item) {
  const tags = item && item.tags;
  if (!Array.isArray(tags)) return "";
  for (let i = 0; i < tags.length; i++) {
    const type = String(tags[i] && (tags[i].type || tags[i].namespace) || "");
    if (type === "artist" && tags[i].name) return String(tags[i].name);
  }
  return "";
}

function tagsOf(item) {
  const out = [];
  const tags = item && item.tags;
  if (!Array.isArray(tags)) return out;
  for (let i = 0; i < tags.length; i++) {
    const name = tags[i] && (tags[i].name || tags[i].tag);
    if (name && out.indexOf(String(name)) < 0) out.push(String(name));
  }
  return out;
}

function thumbOf(item) {
  if (!item) return "";
  if (typeof item.thumbnail === "string") return item.thumbnail;
  if (item.thumbnail && item.thumbnail.path) return item.thumbnail.path;
  if (item.cover && item.cover.path) return item.cover.path;
  if (item.media_id && item.images && item.images.cover) {
    return "galleries/" + item.media_id + "/cover." + (exts[item.images.cover.t] || "jpg");
  }
  return "";
}

function pageUrls(item) {
  const pages = [];
  const list = item.pages || (item.images && item.images.pages) || [];
  for (let i = 0; i < list.length; i++) {
    const page = list[i] || {};
    if (page.path) {
      pages.push(media(page.path, false));
      continue;
    }
    if (item.media_id) {
      pages.push("https://i3.nhentai.net/galleries/" + item.media_id + "/" + (i + 1) + "." + (exts[page.t] || "jpg"));
    }
  }
  return pages;
}

function media(path, thumb) {
  const text = String(path || "");
  if (!text) return "";
  if (text.indexOf("http") === 0) return text;
  if (text.indexOf("//") === 0) return "https:" + text;
  const hostName = thumb || text.indexOf("cover") >= 0 || text.indexOf("thumb") >= 0 ? "https://t3.nhentai.net/" : "https://i3.nhentai.net/";
  return hostName + text.replace(/^\//, "");
}

function getJson(path) {
  const origins = ["https://nhentai.net"];
  let last = null;
  for (let i = 0; i < origins.length; i++) {
    for (let direct = 0; direct < 2; direct++) {
      try {
        const response = host.fetch({
          url: origins[i] + path,
          headers: { "User-Agent": ua, Accept: "application/json", Referer: origins[i] + "/" },
          timeoutMs: 20000,
          anyStatus: true,
          followRedirects: true,
          direct: direct === 1
        });
        if (response && response.status === 200) return JSON.parse(String(response.body || ""));
        last = new Error("HTTP " + (response ? response.status : 0));
      } catch (error) {
        last = error;
      }
    }
  }
  throw last || new Error("漫画站没有响应");
}

function envelope(payload) {
  payload.headers = { cookie: "", referer: "https://nhentai.net/", userAgent: ua, requestedWith: "" };
  return payload;
}

module.exports = {
  categories: categories,
  catalogPage: catalogPage,
  search: search,
  detail: detail,
  resolveMedia: resolveMedia,
  ping: ping,
  comicSearch: comicSearch,
  comicAlbum: comicAlbum,
  comicChapter: comicChapter
};
