const ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
const sites = [
  "www.wnacg.com",
  "www.wn002.cfd",
  "www.wn01.shop",
  "www.wnacghub.shop",
  "www.wnacg.site",
  "www.wnmanga.shop",
  "www.wnacg.ru",
  "www.wnacg.org",
  "www.wn10.cfd",
  "www.wn10.shop",
  "www.wn001.cfd",
  "www.wn003.cfd",
  "www.wn004.cfd",
  "wn09.shop"
];
const announcements = ["wnacglink.com", "wnacg01.link", "wnacg02.link", "wn01.link"];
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
    name: "绅士漫画",
    orders: [
      { id: "new", name: "最新" },
      { id: "day", name: "日榜" },
      { id: "week", name: "周榜" },
      { id: "month", name: "月榜" }
    ],
    groups: [
      { id: "5", name: "同人誌", children: [{ id: "1", name: "漢化" }, { id: "12", name: "日語" }, { id: "16", name: "English" }] },
      { id: "2", name: "CG畫集", children: [{ id: "37", name: "AI圖集" }, { id: "3", name: "Cosplay" }] },
      { id: "6", name: "單行本", children: [{ id: "9", name: "漢化" }, { id: "13", name: "日語" }, { id: "17", name: "English" }] },
      { id: "7", name: "雜誌&短篇", children: [{ id: "10", name: "漢化" }, { id: "14", name: "日語" }, { id: "18", name: "English" }] }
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
  const site = base();
  const number = Number(page) || 1;
  const text = String(query || "").trim();
  const browse = browseOf(order);
  let path = "/albums-index-page-" + number + ".html";
  if (text) {
    path = "/search/?q=" + encodeURIComponent(text) + "&f=_all&s=create_time_DESC&syn=yes&p=" + number;
  } else if (browse.group) {
    path = "/albums-index-page-" + number + "-cate-" + encodeURIComponent(browse.group) + ".html";
  } else if (browse.sort === "day" || browse.sort === "week" || browse.sort === "month") {
    path = "/albums-favorite_ranking-page-" + number + "-type-" + browse.sort + ".html";
  }
  const html = getText(site, path);
  return envelope(activeSite, { items: cards(host.parseHtml(html)) });
}

function comicAlbum(id) {
  const root = host.parseHtml(getText(base(), "/photos-index-page-1-aid-" + encodeURIComponent(String(id || "")) + ".html?order=asc&mode=list"));
  const title = textOf(first(root, function (node) { return node.tag === "h2"; }));
  const tags = [];
  walk(root, function (node) {
    if (node.tag !== "a" || !hasClass(node, "tagshow")) return;
    const text = textOf(node);
    if (text && tags.indexOf(text) < 0) tags.push(text);
  });
  const chapters = [];
  const seen = {};
  walk(root, function (node) {
    if (node.tag !== "a") return;
    const chapterId = attr(node, "data-chid");
    if (!chapterId || seen[chapterId]) return;
    seen[chapterId] = true;
    chapters.push({
      id: chapterId,
      title: textOf(node) || ("第" + (chapters.length + 1) + "话"),
      sort: chapters.length + 1
    });
  });
  if (!chapters.length) chapters.push({ id: String(id || ""), title: title || "整本", sort: 1 });
  const image = first(root, function (node) {
    return node.tag === "img" && (attr(node, "src") || attr(node, "data-src"));
  });
  return envelope(activeSite, {
    book: {
      id: String(id || ""),
      title: title,
      author: "",
      tags: tags,
      cover: image ? absolute(attr(image, "src") || attr(image, "data-src")) : "",
      chapters: chapters
    }
  });
}

function comicChapter(id, albumId) {
  const key = String(id || albumId || "");
  const html = getText(base(), "/photos-gallery-aid-" + encodeURIComponent(key) + ".html");
  const pages = images(html);
  if (!pages.length) throw new Error("章节没有内容");
  return envelope(activeSite, {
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
    const ids = aidIds(node);
    if (ids.length !== 1 || seen[ids[0]]) return;
    const image = first(node, function (item) {
      return item.tag === "img" && (attr(item, "src") || attr(item, "data-src"));
    });
    if (!image) return;
    let title = "";
    walk(node, function (item) {
      if (item.tag !== "a" || aid(attr(item, "href")) !== ids[0]) return;
      const text = textOf(item);
      if (text.length > title.length) title = text;
    });
    if (!title) return;
    seen[ids[0]] = true;
    items.push({
      id: ids[0],
      title: title,
      author: "",
      tags: [],
      cover: absolute(attr(image, "src") || attr(image, "data-src"))
    });
  });
  return items;
}

function aidIds(node) {
  const ids = [];
  const seen = {};
  walk(node, function (item) {
    if (item.tag !== "a") return;
    const id = aid(attr(item, "href"));
    if (!id || seen[id]) return;
    seen[id] = true;
    ids.push(id);
  });
  return ids;
}

function aid(href) {
  const matched = /-aid-(\d+)/.exec(String(href || ""));
  return matched ? matched[1] : "";
}

function images(html) {
  const found = [];
  const seen = {};
  const text = String(html || "").replace(/\\\//g, "/");
  const pattern = /(?:https?:)?\/\/[^"'\\\s<>]+\.(?:jpe?g|png|webp|gif)(?:\?[^"'\\\s<>]+)?/gi;
  let matched;
  while ((matched = pattern.exec(text))) {
    let url = matched[0];
    if (url.indexOf("//") === 0) url = "https:" + url;
    if (seen[url] || !pageImage(url)) continue;
    seen[url] = true;
    found.push(url);
  }
  return found;
}

function pageImage(url) {
  const lower = url.toLowerCase();
  if (lower.indexOf("/themes/") >= 0 || lower.indexOf("/data/t/") >= 0 || lower.indexOf("/t/") >= 0) return false;
  if (lower.indexOf("logo") >= 0 || lower.indexOf("icon") >= 0 || lower.indexOf("thumb") >= 0) return false;
  return lower.indexOf("/data/") >= 0;
}

function base() {
  const cached = host.cacheGet("site");
  if (cached && alive(String(cached))) return String(cached);
  const order = portal();
  for (let i = 0; i < sites.length; i++) if (order.indexOf(sites[i]) < 0) order.push(sites[i]);
  for (let i = 0; i < order.length; i++) {
    if (!alive(order[i])) continue;
    host.cacheSet("site", order[i], 6 * 60 * 60 * 1000);
    return order[i];
  }
  return sites[0];
}

function alive(site) {
  try {
    const response = fetch(site, "/");
    const body = String(response && response.body || "");
    return response && response.status === 200 &&
      (body.indexOf("gallary_item") >= 0 || body.indexOf("photos-index-aid-") >= 0);
  } catch (error) {
    return false;
  }
}

function portal() {
  const found = [];
  for (let i = 0; i < announcements.length; i++) {
    let response = null;
    try {
      response = fetch(announcements[i], "/");
    } catch (error) {
      continue;
    }
    if (!response || response.status !== 200) continue;
    const pattern = /https?:\/\/([A-Za-z0-9.-]+\.[A-Za-z]{2,})/g;
    let matched;
    while ((matched = pattern.exec(String(response.body || "")))) {
      const hostName = matched[1].toLowerCase();
      if (hostName.indexOf(".link") >= 0 || hostName.indexOf("google") >= 0 || found.indexOf(hostName) >= 0) continue;
      found.push(hostName);
    }
    if (found.length) break;
  }
  return found;
}

function getText(preferred, path) {
  const order = [];
  if (preferred) order.push(preferred);
  for (let i = 0; i < sites.length; i++) if (order.indexOf(sites[i]) < 0) order.push(sites[i]);
  let last = null;
  for (let i = 0; i < order.length; i++) {
    try {
      const response = fetch(order[i], path);
      const body = String(response && response.body || "");
      if (response && response.status === 200 && body.indexOf("Just a moment") < 0 && body.length > 1000) {
        activeSite = order[i];
        host.cacheSet("site", order[i], 6 * 60 * 60 * 1000);
        return body;
      }
      last = response;
    } catch (error) {}
  }
  if (last && last.status) throw new Error("HTTP " + last.status);
  throw new Error("漫画站没有响应");
}

function fetch(site, path) {
  const url = "https://" + site + path;
  const headers = { "User-Agent": ua, Referer: "https://" + site + "/" };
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

function absolute(url) {
  const text = String(url || "").trim();
  if (!text) return "";
  if (text.indexOf("//") === 0) return "https:" + text;
  if (text.indexOf("http") === 0) return text;
  return text;
}

function envelope(site, payload) {
  payload.headers = { cookie: "", referer: "https://" + site + "/", userAgent: ua, requestedWith: "" };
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
