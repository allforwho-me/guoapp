const ua = "COPY/3.0.6";
const themeGroups = [{"id":"A","name":"A","children":[{"id":"aiqing","name":"愛情"},{"id":"aa","name":"AA"},{"id":"Uncensored","name":"無修正"}]},{"id":"B","name":"B","children":[{"id":"baihe","name":"百合"}]},{"id":"C","name":"C","children":[{"id":"changtiao","name":"長條"},{"id":"COLOR","name":"彩色"},{"id":"chuanyue","name":"穿越"},{"id":"chongsheng","name":"重生"},{"id":"comiket102","name":"C102"},{"id":"comiket103","name":"C103"},{"id":"comiket104","name":"C104"},{"id":"comiket100","name":"C100"},{"id":"comiket101","name":"C101"},{"id":"comiket99","name":"C99"},{"id":"comiket97","name":"C97"},{"id":"comiket105","name":"C105"},{"id":"comiket106","name":"C106"},{"id":"comiket96","name":"C96"},{"id":"comiket107","name":"C107"},{"id":"C98","name":"C98"},{"id":"comiket95","name":"C95"},{"id":"comiket108","name":"C108"}]},{"id":"D","name":"D","children":[{"id":"dongfang","name":"東方"},{"id":"danmei","name":"耽美"},{"id":"dushi","name":"都市"}]},{"id":"F","name":"F","children":[{"id":"fate","name":"FATE"}]},{"id":"G","name":"G","children":[{"id":"gedou","name":"格鬥"},{"id":"gaoxiao","name":"搞笑"}]},{"id":"H","name":"H","children":[{"id":"huanlexiang","name":"歡樂向"},{"id":"hougong","name":"後宮"}]},{"id":"J","name":"J","children":[{"id":"jiecao","name":"节操"},{"id":"jingji","name":"竞技"},{"id":"jianniang","name":"舰娘"},{"id":"jingsong","name":"惊悚"},{"id":"jizhan","name":"机战"}]},{"id":"K","name":"K","children":[{"id":"kehuan","name":"科幻"},{"id":"kongbu","name":"恐怖"}]},{"id":"L","name":"L","children":[{"id":"lizhi","name":"励志"},{"id":"lishi","name":"历史"},{"id":"loveLive","name":"LoveLive"}]},{"id":"M","name":"M","children":[{"id":"maoxian","name":"冒險"},{"id":"mengxi","name":"萌系"},{"id":"mohuan","name":"魔幻"},{"id":"meishi","name":"美食"}]},{"id":"Q","name":"Q","children":[{"id":"qihuan","name":"奇幻"},{"id":"qingxiaoshuo","name":"轻小说"},{"id":"qita","name":"其他"}]},{"id":"R","name":"R","children":[{"id":"rexue","name":"热血"}]},{"id":"S","name":"S","children":[{"id":"shenghuo","name":"生活"},{"id":"shengui","name":"神鬼"},{"id":"sige","name":"四格"},{"id":"shengcun","name":"生存"}]},{"id":"T","name":"T","children":[{"id":"teenslove","name":"TL"}]},{"id":"W","name":"W","children":[{"id":"weiniang","name":"伪娘"},{"id":"wuxia","name":"武侠"}]},{"id":"X","name":"X","children":[{"id":"xiaoyuan","name":"校园"},{"id":"xuanyi","name":"悬疑"},{"id":"xingzhuanhuan","name":"性转换"},{"id":"xianxia","name":"仙侠"}]},{"id":"Y","name":"Y","children":[{"id":"yinyuewudao","name":"音乐舞蹈"},{"id":"yishijie","name":"异世界"}]},{"id":"Z","name":"Z","children":[{"id":"zhichang","name":"职场"},{"id":"zhiyu","name":"治愈"},{"id":"zhentan","name":"侦探"},{"id":"zhanzheng","name":"战争"},{"id":"zhaixi","name":"宅系"},{"id":"zhuansheng","name":"转生"},{"id":"zazhifuzengxiezhenji","name":"雜誌附贈寫真集"}]}];
const secret = "M2FmMDg1OTAzMTEwMzJlZmUwNjYwNTUwYTA1NjNhNTM=";
const sites = [
  "api.copy2000.online",
  "api.copy-manga.com",
  "api.mangacopy.com",
  "api.copymanga.org",
  "api.copymanga.tv",
  "api.copymanga.net"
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
    name: "拷贝漫画",
    orders: [
      { id: "new", name: "最新" },
      { id: "hot", name: "热度" }
    ],
    groups: themeGroups
  };
}

function browseOf(order) {
  const raw = String(order || "");
  const cut = raw.indexOf("\n");
  if (cut < 0) return { sort: raw, group: "" };
  return { sort: raw.slice(0, cut), group: raw.slice(cut + 1) };
}

function themeOf(group) {
  const text = String(group || "");
  if (!text || text.length <= 1) return "";
  return text;
}

function comicSearch(page, query, order) {
  const text = String(query || "").trim();
  const offset = Math.max(0, (Number(page) || 1) - 1) * 30;
  const browse = browseOf(order);
  const ordering = browse.sort === "hot" ? "-popular" : "-datetime_updated";
  const theme = themeOf(browse.group);
  let path = text
    ? "/api/v3/search/comic?limit=30&offset=" + offset + "&q=" + encodeURIComponent(text) + "&q_type="
    : "/api/v3/comics?limit=30&offset=" + offset + "&ordering=" + ordering + "&platform=3";
  if (!text && theme) path += "&theme=" + encodeURIComponent(theme);
  return envelope({ items: books(rows(getJson(path))) });
}

function comicAlbum(id) {
  const key = encodeURIComponent(String(id || ""));
  const data = getJson("/api/v3/comic2/" + key + "?in_mainland=true&platform=3");
  const results = data.results || {};
  const comic = results.comic || {};
  const chapters = readChapters(String(id || ""), results.groups);
  return envelope({
    book: {
      id: String(comic.path_word || id || ""),
      title: String(comic.name || ""),
      author: authorOf(comic),
      tags: names(comic.theme, "name"),
      cover: String(comic.cover || ""),
      chapters: chapters
    }
  });
}

function comicChapter(id, albumId) {
  const data = getJson(
    "/api/v3/comic/" + encodeURIComponent(String(albumId || "")) +
    "/chapter2/" + encodeURIComponent(String(id || "")) +
    "?in_mainland=true&platform=3"
  );
  const chapter = ((data.results || {}).chapter) || {};
  const contents = chapter.contents || [];
  const urls = [];
  for (let i = 0; i < contents.length; i++) {
    if (contents[i] && contents[i].url) urls.push(widen(contents[i].url));
  }
  return envelope({
    chapter: {
      id: String(id || ""),
      albumId: String(albumId || ""),
      title: String(chapter.name || ""),
      tags: [],
      scrambleId: 0,
      pages: arrange(urls, chapter.words)
    }
  });
}

function readChapters(id, groups) {
  const paths = [];
  const keys = Object.keys(groups || {});
  for (let i = 0; i < keys.length; i++) {
    const path = groups[keys[i]] && groups[keys[i]].path_word;
    if (path) paths.push(String(path));
  }
  if (!paths.length) paths.push("default");
  const chapters = [];
  const seen = {};
  for (let p = 0; p < paths.length; p++) {
    let offset = 0;
    for (let guard = 0; guard < 30; guard++) {
      const data = getJson(
        "/api/v3/comic/" + encodeURIComponent(id) + "/group/" + encodeURIComponent(paths[p]) +
        "/chapters?limit=100&offset=" + offset + "&in_mainland=true&platform=3"
      );
      const list = ((data.results || {}).list) || [];
      for (let i = 0; i < list.length; i++) {
        const uuid = String(list[i].uuid || "");
        if (!uuid || seen[uuid]) continue;
        seen[uuid] = true;
        chapters.push({
          id: uuid,
          title: String(list[i].name || ("第" + (chapters.length + 1) + "话")),
          sort: chapters.length + 1
        });
      }
      const total = Number((data.results || {}).total || list.length);
      offset += list.length;
      if (!list.length || offset >= total) break;
    }
  }
  return chapters;
}

function books(list) {
  const items = [];
  for (let i = 0; i < list.length; i++) {
    const comic = list[i] && list[i].comic ? list[i].comic : list[i];
    const id = comic && comic.path_word ? String(comic.path_word) : "";
    if (!id) continue;
    items.push({
      id: id,
      title: String(comic.name || ""),
      author: authorOf(comic),
      tags: names(comic.theme, "name"),
      cover: String(comic.cover || "")
    });
  }
  return items;
}

function rows(data) {
  const results = data && data.results;
  if (!results) return [];
  if (Array.isArray(results.list)) return results.list;
  if (Array.isArray(results)) return results;
  return [];
}

function authorOf(comic) {
  const list = comic && comic.author;
  if (!Array.isArray(list) || !list.length) return "";
  return String(list[0].name || "");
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

function widen(url) {
  return String(url || "").replace(/([./])c\d+x\.[A-Za-z]+$/, "$1c1500x.webp");
}

function arrange(urls, words) {
  if (!Array.isArray(words) || words.length !== urls.length) return urls;
  const images = new Array(urls.length);
  for (let i = 0; i < urls.length; i++) {
    const index = Number(words[i]);
    if (index >= 0 && index < urls.length) images[index] = urls[i];
  }
  for (let i = 0; i < images.length; i++) if (!images[i]) return urls;
  return images;
}

function getJson(path) {
  const cached = host.cacheGet("api");
  const order = [];
  if (cached) order.push(String(cached));
  for (let i = 0; i < sites.length; i++) if (order.indexOf(sites[i]) < 0) order.push(sites[i]);
  let last = null;
  for (let i = 0; i < order.length; i++) {
    try {
      const response = host.fetch({
        url: "https://" + order[i] + path,
        headers: headers(),
        timeoutMs: 20000,
        anyStatus: true,
        followRedirects: true
      });
      if (!response || response.status !== 200) throw new Error("HTTP " + (response ? response.status : 0));
      const data = JSON.parse(String(response.body || ""));
      if (data && (data.results || data.code === 200)) {
        host.cacheSet("api", order[i], 6 * 60 * 60 * 1000);
        return data;
      }
      throw new Error("响应没有内容");
    } catch (error) {
      last = error;
    }
  }
  throw last || new Error("漫画站没有响应");
}

function headers() {
  const now = new Date();
  const stamp = String(Math.floor(now.getTime() / 1000));
  return {
    "User-Agent": ua,
    source: "copyApp",
    deviceinfo: remembered("deviceinfo", deviceInfo),
    dt: now.getFullYear() + "." + pad(now.getMonth() + 1) + "." + pad(now.getDate()),
    platform: "3",
    referer: "com.copymanga.app-3.0.6",
    version: "3.0.6",
    device: remembered("device", deviceName),
    pseudoid: remembered("pseudoid", pseudo),
    Accept: "application/json",
    region: "0",
    authorization: "Token",
    umstring: "b4c89ca4104ea9a97750314d791520ac",
    "x-auth-timestamp": stamp,
    "x-auth-signature": sign(stamp)
  };
}

function remembered(key, make) {
  const value = host.cacheGet(key);
  if (value) return String(value);
  const next = make();
  host.cacheSet(key, next, 30 * 24 * 60 * 60 * 1000);
  return next;
}

function deviceInfo() {
  return String(1000000 + byte(0) % 9000000) + "V-" + String(1000 + byte(1) % 9000);
}

function deviceName() {
  const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
  const bytes = host.randomBytes(12);
  return alphabet[bytes[0] % 26] + alphabet[bytes[1] % 26] + String(bytes[2] % 10) + alphabet[bytes[3] % 26] +
    "." + digits(bytes, 4, 6) + "." + digits(bytes, 10, 3);
}

function pseudo() {
  const alphabet = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
  const bytes = host.randomBytes(16);
  let out = "";
  for (let i = 0; i < bytes.length; i++) out += alphabet[bytes[i] % alphabet.length];
  return out;
}

function digits(bytes, from, count) {
  let out = "";
  for (let i = 0; i < count; i++) out += String(bytes[from + i] % 10);
  return out;
}

function byte(index) {
  return host.randomBytes(index + 1)[index];
}

function pad(value) {
  return value < 10 ? "0" + value : String(value);
}

function sign(stamp) {
  const key = host.base64Decode(secret);
  return host.hexEncode(hmac(key, host.utf8Encode(stamp)));
}

function hmac(key, message) {
  const block = 64;
  let raw = key;
  if (raw.length > block) raw = host.sha256(raw);
  const ipad = new Uint8Array(block);
  const opad = new Uint8Array(block);
  for (let i = 0; i < block; i++) {
    const value = i < raw.length ? raw[i] : 0;
    ipad[i] = value ^ 0x36;
    opad[i] = value ^ 0x5c;
  }
  return host.sha256(join(opad, host.sha256(join(ipad, message))));
}

function join(left, right) {
  const out = new Uint8Array(left.length + right.length);
  for (let i = 0; i < left.length; i++) out[i] = left[i];
  for (let i = 0; i < right.length; i++) out[left.length + i] = right[i];
  return out;
}

function envelope(payload) {
  payload.headers = {
    cookie: "",
    referer: "https://www.mangacopy.com/",
    userAgent: "Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36",
    requestedWith: ""
  };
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
