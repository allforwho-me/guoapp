const ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
const sites = ["www.diyimh.com", "diyimh.com"];
var activeSite = sites[0];

// 分类列表页格式：/sort/{分类}/0/{排序}/{状态}/{页码}/ 其中分类: webtoon(韩漫) webtoom(台漫) webthreed(3D)
const sorts = ["webtoon", "webtoom", "webthreed"];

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
    name: "第一漫画",
    orders: [{ id: "new", name: "最新" }],
    groups: [
      { id: "webtoon", name: "韩漫", children: [{ id: "webtoon/lianzai", name: "连载" }, { id: "webtoon/quanben", name: "全本" }] },
      { id: "webtoom", name: "台漫", children: [{ id: "webtoom/lianzai", name: "连载" }, { id: "webtoom/quanben", name: "全本" }] },
      { id: "webthreed", name: "3D", children: [{ id: "webthreed/lianzai", name: "连载" }, { id: "webthreed/quanben", name: "全本" }] },
      { id: "webtr", name: "同人", children: [{ id: "webtr/lianzai", name: "连载" }, { id: "webtr/quanben", name: "全本" }] },
      { id: "webzr", name: "真人", children: [{ id: "webzr/lianzai", name: "连载" }, { id: "webzr/quanben", name: "全本" }] },
      { id: "webcos", name: "Cos", children: [{ id: "webcos/lianzai", name: "连载" }, { id: "webcos/quanben", name: "全本" }] },
      { id: "webcb", name: "出版", children: [{ id: "webcb/lianzai", name: "连载" }, { id: "webcb/quanben", name: "全本" }] }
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
    path = "/search/?q=" + encodeURIComponent(text) + "&page=" + number;
  } else if (browse.group) {
    const parts = browse.group.split("/");
    const sort = parts[0] || "webtoon";
    const shelf = parts[1] === "lianzai" || parts[1] === "quanben" ? "/" + parts[1] : "";
    path = shelf + "/sort/" + sort + "/0/1/1/" + number + "/";
  } else {
    const sort = sorts[(number - 1) % sorts.length];
    const round = Math.floor((number - 1) / sorts.length) + 1;
    path = "/sort/" + sort + "/0/" + round + "/1/1/";
  }
  return envelope({ items: cards(parse(get(path))) });
}

function comicAlbum(id) {
  const key = String(id || "");
  const root = parse(get("/book/" + encodeURIComponent(key) + "/"));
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
  const chapters = [];
  const seen = {};
  walk(root, function (node) {
    if (node.tag !== "a") return;
    const href = attr(node, "href") || "";
    const matched = /\/read\/\d+\/(\d+)\.html/.exec(href);
    if (!matched || seen[matched[1]]) return;
    seen[matched[1]] = true;
    chapters.push({
      id: matched[1],
      title: textOf(node) || ("第" + chapters.length + "话"),
      sort: chapters.length + 1
    });
  });
  if (!chapters.length) chapters.push({ id: key, title: title || "整本", sort: 1 });
  const image = first(root, function (node) {
    return node.tag === "img" && (attr(node, "data-original") || attr(node, "src") || attr(node, "data-src"));
  });
  return envelope({
    book: {
      id: key,
      title: title,
      author: authorOf(root),
      tags: tags,
      cover: image ? absolute(attr(image, "data-original") || attr(image, "data-src") || attr(image, "src")) : "",
      chapters: chapters
    }
  });
}

function comicChapter(id, albumId) {
  const chid = String(id || "");
  const key = String(albumId || "");
  const html = get("/read/" + encodeURIComponent(key) + "/" + encodeURIComponent(chid) + ".html");
  const pages = images(html);
  if (!pages.length) throw new Error("章节没有内容");
  return envelope({
    chapter: {
      id: chid,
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
    const matched = /\/book\/(\d+)\//.exec(href);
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
    if (href.indexOf("/author/") >= 0) {
      found = textOf(node);
    }
  });
  return found;
}

function images(html) {
  const found = [];
  const seen = {};
  const pattern = /(?:data-original|data-src|src)="(https?:\/\/[^"]+\.(?:jpg|jpeg|png|webp|gif))"/gi;
  let matched;
  while ((matched = pattern.exec(String(html || "")))) {
    const url = matched[1];
    if (seen[url]) continue;
    if (url.indexOf("nocover") >= 0 || url.indexOf("logo") >= 0 || url.indexOf("icon") >= 0) continue;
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
