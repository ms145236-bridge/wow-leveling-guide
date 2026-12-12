// 刷怪點：tools/farm-spots.md → addon/ShengLeveling/Data/Farm.lua
// 怪物座標從 QuestieDB 的出生點算最密集的地方；名稱用 names-<語系>.md ＞ QuestieDB 該語系 ＞ 英文
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { openQuestieDB, clusterCenter } from "./questiedb.mjs";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const LOCALES = ["enUS", "zhCN", "deDE", "frFR", "esES", "esMX", "ruRU", "koKR", "ptBR"];
const db = openQuestieDB();

const rows = readFileSync(join(ROOT, "tools", "farm-spots.md"), "utf8").split(/\r?\n/)
  .filter((l) => /^\|\s*\d+-\d+\s*\|/.test(l))
  .map((l) => l.split("|").slice(1, -1).map((c) => c.trim()));

// 物品快照：{ 收購價, 綁定, 品質, 類別 }（tools/farm-items.mjs 產生）
const itemInfo = new Map(readFileSync(join(ROOT, "tools", "farm-items.tsv"), "utf8").split(/\r?\n/)
  .filter((l) => /^\d/.test(l)).map((l) => l.split("\t")).map(([id, , sell, bond, quality, cls]) => [+id, { sell: +sell, bond: +bond, quality: +quality, cls: +cls }]));

const lua = (v) => {
  if (v === undefined || v === null || v === "") return "nil";
  if (typeof v === "number") return String(v);
  if (typeof v === "string") return JSON.stringify(v);
  if (Array.isArray(v)) return "{" + v.map(lua).join(",") + "}";
  return "{" + Object.entries(v).filter(([, x]) => x !== undefined && x !== "").map(([k, x]) => `${/^\d+$/.test(k) ? `[${k}]` : k}=${lua(x)}`).join(",") + "}";
};

const problems = [];
const mobIds = new Set();
const STYLE = { 近戰: undefined, 施法: "cast", 遠程: "ranged" };
const TROUBLE = ["恐懼", "逃跑", "叫人", "隱身", "召喚", "緩速", "昏迷", "沉默", "治療"];
const spots = rows.map(([lv, ids, mapCol, kph, coin, junk, boe, drops, only, danger, style, trouble, note], i) => {
  const where = `farm-spots.md 第 ${i + 1} 列`;
  const [a, b] = lv.split("-").map(Number);
  const [map, anchor] = mapCol.split("@"); // 1433@42,35：只算這個座標附近的出生點
  const [ax, ay] = anchor ? anchor.split(",").map(Number) : [];
  const mobs = ids.split(/[,，]/).map((x) => +x.trim()).filter(Boolean).map((id) => {
    const n = db.npc(id);
    if (!n) { problems.push(`${where}：QuestieDB 沒有 NPC ${id}`); return null; }
    mobIds.add(id);
    const lo = db.field("Npc", id, 4), hi = db.field("Npc", id, 5);
    return { id, lv: [lo, typeof hi === "number" ? hi : lo], spawns: n.spawns };
  }).filter(Boolean);
  const pts = mobs.flatMap((m) => m.spawns).filter((p) => (!map || p.map === +map) && (!anchor || Math.hypot(p.x - ax, p.y - ay) <= 8));
  const c = clusterCenter(pts);
  if (!c) problems.push(`${where}：算不出座標（沒有出生點${map ? "或地圖填錯" : ""}）`);
  const near = note.match(/約\s*([\d.]+)[,，]\s*([\d.]+)/);
  if (c && near && Math.hypot(near[1] - c.x, near[2] - c.y) > 8) problems.push(`${where}：說明寫 ${near[1]},${near[2]}，箭頭卻在 ${c.x},${c.y}`);
  const SIDE = { 部落: "Horde", 聯盟: "Alliance" };
  for (const [col, v] of [["陣營", only], ["危險", danger]]) if (v && !SIDE[v]) problems.push(`${where}：${col}欄只能寫 部落、聯盟 或留空`);
  if (style && !(style in STYLE)) problems.push(`${where}：打法欄只能寫 近戰、施法、遠程 或留空`);
  const troubles = trouble ? trouble.split(/[、,，]/).map((x) => x.trim()).filter(Boolean) : [];
  for (const t of troubles) if (!TROUBLE.includes(t)) problems.push(`${where}：麻煩欄不認得「${t}」（只能用 ${TROUBLE.join("、")}）`);
  // 掉落：{ 物品ID, 掉率%, 平均件數, 拍賣參考價, 商人收購價, 1＝綁定不能上拍賣場 }
  const loot = drops.split(/[;；]/).map((d) => d.trim()).filter(Boolean).map((d) => d.split(":").map(Number)).map(([id, rate, count, ah, vendor]) => {
    const it = itemInfo.get(id);
    if (!it) { problems.push(`${where}：farm-items.tsv 沒有物品 ${id}，先跑 node tools/farm-items.mjs`); return [id, rate, count, ah, vendor]; }
    const bound = it.bond === 1 || it.bond === 4;
    if (vendor !== it.sell) problems.push(`${where}：物品 ${id} 收購價寫 ${vendor}，應為 ${it.sell}`);
    if (bound && ah) problems.push(`${where}：物品 ${id} 是綁定物品，拍賣價要填 0`);
    if (it.quality === 0) problems.push(`${where}：物品 ${id} 是灰色物品，已算在雜物欄`);
    if ([2, 4].includes(it.cls) && [2, 3].includes(it.quality) && !bound) problems.push(`${where}：物品 ${id} 是裝綁綠藍裝，已算在裝綁欄`);
    return bound ? [id, rate, count, ah, vendor, 1] : [id, rate, count, ah, vendor];
  });
  if (new Set(loot.map((d) => d[0])).size !== loot.length) problems.push(`${where}：同一件物品列了兩次`);
  return {
    lv: [a, b], map: c?.map, x: c?.x, y: c?.y,
    mobs: mobs.map((m) => ({ id: m.id, lv: m.lv })),
    kph: +kph, coin: +coin || 0, junk: +junk || undefined, boe: +boe || undefined,
    drops: loot,
    only: SIDE[only], danger: SIDE[danger], note,
    // 打法：施法／遠程怪不好群拉 AOE，UI 標出來；麻煩＝會讓群拉變難的技能
    style: STYLE[style], trouble: troubles.length ? troubles : undefined,
  };
});

const names = { zhTW: {} };
for (const id of mobIds) names.zhTW[id] = db.npc(id).zhTW || db.npc(id).en;
for (const loc of LOCALES) {
  const nm = new Map();
  for (const nl of loc === "esMX" ? ["esMX", "esES"] : loc === "enUS" ? [] : [loc]) {
    let sec = "";
    for (const line of readFileSync(join(ROOT, "tools", `names-${nl}.md`), "utf8").split(/\r?\n/)) {
      if (line.startsWith("## ")) sec = line.trim();
      if (sec !== "## 已查到" || !line.startsWith("| ") || line.startsWith("| 類型")) continue;
      const cells = line.split("|").slice(1, -1).map((x) => x.trim());
      if (cells.length === 5 && cells[2] && cells[3] && !nm.has(cells[2])) nm.set(cells[2], cells[3]);
    }
  }
  names[loc] = {};
  for (const id of mobIds) {
    const en = db.npc(id).en;
    names[loc][id] = loc === "enUS" ? en : nm.get(en) || db.l10nName("Npc", id, loc) || en;
  }
}

// 物品名稱（列出值錢的掉落用）：QuestieDB 各語系 ＞ 英文
const itemIds = new Set(spots.flatMap((s) => s.drops.map((d) => d[0])));
const items = {};
for (const loc of ["zhTW", ...LOCALES]) {
  items[loc] = {};
  for (const id of itemIds) items[loc][id] = (loc !== "enUS" && db.l10nName("Item", id, loc)) || db.field("Item", id, 1) || undefined;
}

let out = "-- 由 tools/farm.mjs 產生，不要手改；改 tools/farm-spots.md 後重跑\nlocal _, MG = ...\n";
out += "MG.farm = {\n" + spots.map((s) => "  " + lua(s) + ",\n").join("") + "}\n";
out += "MG.farmNames = {\n" + Object.entries(names).map(([loc, t]) => `  ${loc}=${lua(t)},\n`).join("") + "}\n";
out += "MG.farmItems = {\n" + Object.entries(items).map(([loc, t]) => `  ${loc}=${lua(t)},\n`).join("") + "}\n";
writeFileSync(join(ROOT, "addon", "ShengLeveling", "Data", "Farm.lua"), out);
console.log(`刷怪點 ${spots.length} 個、怪物 ${mobIds.size} 種`);
if (problems.length) { console.log("需要處理：\n- " + problems.join("\n- ")); process.exitCode = 1; }
