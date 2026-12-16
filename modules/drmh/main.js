const ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
const sites = ["drmh3.com", "drmh2.com"];
var activeSite = sites[0];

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
    name: "大人漫画",
    orders: [{ id: "new", name: "最新" }],
    groups: [
      { id: "韩漫", name: "韩漫", children: [{ id: "韩漫/serialized", name: "连载中" }, { id: "韩漫/completed", name: "已完结" }] },
      { id: "日漫", name: "日漫", children: [{ id: "日漫/serialized", name: "连载中" }, { id: "日漫/completed", name: "已完结" }] },
      { id: "真人", name: "真人", children: [{ id: "真人/serialized", name: "连载中" }, { id: "真人/completed", name: "已完结" }] },
      { id: "3D漫画", name: "3D漫画", children: [{ id: "3D漫画/serialized", name: "连载中" }, { id: "3D漫画/completed", name: "已完结" }] }
    ]
  };
}

function browseOf(order) {
  const raw = String(order || "");
  const cut = raw.indexOf("\n");
  if (cut < 0) return { sort: raw, group: "" };
  return { sort: raw.slice(0, cut), group: raw.slice(cut + 1) };
}

function comicSearch(page, query, order) {
  const number = Math.max(1, Number(page) || 1);
  const text = String(query || "").trim();
  const browse = browseOf(order);
  let path;
  if (text) {
    path = "/comics-searching/" + encodeURIComponent(text) + (number > 1 ? "/page/" + number : "");
  } else if (browse.group) {
    const parts = browse.group.split("/");
    const kind = encodeURIComponent(parts[0] || "all");
    const status = parts[1] === "completed" || parts[1] === "serialized" ? parts[1] : "all";
    path = "/comics-catalog/" + kind + "/ob/time/st/" + status;
    if (number > 1) path += "/page/" + number;
  } else {
    path = number > 1 ? "/page/" + number : "/";
  }
  return envelope({ items: cards(parse(get(path))) });
}

function comicAlbum(id) {
  const key = String(id || "");
  const root = parse(get("/comics-reading/" + encodeURIComponent(key) + ".html"));
  const title = albumTitle(root);
  const tags = [];
  walk(root, function (node) {
    if (node.tag !== "a") return;
    const href = attr(node, "href") || "";
    if (href.indexOf("/comics-catalog/") >= 0 || href.indexOf("/comics-searching/") >= 0) {
      const t = textOf(node);
      if (t && !chromeLabel(t) && tags.indexOf(t) < 0) tags.push(t);
    }
  });
  const chapters = [];
  const seen = {};
  walk(root, function (node) {
    if (node.tag !== "a") return;
    const href = attr(node, "href") || "";
    const matched = /\/comics-reading\/\d+\/([A-Za-z0-9]+)\.html/.exec(href);
    if (!matched || seen[matched[1]]) return;
    const name = chapterName(node);
    if (!name) return;
    seen[matched[1]] = true;
    chapters.push({
      id: matched[1],
      title: name,
      sort: chapters.length + 1
    });
  });
  if (!chapters.length) chapters.push({ id: key, title: title || "整本", sort: 1 });
  return envelope({
    book: {
      id: key,
      title: title,
      author: authorOf(root),
      tags: tags,
      cover: albumCover(root),
      chapters: chapters
    }
  });
}

function comicChapter(id, albumId) {
  const token = String(id || "");
  const key = String(albumId || "");
  const html = get("/comics-reading/" + encodeURIComponent(key) + "/" + encodeURIComponent(token) + ".html");
  const pages = images(html);
  if (!pages.length) throw new Error("章节没有内容");
  return envelope({
    chapter: {
      id: token,
      albumId: key,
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
    const matched = /\/comics-reading\/(\d+)\.html/.exec(href);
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

function authorOf(root) {
  let found = "";
  walk(root, function (node) {
    if (found || node.tag !== "a") return;
    const href = attr(node, "href") || "";
    if (href.indexOf("/comics-searching/") >= 0) {
      found = textOf(node);
    }
  });
  return found;
}

function images(html) {
  const found = [];
  const seen = {};
  const pattern = /data-original="(https?:\/\/[^"]+\.(?:jpg|jpeg|png|webp|gif))"/gi;
  let matched;
  while ((matched = pattern.exec(String(html || "")))) {
    const url = matched[1];
    if (seen[url]) continue;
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

function chromeLabel(text) {
  const value = String(text || "").replace(/\s+/g, " ").trim();
  return value === "阅读" || value === "继续读" || value === "收藏" || value === "分享" || value === "复制链接" || value === "漫画信息";
}

function albumTitle(root) {
  const named = first(root, function (node) { return hasClass(node, "hl-dc-title"); });
  const text = textOf(named);
  if (text && !chromeLabel(text)) return text;
  const heading = first(root, function (node) { return node.tag === "h1"; });
  const fallback = textOf(heading);
  return fallback && !chromeLabel(fallback) ? fallback : "";
}

function albumCover(root) {
  const thumb = first(root, function (node) {
    return hasClass(node, "hl-item-thumb") && attr(node, "data-original");
  });
  if (thumb) return absolute(attr(thumb, "data-original"));
  const image = first(root, function (node) {
    return node.tag === "img" && (attr(node, "data-original") || attr(node, "src"));
  });
  return image ? absolute(attr(image, "data-original") || attr(image, "src")) : "";
}

function chapterName(node) {
  const text = textOf(node);
  if (text && !chromeLabel(text)) return text;
  const titled = attr(node, "title");
  if (!titled || chromeLabel(titled) || titled.indexOf("《") >= 0) return "";
  return titled;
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
