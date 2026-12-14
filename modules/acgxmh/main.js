const ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
const sites = ["www.acgxmh.com", "acgxmh.com"];
var activeSite = sites[0];

// 常见标签分类（同人志、漫画、动画等），用于无关键词浏览
const tags = ["doujinshi", "comic", "manga", "cg", "game"];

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
    name: "ACG漫画网",
    orders: [{ id: "new", name: "最新" }],
    groups: [
      { id: "h", name: "漫画", children: [] },
      { id: "hentai", name: "图集", children: [] },
      { id: "full-color", name: "全彩", children: [] },
      { id: "webtoon", name: "网漫", children: [] },
      { id: "western", name: "西漫", children: [] },
      { id: "cos", name: "写真", children: [] },
      { id: "animation", name: "动画", children: [] },
      { id: "asmr", name: "有声", children: [] },
      { id: "special", name: "专题", children: [] }
    ]
  };
}

function browseOf(order) {
  const raw = String(order || "");
  const cut = raw.indexOf("\n");
  if (cut < 0) return { sort: raw, group: "" };
  return { sort: raw.slice(0, cut), group: raw.slice(cut + 1) };
}

function acgPath(id, page) {
  const paths = {
    h: "/h/",
    hentai: "/hentai/",
    "full-color": "/tags/full-color.html",
    webtoon: "/webtoon/",
    western: "/western/",
    cos: "/cos/",
    animation: "/animation/",
    asmr: "/asmr/",
    special: "/special/"
  };
  const base = paths[id];
  if (!base) return "";
  if (page <= 1) return base;
  if (base.indexOf(".html") > 0) return base.replace(".html", "-" + page + ".html");
  return "";
}

function comicSearch(page, query, order) {
  const number = Math.max(1, Number(page) || 1);
  const text = String(query || "").trim();
  const browse = browseOf(order);
  let path;
  if (text) {
    path = "/search/?q=" + encodeURIComponent(text) + "&page=" + number;
  } else if (browse.group) {
    path = acgPath(browse.group, number);
    if (!path) return envelope({ items: [] });
  } else {
    const tag = tags[(number - 1) % tags.length];
    const round = Math.floor((number - 1) / tags.length) + 1;
    path = "/tags/" + tag + ".html";
    if (round > 1) path = "/tags/" + tag + "_" + round + ".html";
  }
  return envelope({ items: cards(parse(get(path))) });
}

function comicAlbum(id) {
  const key = String(id || "");
  const root = parse(get("/h/" + encodeURIComponent(key) + ".html"));
  const title = textOf(first(root, function (node) { return node.tag === "h1"; }));
  const tags = [];
  walk(root, function (node) {
    if (node.tag !== "a") return;
    const href = attr(node, "href") || "";
    if (href.indexOf("/tags/") >= 0) {
      const t = textOf(node);
      if (t && tags.indexOf(t) < 0) tags.push(t);
    }
  });
  // 同人志单本，直接作为单章
  return envelope({
    book: {
      id: key,
      title: title,
      author: "",
      tags: tags,
      cover: coverOf(root),
      chapters: [{ id: key, title: title || "整本", sort: 1 }]
    }
  });
}

function comicChapter(id, albumId) {
  const key = String(id || albumId || "");
  const html = get("/h/" + encodeURIComponent(key) + ".html");
  const pages = images(html);
  if (!pages.length) throw new Error("章节没有内容");
  return envelope({
    chapter: {
      id: key,
      albumId: String(albumId || id || ""),
      title: "",
      tags: [],
      scrambleId: 0,
      pages: pages
    }
  });
}

function cards(root) {
  const items = [];
  const seen = {};
  walk(root, function (node) {
    if (node.tag !== "a") return;
    const href = attr(node, "href") || "";
    const matched = /\/h\/(\d+)\.html/.exec(href);
    if (!matched || seen[matched[1]]) return;
    const cover = coverOf(node);
    const title = titleOf(node);
    if (!cover || !title) return;
    seen[matched[1]] = true;
    items.push({
      id: matched[1],
      title: title,
      author: "",
      tags: categoryTags(node),
      cover: absolute(cover)
    });
  });
  return items;
}

function coverOf(root) {
  const image = first(root, function (node) {
    return node.tag === "img" && (attr(node, "data-original") || attr(node, "src") || attr(node, "data-src"));
  });
  return image ? absolute(attr(image, "data-original") || attr(image, "data-src") || attr(image, "src")) : "";
}

function images(html) {
  const found = [];
  const seen = {};
  const pattern = /(?:data-original|data-src|src)="(https?:\/\/[^"]+\.(?:jpg|jpeg|png|webp|gif))"/gi;
  let matched;
  while ((matched = pattern.exec(String(html || "")))) {
    let url = matched[1];
    // 缩略图转大图：去掉 thumb_xxx_yyy_ 前缀
    url = url.replace(/thumb_\d+_\d+_/g, "");
    if (seen[url]) continue;
    if (url.indexOf("nocover") >= 0 || url.indexOf("logo") >= 0) continue;
    seen[url] = true;
    found.push(url);
  }
  return found;
}

function get(path) {
  const cached = String(host.cacheGet("site") || "");
  const order = [];
  if (cached && sites.indexOf(cached) >= 0) order.push(cached);
  for (let i = 0; i < sites.length; i++) if (order.indexOf(sites[i]) < 0) order.push(sites[i]);
  let last = null;
  for (let i = 0; i < order.length; i++) {
    try {
      const response = fetch(order[i], path);
      if (response && response.status === 200 && pageOk(response.body)) {
        activeSite = order[i];
        host.cacheSet("site", order[i], 6 * 60 * 60 * 1000);
        return String(response.body || "");
      }
      last = response;
    } catch (error) {}
  }
  if (last && last.status) throw new Error("HTTP " + last.status);
  throw new Error("漫画站没有响应");
}

function pageOk(body) {
  const text = String(body || "");
  return text.length > 1000 && text.indexOf("Just a moment") < 0;
}

function fetch(name, path) {
  const url = "https://" + name + path;
  const headers = { "User-Agent": ua, Referer: "https://" + name + "/" };
  let last = null;
  for (let direct = 0; direct < 2; direct++) {
    try {
      const response = host.fetch({
        url: url,
        headers: headers,
        timeoutMs: 20000,
        anyStatus: true,
        followRedirects: true,
        direct: direct === 1
      });
      if (response && response.status === 200) return response;
      last = response;
    } catch (error) {}
  }
  if (last) return last;
  throw new Error("漫画站没有响应");
}

function parse(html) {
  return host.parseHtml(String(html || ""));
}

function absolute(url) {
  const text = String(url || "").trim();
  if (!text) return "";
  if (text.indexOf("//") === 0) return "https:" + text;
  if (text.indexOf("http") === 0) return text;
  return text;
}

function envelope(payload) {
  payload.headers = { cookie: "", referer: "https://" + activeSite + "/", userAgent: ua, requestedWith: "" };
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

function hasClass(node, name) {
  return (" " + attr(node, "class") + " ").indexOf(" " + name + " ") >= 0;
}

function usable(url) {
  const text = String(url || "").trim();
  if (!text || text.indexOf("data:") === 0) return "";
  if (/nocover|nopic|logo|icon|loading/i.test(text)) return "";
  return text;
}

function coverOf(node) {
  const image = first(node, function (item) { return item.tag === "img"; });
  const fromImage = image ? (attr(image, "data-original") || attr(image, "data-src") || attr(image, "src")) : "";
  return usable(fromImage) || usable(attr(node, "data-original") || attr(node, "data-src"));
}

function isTitle(text) {
  const value = String(text || "").replace(/\s+/g, " ").trim();
  if (!value) return false;
  if (value.indexOf("/") >= 0 && value.length <= 16) return false;
  return true;
}

function titleOf(node) {
  const image = first(node, function (item) { return item.tag === "img"; });
  const named = first(node, function (item) {
    return hasClass(item, "hl-br-title") || hasClass(item, "vodlist_title") || item.tag === "h2";
  });
  const candidates = [
    named ? textOf(named) : "",
    image ? (attr(image, "title") || attr(image, "alt")) : "",
    attr(node, "title")
  ];
  for (let i = 0; i < candidates.length; i++) {
    const text = String(candidates[i] || "").replace(/\s+/g, " ").trim();
    if (isTitle(text)) return text;
  }
  const plain = textOf(node);
  return isTitle(plain) ? plain : "";
}

function categoryTags(node) {
  const tags = [];
  walk(node, function (item) {
    if (item.tag !== "span" && item.tag !== "em") return;
    const text = textOf(item);
    if (!text || text.indexOf("/") < 0 || text.length > 16) return;
    const parts = text.split("/");
    for (let i = 0; i < parts.length; i++) {
      const part = parts[i].trim();
      if (part && tags.indexOf(part) < 0) tags.push(part);
    }
  });
  return tags;
}

function attr(node, name) {
  return node && node.attrs && node.attrs[name] ? String(node.attrs[name]) : "";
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
