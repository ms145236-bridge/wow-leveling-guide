-- From the repository root: lua5.1 tools/tests/farm-prices.lua
-- 刷怪分頁的單價：拍賣淨價和收購價取高、沒有 Auctionator 或物品快取時的備用值、綁定物品不看拍賣價、收入不重複計；
-- 再用 tools/farm-items.tsv 核對 Data/Farm.lua 的每一筆掉落。
function GetLocale() return "zhTW" end
function UnitLevel() return 30 end
function UnitFactionGroup() return "Horde" end
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
local cache = {} -- 物品ID → 收購價；沒有就是還沒載入
C_Item = { GetItemInfo = function(id)
  if cache[id] then return "物品", nil, nil, nil, nil, nil, nil, nil, nil, nil, cache[id] end
end }

local MG = { db = {}, uiLoc = "zhTW", gameLoc = "zhTW", try = function(_, f, ...) return f(...) end }
assert(loadfile("addon/ShengLeveling/Data/Farm.lua"))("ShengLeveling", MG)
assert(loadfile("addon/ShengLeveling/Farm.lua"))("ShengLeveling", MG)
local F = MG.F

local fails = 0
local function check(cond, what)
  if not cond then fails = fails + 1; print("FAIL " .. what) else print("ok   " .. what) end
end
local function eq(a, b, what) check(math.abs(a - b) < 1e-6, what .. "（" .. a .. "）") end

-- 沒有 Auctionator
eq(F.Price(1, 0, 200), 200, "沒快取、沒參考價：用內建收購價")
eq(F.Price(1, 1000, 200), 950, "沒快取：參考價扣 5% 比收購價高")
eq(F.Price(1, 205, 200), 200, "參考價扣 5% 後比收購價低：賣商店")
cache[2] = 300
eq(F.Price(2, 0, 200), 300, "有快取：用遊戲裡的收購價")
cache[3] = 0
eq(F.Price(3, 0, 200), 0, "遊戲說賣不掉：不用內建收購價")
eq(F.Price(4), 0, "什麼都沒有：0")

-- 有 Auctionator
local scan = {}
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return scan[id] end } } }
scan[1] = 400
eq(F.Price(1, 1000, 200), 380, "有掃描價：不看參考價")
eq(F.Price(5, 1000, 200), 950, "這件沒掃到：退回參考價")
scan[1] = 100
eq(F.Price(1, 1000, 200), 200, "掃描價比收購價低：賣商店")
scan[1] = 90000
eq(F.Price(1, 90000, 200, 1), 200, "綁定物品：不看掃描價和參考價")
eq(F.Price(1, 0, 0, 1), 0, "綁定又賣不掉：0")

-- 一個點的收入：掉錢、雜物、裝綁各加一次，掉落照期望值；低於 3% 只進「含稀有」
local c = F.Calc({ lv = { 30, 32 }, mobs = { { id = 1, lv = { 30, 30 } } }, kph = 10, coin = 5, junk = 7, boe = 11,
  drops = { { 6, 50, 2, 0, 100 }, { 7, 1, 1, 0, 1000 } } }, 30)
eq(c.gph, 10 * (5 + 7 + 11 + 100), "穩定收入")
eq(c.gphAll, 10 * (5 + 7 + 11 + 100 + 10), "含稀有收入")
Auctionator = nil

-- 資料：和快照一致
local items = {}
for line in io.lines("tools/farm-items.tsv") do
  local id, _, sell, bond, quality, cls = line:gsub("\r", ""):match("^(%d+)\t([^\t]*)\t(%d+)\t(%d+)\t(%d+)\t(%d+)")
  if id then items[tonumber(id)] = { sell = tonumber(sell), bond = tonumber(bond), quality = tonumber(quality), cls = tonumber(cls) } end
end
local bad, n = {}, 0
for _, s in ipairs(MG.farm) do
  local seen = {}
  for _, d in ipairs(s.drops) do
    n = n + 1
    local it, where = items[d[1]], s.mobs[1].id .. " 的 " .. d[1]
    local bound = it and (it.bond == 1 or it.bond == 4)
    if not it then bad[#bad + 1] = where .. " 不在快照"
    elseif d[5] ~= it.sell then bad[#bad + 1] = where .. " 收購價 " .. tostring(d[5]) .. "，應為 " .. it.sell
    elseif bound ~= (d[6] == 1) or bound and d[4] ~= 0 then bad[#bad + 1] = where .. " 綁定標記或拍賣價不對"
    elseif it.quality == 0 then bad[#bad + 1] = where .. " 灰色物品和雜物重複計"
    elseif not bound and (it.cls == 2 or it.cls == 4) and (it.quality == 2 or it.quality == 3) then bad[#bad + 1] = where .. " 綠藍裝和裝綁重複計" end
    if seen[d[1]] or not (d[2] > 0 and d[2] <= 100) or d[3] < 1 then bad[#bad + 1] = where .. " 重複或掉率、件數不合理" end
    seen[d[1]] = true
  end
  if not (s.map and s.x and s.y) then bad[#bad + 1] = s.mobs[1].id .. " 沒有座標" end
  -- 說明裡寫的座標要和箭頭同一處
  local x, y = (s.note or ""):match("約%s*([%d.]+),([%d.]+)")
  if x and math.sqrt((x - s.x) ^ 2 + (y - s.y) ^ 2) > 8 then bad[#bad + 1] = s.mobs[1].id .. " 說明 " .. x .. "," .. y .. " 和箭頭 " .. s.x .. "," .. s.y .. " 不同處" end
end
check(n > 400 and #bad == 0, n .. " 筆掉落和快照一致" .. (#bad > 0 and "\n  " .. table.concat(bad, "\n  ") or ""))

-- 切斷的雷加斯犄角（235256）沒有快取、沒有掃描價時也要算到 200 銅
for _, s in ipairs(MG.farm) do
  for _, d in ipairs(s.drops) do
    if d[1] == 235256 then eq(F.Price(d[1], d[4], d[5], d[6]), 200, "切斷的雷加斯犄角備用價") end
  end
end
print(fails == 0 and "全部通過" or (fails .. " 項失敗"))
os.exit(fails == 0 and 0 or 1)
