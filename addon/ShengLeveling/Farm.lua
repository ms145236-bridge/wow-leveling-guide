-- 刷怪分頁：依目前等級列出打怪點，算每小時經驗和金幣（資料在 Data\Farm.lua）
local _, MG = ...
local F = {}
MG.F = F
local SORTS = { "mix", "gold", "xp" }
local RARE = 3 -- 掉率低於 3% 的算稀有，「穩定」收入不算它

-- 經典版經驗公式：灰怪 0；比自己高最多算 4 級（每級 +5%）；比自己低照零差距表遞減
local function zeroDiff(lv)
  if lv < 8 then return 5 elseif lv < 10 then return 6 elseif lv < 12 then return 7 elseif lv < 16 then return 8
  elseif lv < 20 then return 9 elseif lv < 30 then return 11 elseif lv < 40 then return 12 elseif lv < 45 then return 13
  elseif lv < 50 then return 14 elseif lv < 55 then return 15 elseif lv < 60 then return 16 end
  return 17
end
local function grayLevel(lv)
  if lv <= 5 then return 0 elseif lv < 40 then return lv - math.floor(lv / 10) - 5 elseif lv < 60 then return lv - math.floor(lv / 5) - 1 end
  return 48
end
function F.KillXP(mob, lv)
  if lv >= 60 then return 0 end
  local base = lv * 5 + 45
  if mob >= lv then return base * (1 + 0.05 * math.min(mob - lv, 4)) end
  if mob <= grayLevel(lv) then return 0 end
  return base * (1 - (lv - mob) / zeroDiff(lv))
end

-- 單價（銅）：拍賣價 × 95%（有 Auctionator 掃描就用掃描價，沒有用內建台服參考價）和商人收購價，取高的
-- 永恆版的全域 GetItemInfo 可能是 nil，優先用 C_Item.GetItemInfo；物品資料還沒載入時用內建的收購價
-- 綁定物品（拾取綁定、任務物品）不能上拍賣場，只看收購價
local function auctionator(id)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not (api and api.GetAuctionPriceByItemID) then return nil end
  local p = MG.try("Auctionator", api.GetAuctionPriceByItemID, "ShengLeveling", id)
  return type(p) == "number" and p > 0 and p or nil
end
local itemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
function F.Price(id, ref, vendor, bound)
  local sell = itemInfo and select(11, itemInfo(id)) or vendor or 0
  if bound then return sell end
  local scan = auctionator(id)
  local ah = (scan or ref or 0) * 0.95
  return math.max(sell, ah)
end

local function names(loc) return MG.farmNames[loc] or MG.farmNames.enUS end
function F.ItemName(id) return (MG.farmItems[MG.uiLoc] or MG.farmItems.enUS)[id] or (itemInfo and itemInfo(id)) or ("#" .. id) end

-- 一個點的數字：每隻經驗取點內怪物等級的中間值
function F.Calc(s, lv)
  local lo, hi = 99, 0
  for _, m in ipairs(s.mobs) do lo, hi = math.min(lo, m.lv[1]), math.max(hi, m.lv[2]) end
  -- 掉錢、灰色雜物賣店、裝綁綠藍裝都算進穩定收入（每隻的期望值）
  local base = s.coin + (s.junk or 0) + (s.boe or 0)
  local stable, all = base, base
  local worth = {} -- 每隻的期望價值，由高到低：列出值錢的掉落
  for _, d in ipairs(s.drops) do
    local price = F.Price(d[1], d[4], d[5], d[6])
    local v = d[2] / 100 * (d[3] or 1) * price
    all = all + v
    if d[2] >= RARE then stable = stable + v end
    if v > 0 then worth[#worth + 1] = { id = d[1], rate = d[2], v = v } end
  end
  table.sort(worth, function(a, b) return a.v > b.v end)
  local ui, game = names(MG.uiLoc), names(MG.gameLoc)
  local first = s.mobs[1].id
  return {
    s = s, lo = lo, hi = hi,
    xph = s.kph * F.KillXP((lo + hi) / 2, lv),
    gph = s.kph * stable, gphAll = s.kph * all, worth = worth,
    -- 給 UI.GoGrind：箭頭指到最密集的點、巨集目標換成這種怪
    g = { mob = ui[first], mobG = game[first], lv = { s.lv[1], s.lv[2] }, map = s.map, x = s.x, y = s.y },
  }
end

-- 等級區間：1–3 … 55–57 每 3 級一段，再來 58–59 和 60（60 級只看金幣）；F.band 是選的那段，沒選過就是目前等級那段
local BANDS = {}
for lo = 1, 55, 3 do BANDS[#BANDS + 1] = { lo, lo + 2 } end
BANDS[#BANDS + 1] = { 58, 59 }
BANDS[#BANDS + 1] = { 60, 60 }
local function bandOf(lv)
  for i, b in ipairs(BANDS) do if lv <= b[2] then return i end end
  return #BANDS
end
function F.Band()
  local b = BANDS[F.band or bandOf(UnitLevel("player") or 1)]
  return b[1], b[2]
end
function F.Max() return (F.Band()) == 60 end
function F.ShiftBand(step)
  if step == 0 then F.band = nil; return end
  F.band = math.max(1, math.min(#BANDS, (F.band or bandOf(UnitLevel("player") or 1)) + step))
end

-- 選的區間能打的點：等級範圍和區間重疊；經驗用自己的等級算（不在區間內就用區間中間那級）
-- 排序 mix＝金幣和經驗各自除以清單最大值再相加
function F.Spots()
  local lo, hi = F.Band()
  local lv = UnitLevel("player") or 1
  if lv < lo or lv > hi then lv = math.min(lo + 1, hi) end
  local list, maxG, maxX = {}, 1, 1
  local faction = UnitFactionGroup("player")
  for _, s in ipairs(MG.farm or {}) do
    if s.lv[1] <= hi and s.lv[2] >= lo and s.map and (not s.only or s.only == faction) then
      local c = F.Calc(s, lv)
      c.danger = s.danger == faction
      list[#list + 1] = c
      maxG, maxX = math.max(maxG, c.gph), math.max(maxX, c.xph)
    end
  end
  local mode = F.Max() and "gold" or MG.db.farmSort or "mix"
  local function score(c)
    if mode == "gold" then return c.gph elseif mode == "xp" then return c.xph end
    return c.gph / maxG + c.xph / maxX
  end
  table.sort(list, function(a, b) return score(a) > score(b) end)
  return list
end
-- 金額字串（金、銀、銅圖示）：永恆版沒有 GetCoinTextureString，自己組
local COIN = { "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t", "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" }
function F.Coin(copper)
  copper = math.floor(copper)
  local parts = {}
  for i, v in ipairs({ math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100 }) do
    if v > 0 or (i == 3 and #parts == 0) then parts[#parts + 1] = v .. COIN[i] end
  end
  return table.concat(parts, " ")
end
function F.Sort() return MG.db.farmSort or "mix" end
function F.NextSort()
  local cur = F.Sort()
  for i, k in ipairs(SORTS) do if k == cur then MG.db.farmSort = SORTS[i % #SORTS + 1]; return end end
  MG.db.farmSort = "mix"
end
function F.MobNames(s)
  local ui, out = names(MG.uiLoc), {}
  for _, m in ipairs(s.mobs) do if not tContains(out, ui[m.id]) then out[#out + 1] = ui[m.id] end end -- 兩種怪同名（例如兩種灼熱熔岩蜘蛛）只寫一次
  return out
end
