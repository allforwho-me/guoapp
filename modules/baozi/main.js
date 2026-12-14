const ua = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
const sites = [
  "cn.webmota.com",
  "cn.kukuc.co",
  "cn.twmanga.com",
  "cn.dinnerku.com",
  "cn.baozimhcn.com",
  "cn.bzmgcn.com"
];
const chapterSites = [
  "appcn.baozimh.com",
  "cn.webmota.com",
  "cn.kukuc.co",
  "cn.twmanga.com",
  "cn.dinnerku.com"
];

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
    name: "包子漫画",
    orders: [
      { id: "all", name: "全部" },
      { id: "serial", name: "连载" },
      { id: "pub", name: "完结" }
    ],
    groups: [
      { id: "cn", name: "国漫", children: baoziTypes("cn") },
      { id: "jp", name: "日本", children: baoziTypes("jp") },
      { id: "kr", name: "韩国", children: baoziTypes("kr") },
      { id: "en", name: "欧美", children: baoziTypes("en") }
    ]
  };
}

function baoziTypes(region) {
  const types = [
    ["lianai", "恋爱"], ["chunai", "纯爱"], ["gufeng", "古风"], ["yineng", "异能"],
    ["xuanyi", "悬疑"], ["juqing", "剧情"], ["kehuan", "科幻"], ["qihuan", "奇幻"],
    ["xuanhuan", "玄幻"], ["chuanyue", "穿越"], ["mouxian", "冒险"], ["tuili", "推理"],
    ["wuxia", "武侠"], ["gedou", "格斗"], ["zhanzheng", "战争"], ["rexie", "热血"],
    ["gaoxiao", "搞笑"], ["danuzhu", "大女主"], ["dushi", "都市"], ["zongcai", "总裁"],
    ["hougong", "后宫"], ["richang", "日常"], ["hanman", "韩漫"], ["shaonian", "少年"],
    ["qita", "其它"]
  ];
  const children = [];
  for (let i = 0; i < types.length; i++) {
    children.push({ id: region + "/" + types[i][0], name: types[i][1] });
  }
  return children;
}

function browseOf(order) {
  const raw = String(order || "");
  const cut = raw.indexOf("\n");
  if (cut < 0) return { sort: raw, group: "" };
  return { sort: raw.slice(0, cut), group: raw.slice(cut + 1) };
}

function comicSearch(page, query, order) {
  const text = String(query || "").trim();
  const site = base();
  const browse = browseOf(order);
  if (!text && browse.group) {
    const parts = browse.group.split("/");
    const region = parts[0] || "all";
    const type = parts[1] || "";
    const state = browse.sort === "serial" || browse.sort === "pub" ? browse.sort : "";
    let path = "/classify?region=" + encodeURIComponent(region) + "&page=" + (Number(page) || 1);
    if (type) path += "&type=" + encodeURIComponent(type);
    if (state) path += "&state=" + encodeURIComponent(state);
    return envelope(site, { items: cards(host.parseHtml(getText(site, path))) });
  }
  if (!text) {
    const state = browse.sort === "serial" || browse.sort === "pub" ? browse.sort : "all";
    const data = getJson(site, "/api/bzmhq/amp_comic_list?type=all&region=all&state=" + state +
      "&filter=%2a&page=" + (Number(page) || 1) + "&limit=36&language=cn&__amp_source_origin=https://" + site);
    const list = data.items || [];
    const items = [];
    for (let i = 0; i < list.length; i++) items.push(jsonBook(list[i]));
    return envelope(site, { items: items });
  }
  const html = getText(site, "/search?q=" + encodeURIComponent(text));
  return envelope(site, { items: cards(host.parseHtml(html)) });
}

function comicAlbum(id) {
  const site = base();
  const root = host.parseHtml(getText(site, "/comic/" + encodeURIComponent(String(id || ""))));
  const chapters = [];
  walk(root, function (node) {
    if (!hasClass(node, "comics-chapters")) return;
    const link = first(node, function (item) { return item.tag === "a"; });
    const title = textOf(link || node);
    if (!title) return;
    chapters.push({ id: String(chapters.length), title: title, sort: chapters.length + 1 });
  });
  if (!chapters.length) throw new Error("没有找到章节");
  return envelope(site, {
    book: {
      id: String(id || ""),
      title: textOf(first(root, function (node) { return node.tag === "h1" && hasClass(node, "comics-detail__title"); })),
      author: textOf(first(root, function (node) { return node.tag === "h2" && hasClass(node, "comics-detail__author"); })),
      tags: texts(root, "span", "tag-list"),
      cover: coverOf(root),
      chapters: chapters
    }
  });
}

function comicChapter(id, albumId) {
  const html = chapterText("/baozimhapp/comic/chapter/" +
    encodeURIComponent(String(albumId || "")) + "/0_" + encodeURIComponent(String(id || "")) + ".html");
  const pages = pageUrls(host.parseHtml(html));
  if (!pages.length) throw new Error("章节没有内容");
  return envelope(base(), {
    chapter: {
      id: String(id || ""),
      albumId: String(albumId || ""),
      title: "",
      tags: [],
      scrambleId: 0,
      pages: pages
    }
  });
}

function jsonBook(item) {
  const image = String(item.topic_img || "");
  return {
    id: String(item.comic_id || ""),
    title: String(item.name || ""),
    author: String(item.author || ""),
    tags: Array.isArray(item.type_names) ? item.type_names.map(function (tag) { return String(tag); }) : [],
    cover: image.indexOf("http") === 0 ? image : "https://static-tw.baozimh.com/cover/" + image
  };
}

function cards(root) {
  const items = [];
  const seen = {};
  walk(root, function (node) {
    if (!hasClass(node, "comics-card")) return;
    const link = first(node, function (item) { return item.tag === "a" && attr(item, "href"); });
    const id = slug(link ? attr(link, "href") : "");
    if (!id || seen[id]) return;
    seen[id] = true;
    const title = textOf(first(node, function (item) { return item.tag === "h3"; }));
    const image = first(node, function (item) { return item.tag === "amp-img" || item.tag === "img"; });
    items.push({
      id: id,
      title: title,
      author: "",
      tags: texts(node, "span", "tabs"),
      cover: image ? absolute(attr(image, "src")) : ""
    });
  });
  return items;
}

function texts(root, tag, className) {
  const parent = first(root, function (node) { return hasClass(node, className); });
  if (!parent) return [];
  const out = [];
  walk(parent, function (node) {
    if (node.tag !== tag) return;
    const text = textOf(node);
    if (text && out.indexOf(text) < 0) out.push(text);
  });
  return out;
}

function pageUrls(root) {
  const pages = [];
  function add(node) {
    const url = absolute(attr(node, "data-src") || attr(node, "src"));
    if (!url || pages.indexOf(url) >= 0 || !/\.(jpg|jpeg|png|webp|gif)(\?|$)/i.test(url)) return;
    pages.push(url);
  }
  walk(root, function (node) {
    if (hasClass(node, "comic-contain__item")) add(node);
  });
  if (pages.length) return pages;
  walk(root, function (node) {
    if (node.tag === "img") add(node);
  });
  return pages;
}

function coverOf(root) {
  const image = first(root, function (node) { return node.tag === "amp-img" || node.tag === "img"; });
  return image ? absolute(attr(image, "src")) : "";
}

function slug(href) {
  const parts = String(href || "").split("?")[0].split("/");
  for (let i = parts.length - 1; i >= 0; i--) if (parts[i]) return decodeURIComponent(parts[i]);
  return "";
}

function base() {
  const cached = String(host.cacheGet("site") || "");
  if (cached && sites.indexOf(cached) >= 0) return cached;
  return sites[0];
}

function siteOrder(preferred) {
  const order = [];
  if (preferred && sites.indexOf(preferred) >= 0) order.push(preferred);
  const cached = String(host.cacheGet("site") || "");
  if (cached && order.indexOf(cached) < 0 && sites.indexOf(cached) >= 0) order.push(cached);
  for (let i = 0; i < sites.length; i++) if (order.indexOf(sites[i]) < 0) order.push(sites[i]);
  return order;
}

function remember(name) {
  if (sites.indexOf(name) >= 0) host.cacheSet("site", name, 6 * 60 * 60 * 1000);
}

function pageOk(body) {
  const text = String(body || "");
  return text.length > 0 && text.indexOf("Just a moment") < 0;
}

function getJson(site, path) {
  const order = siteOrder(site);
  let last = null;
  for (let i = 0; i < order.length; i++) {
    try {
      const response = fetch(order[i], path);
      const body = String(response && response.body || "");
      if (!(response && response.status === 200 && pageOk(body))) {
        last = response;
        continue;
      }
      const data = JSON.parse(body);
      remember(order[i]);
      return data;
    } catch (error) {}
  }
  if (last && last.status) throw new Error("HTTP " + last.status);
  throw new Error("漫画站没有响应");
}

function getText(site, path) {
  const order = siteOrder(site);
  let last = null;
  for (let i = 0; i < order.length; i++) {
    try {
      const response = fetch(order[i], path);
      if (response && response.status === 200 && pageOk(response.body)) {
        remember(order[i]);
        return String(response.body || "");
      }
      last = response;
    } catch (error) {}
  }
  if (last && last.status) throw new Error("HTTP " + last.status);
  throw new Error("漫画站没有响应");
}

function chapterText(path) {
  let last = null;
  for (let i = 0; i < chapterSites.length; i++) {
    try {
      const response = fetch(chapterSites[i], path);
      const body = String(response && response.body || "");
      if (response && response.status === 200 && body.indexOf("Just a moment") < 0 && body.indexOf("comic-contain") >= 0) {
        return body;
      }
      last = response;
    } catch (error) {}
  }
  if (last && last.status) throw new Error("HTTP " + last.status);
  throw new Error("漫画站没有响应");
}

function fetch(site, path) {
  return host.fetch({
    url: "https://" + site + path,
    headers: { "User-Agent": ua, Referer: "https://" + site + "/" },
    timeoutMs: 20000,
    anyStatus: true,
    followRedirects: true
  });
}

function absolute(url) {
  const text = String(url || "").trim();
  if (!text) return "";
  if (text.indexOf("//") === 0) return "https:" + text;
  if (text.indexOf("http") === 0) return text;
  return text;
}

function envelope(site, payload) {
  payload.headers = {
    cookie: "",
    referer: "https://" + site + "/",
    userAgent: ua,
    requestedWith: ""
  };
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
