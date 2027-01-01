// 讀 QuestieDB baked 資料（QuestieDB_Forever.toc 的 metadata：Base64 → (zlib) → CBOR）。
// 只讀不寫。對照 QuestieDB/src/read/baked.lua、src/l10n/overlay.lua。
import { readFileSync } from "node:fs";
import { inflateSync } from "node:zlib";
import { createHash } from "node:crypto";

export const ADDONS = process.env.WOW_ADDONS || "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"; // 可用 WOW_ADDONS 指到別的安裝
const TOC = `${ADDONS}/QuestieDB/QuestieDB_Forever.toc`;
const AREA_MAP = `${ADDONS}/QuestieDB/support/Forever/Zones/areaIdToUiMapId.lua`;

function cbor(buf) {
  let i = 0;
  const len = (info) => {
    if (info < 24) return info;
    if (info === 24) return buf[i++];
    if (info === 25) { const v = buf.readUInt16BE(i); i += 2; return v; }
    if (info === 26) { const v = buf.readUInt32BE(i); i += 4; return v; }
    if (info === 27) { const v = Number(buf.readBigUInt64BE(i)); i += 8; return v; }
    if (info === 31) return -1;
    throw new Error("cbor: bad length " + info);
  };
  const half = (h) => {
    const e = (h >> 10) & 31, f = h & 1023, s = h & 32768 ? -1 : 1;
    if (e === 0) return s * 2 ** -14 * (f / 1024);
    if (e === 31) return f ? NaN : s * Infinity;
    return s * 2 ** (e - 15) * (1 + f / 1024);
  };
  const item = () => {
    const b = buf[i++], major = b >> 5, info = b & 31;
    if (major === 7) {
      if (info === 20) return false;
      if (info === 21) return true;
      if (info === 22 || info === 23) return null;
      if (info === 25) { const v = half(buf.readUInt16BE(i)); i += 2; return v; }
      if (info === 26) { const v = buf.readFloatBE(i); i += 4; return v; }
      if (info === 27) { const v = buf.readDoubleBE(i); i += 8; return v; }
      throw new Error("cbor: simple " + info);
    }
    const n = len(info);
    if (major === 0) return n;
    if (major === 1) return -1 - n;
    if (major === 2 || major === 3) {
      if (n < 0) { const parts = []; while (buf[i] !== 0xff) parts.push(item()); i++; return parts.join(""); }
      const s = buf.subarray(i, i + n); i += n;
      return s.toString("utf8");
    }
    if (major === 4) {
      const a = [];
      if (n < 0) { while (buf[i] !== 0xff) a.push(item()); i++; } else for (let k = 0; k < n; k++) a.push(item());
      return a;
    }
    if (major === 5) {
      const m = new Map();
      const pair = () => { const k = item(); m.set(k, item()); };
      if (n < 0) { while (buf[i] !== 0xff) pair(); i++; } else for (let k = 0; k < n; k++) pair();
      return m;
    }
    if (major === 6) return item(); // tag：直接取內容
    throw new Error("cbor: major " + major);
  };
  return item();
}

// Lua 式表：CBOR map 的整數鍵 1..n → 陣列（索引 0 = 第 1 個）；其他維持 Map
const get = (t, k) => (t instanceof Map ? t.get(k) : Array.isArray(t) ? t[k - 1] : undefined);
const list = (t) => (t instanceof Map ? [...t.values()] : Array.isArray(t) ? t : []);

// 本機 QuestieDB 版本：TOC 的 Version 加檔案雜湊（同一個版號也可能更新資料）
export const localVersion = () => {
  const toc = readFileSync(TOC);
  return `${(toc.toString("utf8").match(/^## Version: ([^\r\n]+)/m) || [])[1]} toc-sha256:${createHash("sha256").update(toc).digest("hex").slice(0, 12)}`;
};
// tools/questiedb-snapshot.tsv：Data 建置時用到的任務欄位（路線任務與它們的前置）。CI 的 questiedb-guard.lua、questiedb-drift.mjs 讀它
export const SNAPSHOT_COLS = ["陣營", "任務ID", "最低等級", "等級", "種族", "職業", "前置全部", "前置任一", "互斥", "後續", "起點（NPC;物件;物品）", "起始物品掉落怪數", "目標（怪;物件;物品）", "目標文字"];
export const SNAPSHOT_GONE = "（QuestieDB 沒有這個任務）";
export const readSnapshot = (text) => new Map(text.split(/\r?\n/).filter((l) => l && !l.startsWith("#")).map((l) => [l.split("\t").slice(0, 2).join("\t"), l]));
// 兩份快照裡同一筆任務的欄位變動（路線新增或拿掉的任務不列）
export const diffSnapshot = (before, after) => [...after].filter(([k, row]) => before.has(k) && before.get(k) !== row).map(([k, row]) => {
  const a = before.get(k).split("\t"), b = row.split("\t");
  if (b[2] === SNAPSHOT_GONE) return `- ${k.replace("\t", " ")}：QuestieDB 已沒有這個任務（原目標文字：${a[13] || "無"}）`;
  if (a[2] === SNAPSHOT_GONE) return `- ${k.replace("\t", " ")}：QuestieDB 新增這個任務`;
  return `- ${k.replace("\t", " ")}：` + SNAPSHOT_COLS.map((c, i) => a[i] !== b[i] && `${c} ${a[i] || "（空）"} → ${b[i] || "（空）"}`).filter(Boolean).join("；");
});

export function openQuestieDB() {
  const meta = new Map();
  for (const line of readFileSync(TOC, "utf8").split(/\r?\n/)) {
    if (!line.startsWith("## X-")) continue;
    const c = line.indexOf(": ");
    if (c > 0) meta.set(line.slice(3, c), line.slice(c + 2));
  }
  const stored = (key) => {
    const v = meta.get(key);
    const m = v && v.match(/^~(\d+)~$/);
    if (!m) return v;
    let s = "";
    for (let k = 1; k <= +m[1]; k++) s += meta.get(`${key}-${k}`);
    return s;
  };
  const b64 = (s) => Buffer.from(s, "base64");
  const ids = (type) => cbor(inflateSync(b64(stored(`X-${type}-IDS`))));
  const l10n = (type, locale) => {
    const s = stored(`X-l10n-${locale}-${type}`);
    return s ? cbor(inflateSync(b64(s))) : null;
  };

  const areaToUi = new Map();
  for (const m of readFileSync(AREA_MAP, "utf8").matchAll(/\[(\d+)\]\s*=\s*(\d+)/g)) areaToUi.set(+m[1], +m[2]);

  const cache = { Quest: new Map(), Npc: new Map(), Object: new Map(), Item: new Map() };
  const names = {};
  const loadType = (type) => {
    if (names[type]) return names[type];
    const idList = list(ids(type));
    const pos = new Map(idList.map((id, k) => [id, k]));
    const cols = { zhTW: l10n(type, "zhTW"), zhCN: l10n(type, "zhCN") };
    names[type] = { idList, pos, cols };
    return names[type];
  };
  // Missing localized rows from the Forever quest and item tooltips. Columns 1 and 2
  // match the baked schema (name and quest objective); an updated baked row wins.
  const missingLocaleRows = {
    Item: {280459: {zhTW: {1: "水晶灌注鱗片"}, esES: {1: "Escama imbuida con cristales"}, esMX: {1: "Escama de cristal imbuido"}, ptBR: {1: "Escama Infusa com Cristal"}}},
    Quest: {87494: {
      zhTW: {1: "微晶污染", 2: ["將水晶灌注鱗片交給托爾瓦‧尋路者。"]},
      esES: {1: "Contaminación de microcristales", 2: ["Llévale la escama imbuida con cristales a Torwa Abrecaminos."]},
      esMX: {1: "Contaminación microcristálica", 2: ["Llévale la escama de cristal imbuido a Torwa Abrecaminos."]},
      ptBR: {1: "Contaminação microcristalina", 2: ["Leve a Escama Infusa com Cristal a Torwa Mateiro."]}
    }}
  };
  const localName = (type, id, locale) => {
    // Forever NPC 11058 and tobacco 13172 use the renamed shopkeeper.
    if (type === "Npc" && id === 11058 && locale === "zhTW") return "艾茲拉‧格里姆";
    if (locale === "zhTW" && LOCAL_FIX[type]?.[id]) return LOCAL_FIX[type][id];
    const t = loadType(type);
    const col = get(t.cols[locale], 1);
    const p = t.pos.get(id);
    return (p === undefined || !col ? undefined : get(col, p + 1)) ?? missingLocaleRows[type]?.[id]?.[locale]?.[1];
  };
  const row = (type, id) => {
    if (cache[type].has(id)) return cache[type].get(id);
    const s = stored(`X-${type}-${id}-S`);
    const r = s ? cbor(b64(s)) : null;
    cache[type].set(id, r);
    return r;
  };
  const field = (type, id, f) => {
    const r = row(type, id);
    const v = get(r, f);
    if (v !== undefined) return v;
    const s = stored(`X-${type}-${id}-${f}`);
    return s ? cbor(b64(s)) : undefined;
  };

  // QuestieDB 1.1.3（11/19）退步、用永恆客戶端資料核對過的欄位（證據見 ROUTE-AUDIT.md「QuestieDB 1.1.3 資料變動」）：
  // 前置任一：客戶端 nextQuestId 兩條導引都指向該任務；種族：客戶端 raceMask 0x10（只有不死族）
  const QUEST_FIX = {
    // QuestieDB Forever 1.1.20：交阿拉基的聖甲蟲後向迪瑟斯領鑰匙，補建置用 1.1.14 的接交點。
    5511: { startNpcs: [11057], endNpcs: [11057] },
    // Forever #3505 與 #91497 共用 NPC，QuestieDB 1.1.15 仍指向經典版物件 151286。https://github.com/Questie/Questie/issues/8825
    3505: { endNpcs: [247449], endObjects: [] },
    // 部落天裔日誌有 30、6126–6128（Polestar #1328/#3380/#2395）。兩條鏈保留原前置及職業。
    ...Object.fromEntries([27,28,30,31,6126,6127,6128,6129,6130].map(id => [id, { races: 32 + 2 ** 33 }])),
    935: { preSingle: [934, 7383] }, 5244: { preSingle: [5249, 5250] }, 6101: { preSingle: [6063, 94013] }, 95809: { preSingle: [95647] },
    91862: { races: 16 }, 94440: { races: 16 }, 96204: { races: 16 },
    96003: { sourceItem: 271879 }, // 永恆客戶端 startItemId：接任時配發無盡影響之眼
    8254: { next: 8255 }, 8255: { preSingle: [8254] }, // 12/06 版把牧師鏈 8254→8255 斷成 8254 指向自己
    // 12/06 版把海加爾山中立任務標成只有聯盟種族（races 0x4D）；兩陣營路線都走這段
    ...Object.fromEntries([90487, 90647, 92171, 92612, 93747, 93759, 95568, 95569, 95611, 96796, 96930].map((id) => [id, { races: 0 }])),
    469: { next: 0 }, // 12/06 版把每日運送接到小鱷魚皮 484，兩個是各自獨立的任務
    // QuestieDB a8454a6、5ff89e9 與永恆任務資料一致。聖典最低 54，珠串是 57 級任務、54 可接。
    7483: { reqLevel: 54 }, 7484: { reqLevel: 54 }, 7485: { reqLevel: 54 },
    93925: { level: 57 },
    94888: { next: 94890 }, // 12/06 版拿掉了「一個士兵都不能少」接「把他的頭帶來」的導引
  };
  // 繁中名退步：A-Me 01 沒有繁中名、Warlord Goretooth 是督軍（沿用 1.1.2 的名稱）
  const LOCAL_FIX = { Npc: { 9623: "艾米 01", 9077: "督軍高圖斯" } };
  // 任務目標數量更正（QuestieDB 和遊戲不符）：任務 ID → [原字, 更正]，套在繁中 obj、英文 objEn、其他語系 l10nObj 三處
  // 4145：QuestieDB 11/19 版繁中短文只寫兩種各 10；永恆版任務要求是四種各 5（https://nether.wowhead.com/forever/tooltip/quest/4145?locale=10）
  // 97284：QuestieDB 繁中只寫「殺死燃刃獸人」；永恆版要四種各 4（https://urgametips.com/wow-forever/quest-guides/vahlarriels-vengeance-burning-blade-thunder-axe/）。1459：「7瓶」的量詞建置數不到，改「7份」
  // 4182：1.1.14 修回目標次序，繁簡中文仍漏第 3 項。台服任務追蹤實錄為 15、10、4、1。
  const OBJ_FIX = {
    4182: [["10條黑色龍人和1條黑色幼龍", "10條黑色龍人、4條火鱗龍人和1條黑色幼龍"], ["10条黑色龙兽和1条黑色幼龙", "10条黑色龙兽、4条火鳞龙人和1条黑色幼龙"]],
    97284: [["殺死燃刃獸人", "殺死4個火刃占兆師、4個燃刃劫奪者、4個燃刃老兵和4個燃刃魔僕"]], 1459: [["收集7瓶", "收集7份"]], 545: [["12 Elemental Slaves", "8 Elemental Slaves"]], 5212: [["10", "20"]], 5214: [["弗拉斯·希亞比", "艾茲拉‧格里姆"], ["希亞比的煙草", "格里姆的特級煙草"]], 96063: [["5", "8"], ["пять", "восемь"]], 4145: [["殺掉10個血瓣花鞭笞者和10個血瓣花捕獸者", "殺掉5個血瓣花鞭笞者、5個血瓣花捕獸者、5個血瓣花掠奪者和5個血瓣花猛擊者"]] }; // 氣態黃金：遊戲內要 8 瓶
  const fixObj = (id, l) => OBJ_FIX[id] ? l.map((t) => typeof t === "string" ? OBJ_FIX[id].reduce((s, [a, b]) => s.split(a).join(b), t) : t) : l;

  // The Forever client lists the starter item, minimum level and Un'Goro zone for 87494.
  // Earlier QuestieDB bundles omit these fields. Prefer the baked row when populated.
  const missingQuestFields = { 87494: { min: 45, zone: 490, startItems: [280459] } };
  const quest = (id) => {
    if (!row("Quest", id)) return null;
    const starts = field("Quest", id, 2), ends = field("Quest", id, 3);
    return { ...questRow(id, starts, ends), ...QUEST_FIX[id] };
  };
  const questRow = (id, starts, ends) => {
    const fallback = missingQuestFields[id];
    const startItems = list(get(starts, 3));
    return {
      id,
      en: field("Quest", id, 1),
      zhTW: localName("Quest", id, "zhTW"),
      zhCN: localName("Quest", id, "zhCN"),
      obj: (() => { const t = loadType("Quest"); const c = get(t.cols.zhTW, 2); const p = t.pos.get(id); const v = c && p !== undefined ? get(c, p + 1) : undefined; return fixObj(id, list(v ?? missingLocaleRows.Quest[id]?.zhTW?.[2] ?? field("Quest", id, 8))); })(),
      reqLevel: field("Quest", id, 4) || fallback?.min || 0,
      level: field("Quest", id, 5) || 0,
      races: field("Quest", id, 6) || 0,
      classes: field("Quest", id, 7) || 0,
      startNpcs: list(get(starts, 1)), startObjects: list(get(starts, 2)), startItems: startItems.length ? startItems : fallback?.startItems || [],
      endNpcs: list(get(ends, 1)), endObjects: list(get(ends, 2)),
      preGroup: list(field("Quest", id, 12)), preSingle: list(field("Quest", id, 13)),
      exclusiveTo: list(field("Quest", id, 16)),
      sourceItem: field("Quest", id, 11) || 0,
      requiredSourceItems: list(field("Quest", id, 21)),
      objEn: fixObj(id, list(field("Quest", id, 8)).filter((x) => typeof x === "string")), // enUS 目標文字（英文介面用）
      zoneOrSort: field("Quest", id, 17) || fallback?.zone || 0,
      next: field("Quest", id, 22) || 0,
      flags: field("Quest", id, 23) || 0, // 2＝隊伍一起接（護送類：一人接，隊友跳確認框）
    };
  };
  // spawns：{ [areaId] = {{x,y},...} } → [{ map(uiMapID), x, y }]
  const spawnsOf = (type, id) => {
    const sp = field(type, id, type === "Npc" ? 7 : 4);
    if (!(sp instanceof Map) && !Array.isArray(sp)) return [];
    const out = [];
    const entries = sp instanceof Map ? [...sp.entries()] : sp.map((v, k) => [k + 1, v]);
    for (const [area, pts] of entries) {
      const map = areaToUi.get(+area);
      for (const p of list(pts)) {
        const x = get(p, 1), y = get(p, 2);
        if (map && typeof x === "number" && x >= 0) out.push({ map, x, y });
      }
    }
    return out;
  };
  const npc = (id) => row("Npc", id) && {
    id, en: field("Npc", id, 1), zhTW: localName("Npc", id, "zhTW"), zhCN: localName("Npc", id, "zhCN"),
    faction: field("Npc", id, 13), spawns: spawnsOf("Npc", id),
  };
  const object = (id) => row("Object", id) && {
    id, en: field("Object", id, 1), zhTW: localName("Object", id, "zhTW"), spawns: spawnsOf("Object", id),
  };

  // 名稱 → 任務 ID 索引（enUS、zhTW、zhCN）
  let nameIndex;
  const norm = (s) => String(s || "").replace(/[\s「」『』"'’‘“”·・：:，,。.!！?？（）()\-]/g, "").toLowerCase();
  const questsByName = (name) => {
    if (!nameIndex) {
      nameIndex = new Map();
      const t = loadType("Quest");
      const add = (n, id) => { const k = norm(n); if (!k) return; if (!nameIndex.has(k)) nameIndex.set(k, []); nameIndex.get(k).push(id); };
      for (const [k, col] of [["zhTW", get(t.cols.zhTW, 1)], ["zhCN", get(t.cols.zhCN, 1)]]) {
        if (col) t.idList.forEach((id, p) => { const n = get(col, p + 1); if (n) add(n, id); });
      }
      for (const id of t.idList) add(field("Quest", id, 1), id);
    }
    return [...new Set(nameIndex.get(norm(name)) || [])];
  };

  // 任務要打的怪：[{ lvl, elite, kind: "kill" | "drop" }]（依 QuestieDB objectives 的順序：先怪物、後物品）
  const mobLevel = (id) => {
    const lo = field("Npc", id, 4), hi = field("Npc", id, 5);
    if (typeof lo !== "number") return null;
    const zh = localName("Npc", id, "zhTW");
    return { id, lvl: (lo + (typeof hi === "number" ? hi : lo)) / 2, hi: typeof hi === "number" ? hi : lo, elite: [1, 2].includes(field("Npc", id, 6)), friendly: field("Npc", id, 13) || "", name: zh || field("Npc", id, 1), en: field("Npc", id, 1), zhMissing: !zh };
  };
  // QuestieDB 掉落表裡的測試／停用怪：英文名「TEST …」開頭或「… UNUSED」結尾，而且沒有生成點（TEST WOLF (ALPHA FIRST)、Shambling Skeleton UNUSED…）。不列進目標，也不算進怪物等級
  const placeholder = (id) => /^TEST |(^| )UNUSED$/.test(field("Npc", id, 1) || "") && !spawnsOf("Npc", id).length;
  // 1.1.14 的追蹤資料會把候選怪移入第 5 群，或只留下附近怪。只修已核對的組合，
  // 不把整群候選名單當成多個擊殺計數。快照與路線讀同一個順序。
  const objectives = (id) => {
    const obj = field("Quest", id, 10);
    if (![4182, 92645, 92745, 96303, 96986].includes(id)) return obj;
    const ids = list(get(obj, 1)).map(c => get(c, 1)).join(",");
    const candidates = list(get(obj, 5)).flatMap(c => list(get(c, 1)));
    let targets;
    if (id === 4182 && ids === "7047,7040,7044,7041") targets = [7047, 7040, 7041, 7044];
    if (id === 92645 && !ids && candidates.includes(252666)) targets = [252666];
    if (id === 92745 && ids === "1426" && candidates.includes(1236)) targets = [1236, 1426];
    if (id === 96303 && ids === "249493") targets = [3681]; // 用樹枝釋放小精靈
    if (id === 96986 && ids === "269127") targets = [247126]; // 墓地騎士，不是莫德菈的影像
    if (!targets) return obj;
    const fixed = new Map(obj instanceof Map ? obj : obj.map((v, i) => [i + 1, v]));
    fixed.set(1, targets.map(n => [n]));
    return fixed;
  };
  // 日誌順序只用於純拾取任務。混合事件、掉落、多個來源或重生點均沿用原導航。
  const fixedPickups = (id, map) => {
    const obj = objectives(id), items = list(get(obj, 3));
    if (items.length < 2 || list(obj).some(group => group != null && group !== get(obj, 3))) return;
    const points = [];
    for (const item of items) {
      const it = get(item, 1), objects = list(field("Item", it, 3));
      if (objects.length !== 1 || list(field("Item", it, 2)).length) return;
      const spawns = object(objects[0])?.spawns;
      if (spawns?.length !== 1 || spawns[0].map !== map) return;
      const { x, y } = spawns[0];
      if (points.some(([key, px, py]) => key === it || (px === x && py === y))) return;
      points.push([it, x, y]);
    }
    return points;
  };
  // 物品列排在擊殺、物件之後，保留包括非怪物掉落的物品 ID 以比對日誌。
  const objectiveItems = id => list(get(objectives(id), 3)).map(it => get(it, 1));
  const questMobs = (id, purchasedItems, localDrops) => {
    const obj = objectives(id);
    const out = [];
    for (const c of list(get(obj, 1))) {
      const m = mobLevel(get(c, 1));
      out.push(m ? { ...m, kind: "kill", npcIds: [m.id], names: [m.name], namesEn: [m.en], zhMissing: m.zhMissing, text: get(c, 2) } : null);
    }
    // 物件目標（第 2 群）：遊戲內目標順序是 怪、物件、物品，留位置才對得上
    for (const o of list(get(obj, 2))) {
      const name = localName("Object", get(o, 1), "zhTW") || field("Object", get(o, 1), 1);
      out.push(name ? { kind: "object", objectIds: [get(o, 1)], objects: [name], objectsEn: [field("Object", get(o, 1), 1)].filter(Boolean) } : null);
    }
    for (const it of list(get(obj, 3))) {
      if (purchasedItems?.has(get(it, 1))) {
        out.push(null); // 保留日誌的目標序號，只略過這一項的擊殺來源
        continue;
      }
      const sources = localDrops?.get(get(it, 1)) || list(field("Item", get(it, 1), 2));
      const drops = [...sources].filter((n) => !placeholder(n)).map(mobLevel).filter(Boolean);
      if (drops.length) {
        // 永恆的同名副本變體有 9999 級佔位值（如 #8422）。保留目標名，但不納入經驗估算。
        const known = drops.filter(d => d.lvl !== 9999);
        const lvl = known.length ? known.reduce((a, d) => a + d.lvl, 0) / known.length : 0;
        out.push({ lvl, hi: Math.min(...drops.map((d) => d.hi)), elite: drops.every((d) => d.elite), kind: "drop", npcIds: drops.slice(0, 8).map(d => d.id), names: drops.slice(0, 8).map((d) => d.name), namesEn: drops.slice(0, 8).map((d) => d.en), zhMissing: drops.slice(0, 8).some((d) => d.zhMissing) });
      } else {
        // 不是怪物掉的：看是不是地上的物件（箱子、植物…）
        const oids = list(field("Item", get(it, 1), 3));
        const objs = oids.map((o) => localName("Object", o, "zhTW") || field("Object", o, 1)).filter(Boolean);
        const objsEn = oids.map((o) => field("Object", o, 1)).filter(Boolean);
        out.push(objs.length ? { kind: "object", objectIds: oids, objects: [...new Set(objs)].slice(0, 3), objectsEn: [...new Set(objsEn)].slice(0, 3) } : null);
      }
    }
    return out;
  };

  // 繁中名 → 英文名（NPC、物品；英文介面用）。同名多筆取第一個有英文名的
  const enIndex = {};
  const enByZh = (type, zh) => {
    if (!enIndex[type]) {
      enIndex[type] = new Map();
      const t = loadType(type);
      for (const loc of ["zhTW", "zhCN"]) {
        const col = get(t.cols[loc], 1);
        if (col) t.idList.forEach((id, p) => { const n = get(col, p + 1); if (n && !enIndex[type].has(norm(n))) enIndex[type].set(norm(n), id); });
      }
    }
    const id = enIndex[type].get(norm(zh));
    return id === undefined ? undefined : field(type, id, 1);
  };
  const itemEn = (id) => field("Item", id, 1);
  // 其他語系（Route_<locale>.lua 用）：名稱（第 1 欄）與任務目標文字（第 2 欄）；英文名 → ID（同名取第一個）
  const locCols = {};
  const locCol = (type, loc, k) => {
    const key = type + loc;
    if (!(key in locCols)) locCols[key] = l10n(type, loc);
    return get(locCols[key], k);
  };
  const l10nAt = (type, id, loc, k) => { const p = loadType(type).pos.get(id); const col = locCol(type, loc, k); return (p === undefined || !col ? undefined : get(col, p + 1)) ?? missingLocaleRows[type]?.[id]?.[loc]?.[k]; };
  const l10nName = (type, id, loc) => { const v = l10nAt(type, id, loc, 1); return typeof v === "string" && v ? v : undefined; };
  const l10nObj = (id, loc) => fixObj(id, list(l10nAt("Quest", id, loc, 2)).filter((x) => typeof x === "string" && x));
  const enIds = {};
  const idByEn = (type, en) => {
    if (!enIds[type]) { enIds[type] = new Map(); for (const id of loadType(type).idList) { const n = field(type, id, 1); if (typeof n === "string" && !enIds[type].has(n)) enIds[type].set(n, id); } }
    return enIds[type].get(en);
  };
  // 快照列（不含陣營欄）：QUEST_FIX、OBJ_FIX 套用後的值；起始物品掉落怪數＝起始物品裡掉落來源最多的怪物種數（2 以上算隨機掉落）
  const snapshot = (id) => {
    const q = quest(id);
    if (!q) return null;
    const obj = objectives(id);
    return [id, q.reqLevel, q.level, q.races, q.classes, q.preGroup.join(","), q.preSingle.join(","), q.exclusiveTo.join(","), q.next,
      [q.startNpcs, q.startObjects, q.startItems].map((a) => a.join(",")).join(";"), Math.max(0, ...q.startItems.map((it) => list(field("Item", it, 2)).length)), [1, 2, 3].map((k) => list(get(obj, k)).map((c) => get(c, 1)).join(",")).join(";"),
      q.obj.filter((t) => typeof t === "string").join(" / ").replace(/\s+/g, " ")].join("\t");
  };
  return { field, quest, npc, object, questsByName, questMobs, objectiveItems, fixedPickups, allQuestIds: () => loadType("Quest").idList, norm, enByZh, itemEn, l10nName, l10nObj, idByEn, snapshot };
}

// 一群點取最密集一群的中心（同地圖、距離 5 以內算一群）
export function clusterCenter(points) {
  if (!points.length) return null;
  let best = null;
  for (const p of points) {
    const near = points.filter((q) => q.map === p.map && Math.hypot(q.x - p.x, q.y - p.y) <= 5);
    if (!best || near.length > best.length) best = near;
  }
  const n = best.length;
  return { map: best[0].map, x: +(best.reduce((s, q) => s + q.x, 0) / n).toFixed(1), y: +(best.reduce((s, q) => s + q.y, 0) / n).toFixed(1) };
}

// 命令列：node questiedb.mjs <名稱或ID>...
if (process.argv[1] && process.argv[1].endsWith("questiedb.mjs")) {
  const db = openQuestieDB();
  for (const a of process.argv.slice(2)) {
    const idsFound = /^\d+$/.test(a) ? [+a] : db.questsByName(a);
    for (const id of idsFound) {
      const q = db.quest(id);
      if (!q) { console.log(a, "無資料"); continue; }
      const s = q.startNpcs[0] && db.npc(q.startNpcs[0]);
      const e = q.endNpcs[0] && db.npc(q.endNpcs[0]);
      console.log(JSON.stringify({ id, en: q.en, zhTW: q.zhTW, obj: q.obj, lvl: q.level, min: q.reqLevel, races: q.races, zone: q.zoneOrSort,
        pre: [...q.preGroup, ...q.preSingle], start: s && `${s.zhTW || s.en} ${JSON.stringify(clusterCenter(s.spawns))}`,
        end: e && `${e.zhTW || e.en} ${JSON.stringify(clusterCenter(e.spawns))}` }));
    }
  }
}
