// 刷怪點掉落物的收購價快照：tools/farm-spots.md 用到的物品 → tools/farm-items.tsv（來源 wago.tools 的 ItemSparse、Item）
// node tools/farm-items.mjs [版本]　換版本或新增掉落物時重跑；farm.mjs 和 tests/farm-prices.lua 用快照核對
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const BUILD = process.argv[2] || "1.60.1.71346";
const DIR = dirname(fileURLToPath(import.meta.url));
const OUT = join(DIR, "farm-items.tsv");
const ids = [...new Set(readFileSync(join(DIR, "farm-spots.md"), "utf8").split(/\r?\n/)
  .filter((l) => /^\|\s*\d+-\d+\s*\|/.test(l))
  .flatMap((l) => l.split("|")[8].split(/[;；]/).map((d) => parseInt(d, 10)).filter(Boolean)))].sort((a, b) => a - b);

const csv = (text) => {
  const rows = [[]];
  for (const m of text.matchAll(/(?:"((?:[^"]|"")*)"|([^,\r\n]*))(,|\r?\n|$)/g)) {
    rows.at(-1).push(m[1] !== undefined ? m[1].replaceAll('""', '"') : m[2]);
    if (m[3] !== ",") { if (m.index + m[0].length >= text.length) break; rows.push([]); }
  }
  return rows;
};
const table = async (name) => {
  const res = await fetch(`https://wago.tools/db2/${name}/csv?build=${BUILD}`, { headers: { "User-Agent": "addon-data-check/1.0" } });
  if (!res.ok) throw new Error(`${name}：HTTP ${res.status}`);
  const [head, ...rows] = csv(await res.text());
  return new Map(rows.map((r) => [+r[0], Object.fromEntries(head.map((h, i) => [h, r[i]]))]));
};
const sparse = await table("ItemSparse"), item = await table("Item");
// DB2 沒有的物品（熱修才下發）保留快照原本那列，要自己查證後手動填
const old = new Map(existsSync(OUT) ? readFileSync(OUT, "utf8").split(/\r?\n/).filter((l) => /^\d/.test(l)).map((l) => [parseInt(l, 10), l]) : []);
const missing = [];
const lines = ids.map((id) => {
  const s = sparse.get(id);
  if (s) return [id, s.Display_lang, s.SellPrice, s.Bonding, s.OverallQualityID, item.get(id)?.ClassID ?? "", BUILD].join("\t");
  if (!old.has(id)) missing.push(id);
  return old.get(id);
}).filter(Boolean);
writeFileSync(OUT, "# 由 tools/farm-items.mjs 產生。綁定：0 不綁、1 拾取、2 裝備、4 任務；品質：0 灰、1 白、2 綠、3 藍、4 紫；類別：2 武器、4 護甲\n# 物品ID\t名稱\t商人收購價（銅）\t綁定\t品質\t類別\t來源\n" + lines.join("\n") + "\n");
console.log(`物品 ${lines.length} 種`);
if (missing.length) { console.log(`DB2 查不到，要手動查證後加進 farm-items.tsv：${missing.join("、")}`); process.exitCode = 1; }
