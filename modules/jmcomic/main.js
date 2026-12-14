const version = "2.1.13";
const tokenSecret = "185Hcomic3PAPP7R";
const contentSecret = "18comicAPPContent";
const domainSecret = "diosfjckwpqpdfjkvnqQjsik";
const userAgent = "Mozilla/5.0 (Linux; Android 9; V1938CT Build/PQ3A.190705.11211812; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/91.0.4472.114 Safari/537.36";
const requestedWith = "com.JMComic3.app";
const ttl = 6 * 60 * 60 * 1000;
const builtinApi = ["www.cdnhjk.net", "www.cdngwc.cc", "www.cdngwc.net", "www.cdngwc.club"];
const builtinImage = ["cdn-msp.jmapiproxy1.cc", "cdn-msp.jmapiproxy2.cc", "cdn-msp2.jmapiproxy2.cc", "cdn-msp3.jmapiproxy2.cc", "cdn-msp.jmapinodeudzn.net", "cdn-msp3.jmapinodeudzn.net"];
const domainLists = [
  "https://rup4a04-c01.tos-ap-southeast-1.bytepluses.com/newsvr-2025.txt",
  "https://rup4a04-c02.tos-cn-hongkong.bytepluses.com/newsvr-2025.txt",
  "https://rup4a04-c03.tos-cn-beijing.bytepluses.com.cn/newsvr-2025.txt"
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
  return { ok: true };
}

function comicSearch(page, query, order) {
  prepare();
  const text = String(query || "");
  const data = text
    ? apiGet("/search", { main_tag: "0", search_query: text, page: String(page || 1), o: order || "mr", t: "a" })
    : apiGet("/categories/filter", { page: String(page || 1), order: "", c: "0", o: order || "mr" });
  const redirect = data && data.redirect_aid != null ? String(data.redirect_aid) : "";
  if (redirect && redirect !== "0") return envelope({ redirect: redirect, items: [] });
  return envelope({ items: books(data && data.content) });
}

function comicAlbum(id) {
  prepare();
  return envelope({ book: readAlbum(String(id || ""), true) });
}

function comicChapter(id, albumId) {
  prepare();
  const chapterId = String(id || "");
  const data = apiGet("/chapter", { id: chapterId });
  const owner = data && data.series_id != null ? String(data.series_id) : "";
  const resolved = owner && owner !== "0" ? owner : String(albumId || "");
  const hostName = imageHosts()[0];
  return envelope({
    chapter: {
      id: chapterId,
      albumId: resolved,
      title: chapterTitle(data || {}),
      tags: texts(data && data.tags),
      scrambleId: scrambleId(chapterId, resolved),
      pages: fileNames(data && data.images).map(function (file) {
        return "https://" + hostName + "/media/photos/" + chapterId + "/" + file;
      })
    }
  });
}

function prepare() {
  if (host.cacheGet("ready") === "1") return;
  refreshDomains();
  try {
    const data = apiGet("/setting", {});
    const name = hostOf(data && data.img_host);
    if (name) host.cacheSet("imageHost", name, ttl);
  } catch (error) {}
  host.cacheSet("ready", "1", ttl);
}

function refreshDomains() {
  for (let i = 0; i < domainLists.length; i++) {
    try {
      const data = JSON.parse(decrypt(plainGet(domainLists[i]).trim(), "", domainSecret));
      const servers = data && data.Server;
      if (!servers || typeof servers.length !== "number" || !servers.length) continue;
      const hosts = [];
      for (let j = 0; j < servers.length; j++) {
        const name = hostOf(servers[j]);
        if (name && hosts.indexOf(name) < 0) hosts.push(name);
      }
      if (!hosts.length) continue;
      for (let j = 0; j < builtinApi.length; j++) {
        if (hosts.indexOf(builtinApi[j]) < 0) hosts.push(builtinApi[j]);
      }
      const current = apiHosts();
      if (current.length && hosts.indexOf(current[0]) >= 0) {
        hosts.splice(hosts.indexOf(current[0]), 1);
        hosts.unshift(current[0]);
      }
      host.cacheSet("apiHosts", JSON.stringify(hosts), ttl);
      return;
    } catch (error) {}
  }
}

function apiHosts() {
  const raw = host.cacheGet("apiHosts");
  if (raw) {
    try {
      const list = JSON.parse(String(raw));
      if (list && list.length) return list;
    } catch (error) {}
  }
  return builtinApi.slice();
}

function imageHosts() {
  const preferred = String(host.cacheGet("imageHost") || "");
  const hosts = preferred ? [preferred] : [];
  for (let i = 0; i < builtinImage.length; i++) {
    if (hosts.indexOf(builtinImage[i]) < 0) hosts.push(builtinImage[i]);
  }
  return hosts;
}

function promote(name) {
  const hosts = apiHosts();
  const index = hosts.indexOf(name);
  if (index <= 0) return;
  hosts.splice(index, 1);
  hosts.unshift(name);
  host.cacheSet("apiHosts", JSON.stringify(hosts), ttl);
}

function apiGet(path, query) {
  let last = null;
  let thin = null;
  const hosts = apiHosts();
  for (let i = 0; i < hosts.length; i++) {
    try {
      const decoded = apiGetHost(hosts[i], path, query);
      if (!isThin(path, decoded)) {
        promote(hosts[i]);
        return decoded;
      }
      thin = decoded;
    } catch (error) {
      last = error;
    }
  }
  if (thin) return thin;
  throw last || new Error("漫画站没有响应");
}

function isThin(path, data) {
  return path === "/chapter" && fileNames(data && data.images).length === 0;
}

function apiGetHost(name, path, query) {
  const secret = path === "/chapter_view_template" ? contentSecret : tokenSecret;
  const stamp = String(Math.floor(Date.now() / 1000));
  const headers = {
    token: md5hex(stamp + secret),
    tokenparam: stamp + "," + version,
    "User-Agent": userAgent,
    Referer: "https://" + name + "/",
    "Accept-Language": "zh-CN,zh;q=0.9"
  };
  const cookie = cookieHeader();
  if (cookie) headers.Cookie = cookie;
  const response = host.fetch({
    url: "https://" + name + path + queryString(query),
    headers: headers,
    timeoutMs: 20000,
    anyStatus: true,
    followRedirects: true
  });
  absorb(response && response.headers);
  if (!response || response.status !== 200) throw new Error("HTTP " + (response ? response.status : 0));
  const body = String(response.body || "");
  if (path === "/chapter_view_template") return { text: body };
  const raw = JSON.parse(body);
  const data = raw && raw.data;
  if (typeof data === "string" && data) {
    const decoded = JSON.parse(decrypt(data, stamp, tokenSecret));
    if (decoded && typeof decoded === "object") return decoded;
  }
  if (data && typeof data === "object") return data;
  throw new Error("响应没有内容");
}

function plainGet(url) {
  const response = host.fetch({
    url: url,
    headers: { "User-Agent": userAgent },
    timeoutMs: 20000,
    anyStatus: true,
    followRedirects: true
  });
  if (!response || response.status !== 200) throw new Error("HTTP " + (response ? response.status : 0));
  return String(response.body || "");
}

function readAlbum(id, redirect) {
  const data = apiGet("/album", { id: id });
  const series = data && data.series_id != null ? String(data.series_id) : "";
  if (redirect && series && series !== "0" && series !== id) return readAlbum(series, false);
  return book(data, chaptersOf(data && data.series));
}

function books(value) {
  const list = asList(value);
  const out = [];
  const seen = {};
  for (let i = 0; i < list.length; i++) {
    if (!list[i] || typeof list[i] !== "object") continue;
    const item = book(list[i], []);
    if (!item.id || seen[item.id]) continue;
    seen[item.id] = true;
    out.push(item);
  }
  return out;
}

function book(data, chapters) {
  const id = data && data.id != null ? String(data.id) : "";
  return {
    id: id,
    title: data && data.name != null ? String(data.name) : "",
    author: texts(data && data.author).join(" "),
    tags: texts(data && data.tags).concat(texts(data && data.category && data.category.title)).concat(texts(data && data.category_sub && data.category_sub.title)),
    cover: "https://" + imageHosts()[0] + "/media/albums/" + id + "_3x4.jpg",
    chapters: chapters || []
  };
}

function chaptersOf(value) {
  const list = asList(value);
  const out = [];
  for (let i = 0; i < list.length; i++) {
    const item = list[i];
    if (!item || typeof item !== "object" || item.id == null || String(item.id) === "") continue;
    out.push({ id: String(item.id), title: chapterTitle(item), sort: parseInt(item.sort, 10) || 0 });
  }
  out.sort(function (a, b) {
    return a.sort === b.sort ? (a.id < b.id ? -1 : a.id > b.id ? 1 : 0) : a.sort - b.sort;
  });
  return out;
}

function chapterTitle(item) {
  const name = item && item.name != null ? String(item.name).trim() : "";
  if (name) return name;
  const sort = parseInt(item && item.sort, 10) || 0;
  return sort > 0 ? "第" + sort + "话" : "未命名章节";
}

function fileNames(images) {
  const raw = typeof images === "string" ? images.split(/[\s,]+/) : asList(images);
  const out = [];
  for (let i = 0; i < raw.length; i++) {
    const name = String(raw[i] == null ? "" : raw[i]).trim();
    if (name) out.push(name);
  }
  return out;
}

function labelOf(item) {
  if (item == null) return "";
  if (typeof item === "string") return item.trim();
  if (typeof item === "number") return String(item);
  if (typeof item === "object") {
    return String(item.name || item.title || item.tag_name || "").trim();
  }
  return "";
}

function texts(value) {
  if (value == null) return [];
  if (typeof value === "string") {
    return value.split(/[\s,，]+/).map(function (item) { return item.trim(); }).filter(Boolean);
  }
  const out = [];
  const list = asList(value);
  for (let i = 0; i < list.length; i++) {
    const name = labelOf(list[i]);
    if (name && out.indexOf(name) < 0) out.push(name);
  }
  return out;
}

function scrambleId(chapterId, albumId) {
  const key = "scramble:" + (albumId || chapterId);
  const cached = host.cacheGet(key);
  if (cached) return parseInt(cached, 10) || 220980;
  let value = 220980;
  try {
    const data = apiGet("/chapter_view_template", {
      id: chapterId,
      mode: "vertical",
      page: "0",
      app_img_shunt: "1",
      express: "off",
      v: String(Math.floor(Date.now() / 1000))
    });
    const match = /scramble_id\s*=\s*(\d+)/.exec(String(data && data.text || ""));
    if (match) value = parseInt(match[1], 10) || value;
  } catch (error) {}
  host.cacheSet(key, String(value), ttl);
  return value;
}

function envelope(extra) {
  const images = imageHosts();
  const apis = apiHosts();
  const result = {
    imageHost: images[0] || "",
    imageHosts: images,
    headers: {
      cookie: cookieHeader(),
      referer: "https://" + (apis[0] || builtinApi[0]) + "/",
      userAgent: userAgent,
      requestedWith: requestedWith
    }
  };
  const keys = Object.keys(extra || {});
  for (let i = 0; i < keys.length; i++) result[keys[i]] = extra[keys[i]];
  return result;
}

function cookieHeader() {
  const jar = loadJar();
  const keys = Object.keys(jar);
  const parts = [];
  for (let i = 0; i < keys.length; i++) parts.push(keys[i] + "=" + jar[keys[i]]);
  return parts.join("; ");
}

function loadJar() {
  const raw = host.cacheGet("cookies");
  if (!raw) return {};
  try {
    const parsed = JSON.parse(String(raw));
    return parsed && typeof parsed === "object" ? parsed : {};
  } catch (error) {
    return {};
  }
}

function absorb(headers) {
  const lines = asList(headers && (headers["Set-Cookie"] || headers["set-cookie"]));
  if (!lines.length) return;
  const jar = loadJar();
  let changed = false;
  for (let i = 0; i < lines.length; i++) {
    const pair = String(lines[i]).split(";")[0];
    const eq = pair.indexOf("=");
    if (eq <= 0) continue;
    jar[pair.slice(0, eq).trim()] = pair.slice(eq + 1).trim();
    changed = true;
  }
  if (changed) host.cacheSet("cookies", JSON.stringify(jar), ttl);
}

function decrypt(data, stamp, secret) {
  let text = String(data || "").replace(/\s+/g, "");
  while (text && text.charCodeAt(0) > 127) text = text.slice(1);
  const key = host.utf8Encode(md5hex(String(stamp) + secret));
  return host.utf8Decode(host.aesEcbDecrypt(key, host.base64Decode(text)));
}

function md5hex(text) {
  return host.hexEncode(host.md5(host.utf8Encode(text)));
}

function queryString(query) {
  const keys = Object.keys(query || {});
  const parts = [];
  for (let i = 0; i < keys.length; i++) {
    parts.push(encodeURIComponent(keys[i]) + "=" + encodeURIComponent(query[keys[i]] == null ? "" : query[keys[i]]));
  }
  return parts.length ? "?" + parts.join("&") : "";
}

function hostOf(value) {
  const text = String(value == null ? "" : value).trim();
  const match = /^(?:https?:\/\/)?([^\/:?#]+)/i.exec(text);
  return match ? match[1] : "";
}

function asList(value) {
  if (value == null) return [];
  if (typeof value === "string") return [value];
  if (typeof value.length === "number") {
    const out = [];
    for (let i = 0; i < value.length; i++) out.push(value[i]);
    return out;
  }
  return [value];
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
