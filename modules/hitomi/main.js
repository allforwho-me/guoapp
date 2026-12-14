const ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
const referer = "https://hitomi.la/";
const cdn = "https://ltn.gold-usergeneratedcontent.net/";
const cdnFallbacks = [cdn, "https://ltn.hitomi.la/"];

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
    name: "hitomi",
    orders: [
      { id: "week", name: "本周" },
      { id: "today", name: "今日" },
      { id: "month", name: "本月" },
      { id: "year", name: "今年" }
    ],
    groups: [
      { id: "doujinshi", name: "doujinshi", children: hitomiLang("doujinshi") },
      { id: "manga", name: "manga", children: hitomiLang("manga") },
      { id: "artistcg", name: "artistcg", children: hitomiLang("artistcg") },
      { id: "gamecg", name: "gamecg", children: hitomiLang("gamecg") },
      { id: "western", name: "western", children: hitomiLang("western") },
      { id: "imageset", name: "imageset", children: hitomiLang("imageset") },
      { id: "anime", name: "anime", children: hitomiLang("anime") }
    ]
  };
}

function hitomiLang(type) {
  return [
    { id: type + "/chinese", name: "chinese" },
    { id: type + "/japanese", name: "japanese" },
    { id: type + "/korean", name: "korean" },
    { id: type + "/english", name: "english" }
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
  const ids = galleryIds(browse.sort || "week", String(query || "").trim(), Number(page) || 1, browse.group);
  const items = [];
  for (let i = 0; i < ids.length; i++) {
    try {
      items.push(card(ids[i]));
    } catch (error) {}
  }
  return envelope({ items: items });
}

function comicAlbum(id) {
  const item = card(String(id || ""));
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
  const data = gallery(String(id || ""));
  const files = data.files || [];
  const gg = rules();
  const pages = [];
  for (let i = 0; i < files.length; i++) {
    const url = pageUrl(gg, files[i]);
    if (url) pages.push(url);
  }
  if (!pages.length) throw new Error("章节没有内容");
  const item = describe(data, String(id || ""));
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

function galleryIds(order, query, page, group) {
  const urls = nozomiUrls(order, query, group);
  for (let i = 0; i < urls.length; i++) {
    const ids = readNozomi(urls[i], page);
    if (ids) return ids;
  }
  return [];
}

function nozomiUrls(order, query, group) {
  const key = order || "week";
  const urls = [];
  const picked = String(group || "").split("/");
  for (let i = 0; i < cdnFallbacks.length; i++) {
    const root = cdnFallbacks[i];
    if (picked[0]) {
      urls.push(root + "n/type/" + encodeURIComponent(picked[0]) + "-" + encodeURIComponent(picked[1] || "all") + ".nozomi");
      continue;
    }
    if (!query) urls.push(root + "popular/" + key + "-all.nozomi");
    else {
      const tag = encodeURI(query.replace(/\//g, " "));
      urls.push(root + "tag/popular/" + key + "/" + tag + "-all.nozomi");
      urls.push(root + tag + "-all.nozomi");
    }
  }
  return urls;
}

function readNozomi(url, page) {
  const size = 24;
  const start = (page - 1) * size * 4;
  let response;
  try {
    response = request(url, {
      "User-Agent": ua,
      Referer: referer,
      Range: "bytes=" + start + "-" + (start + size * 4 - 1)
    }, true);
  } catch (error) {
    return null;
  }
  if (!response || (response.status !== 200 && response.status !== 206)) return null;
  const bytes = response.body;
  if (!bytes || !bytes.length) return [];
  const total = Math.floor(bytes.length / 4);
  let from = 0;
  let to = total;
  if (response.status === 200 && total > size) {
    from = (page - 1) * size;
    to = Math.min(total, from + size);
  }
  const ids = [];
  for (let i = from; i < to; i++) {
    const offset = i * 4;
    const value = ((bytes[offset] << 24) | (bytes[offset + 1] << 16) | (bytes[offset + 2] << 8) | bytes[offset + 3]) >>> 0;
    if (value) ids.push(String(value));
  }
  return ids;
}

function card(id) {
  const html = getText(cdn + "galleryblock/" + id + ".html");
  const root = host.parseHtml(html);
  const heading = first(root, function (node) { return node.tag === "h1"; });
  const title = textOf(heading) || id;
  const tags = [];
  const artists = [];
  walk(root, function (node) {
    if (node.tag !== "a") return;
    const text = textOf(node).replace(/[♀♂]/g, "").trim();
    if (!text || text === "N/A") return;
    if (hasClass(node, "artist") || insideClass(node, "artist-list")) {
      if (artists.indexOf(text) < 0) artists.push(text);
    }
    if (tags.indexOf(text) < 0 && text.length < 40) tags.push(text);
  });
  return {
    id: id,
    title: title,
    author: artists.join("、"),
    tags: tags,
    cover: thumb(firstHash(html))
  };
}

function gallery(id) {
  const text = getText(cdn + "galleries/" + id + ".js");
  const start = text.indexOf("{");
  const end = text.lastIndexOf("}");
  if (start < 0 || end <= start) throw new Error("章节没有内容");
  return JSON.parse(text.slice(start, end + 1));
}

function describe(data, id) {
  return {
    id: id,
    title: String(data.title || id),
    tags: names(data.artists, "artist").concat(names(data.tags, "tag")).concat(names(data.languages, "name"))
  };
}

function names(list, key) {
  const out = [];
  if (!Array.isArray(list)) return out;
  for (let i = 0; i < list.length; i++) {
    const value = list[i] && list[i][key];
    if (value) out.push(String(value));
  }
  return out;
}

function rules() {
  const cached = host.cacheGet("gg");
  const body = cached || getText(cdn + "gg.js?_=" + Date.now());
  if (!cached) host.cacheSet("gg", body, 30 * 60 * 1000);
  const gg = (new Function(body + "\n;return typeof gg === 'undefined' ? null : gg;"))();
  if (!gg || typeof gg.m !== "function") throw new Error("图片规则无法解析");
  return gg;
}

function pageUrl(gg, image) {
  const hash = String(image && image.hash || "");
  if (!hash) return "";
  const name = String(image.name || "");
  const ext = image.hasavif ? "avif" : image.haswebp ? "webp" : (name.split(".").pop() || "jpg");
  const dir = image.hasavif ? "avif" : image.haswebp ? "webp" : "images";
  const path = String(gg.b || "") + (typeof gg.s === "function" ? gg.s(hash) : "") + "/" + hash;
  return rewrite(gg, "https://a.gold-usergeneratedcontent.net/" + dir + "/" + path + "." + ext, dir);
}

function rewrite(gg, url, dir) {
  let sub = dir === "webp" ? "w" : dir === "avif" ? "a" : "";
  const matched = /\/[0-9a-f]{61}([0-9a-f]{2})([0-9a-f])/.exec(url);
  if (matched) {
    const value = parseInt(matched[2] + matched[1], 16);
    if (!isNaN(value)) sub += String(1 + Number(gg.m(value)));
  }
  return url.replace(/\/\/..?\.(?:gold-usergeneratedcontent\.net|hitomi\.la)\//, "//" + sub + ".gold-usergeneratedcontent.net/");
}

function thumb(hash) {
  if (!hash || hash.length < 3) return "";
  return "https://atn.gold-usergeneratedcontent.net/avifsmalltn/" + hash.slice(-1) + "/" + hash.slice(-3, -1) + "/" + hash + ".avif";
}

function firstHash(html) {
  const matched = /\/([0-9a-f]{64})\./i.exec(String(html || ""));
  return matched ? matched[1] : "";
}

function insideClass(node, name) {
  return hasClass(node, name);
}

function getText(url) {
  const response = request(url, { "User-Agent": ua, Referer: referer }, false);
  if (!response || response.status !== 200) throw new Error("HTTP " + (response ? response.status : 0));
  return String(response.body || "");
}

function request(url, headers, binary) {
  let last = null;
  const addresses = [url];
  if (url.indexOf("gold-usergeneratedcontent.net") >= 0) {
    addresses.push(url.replace("gold-usergeneratedcontent.net", "hitomi.la"));
  }
  for (let i = 0; i < addresses.length; i++) {
    for (let direct = 0; direct < 2; direct++) {
      try {
        const response = host.fetch({
          url: addresses[i],
          headers: headers,
          binary: binary,
          timeoutMs: 20000,
          anyStatus: true,
          followRedirects: true,
          direct: direct === 1
        });
        if (response && (response.status === 200 || response.status === 206)) return response;
        last = response;
      } catch (error) {}
    }
  }
  return last;
}

function envelope(payload) {
  payload.headers = { cookie: "", referer: referer, userAgent: ua, requestedWith: "" };
  return payload;
}

function walk(node, visit) {
  if (!node) return;
  visit(node);
  const children = node.children || [];
  for (let i = 0; i < children.length; i++) walk(children[i], visit);
}

function first(node, pred) {
  let found = null;
  walk(node, function (item) {
    if (!found && pred(item)) found = item;
  });
  return found;
}

function textOf(node) {
  if (!node) return "";
  if (!node.tag) return String(node.text || "");
  let out = "";
  const children = node.children || [];
  for (let i = 0; i < children.length; i++) out += textOf(children[i]);
  return out.replace(/\s+/g, " ").trim();
}

function attr(node, name) {
  return node && node.attrs && node.attrs[name] ? String(node.attrs[name]) : "";
}

function hasClass(node, name) {
  const value = attr(node, "class");
  return value && (" " + value + " ").indexOf(" " + name + " ") >= 0;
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
