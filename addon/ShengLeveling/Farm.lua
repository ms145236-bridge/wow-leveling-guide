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
local function auctionator(id)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not (api and api.GetAuctionPriceByItemID) then return nil end
  local p = MG.try("Auctionator", api.GetAuctionPriceByItemID, "ShengLeveling", id)
  return type(p) == "number" and p > 0 and p or nil
end
local itemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
function F.Price(id, ref, vendor)
  local sell = itemInfo and select(11, itemInfo(id)) or vendor or 0
  local scan = auctionator(id)
  local ah = (scan or ref or 0) * 0.95
  if sell >= ah then return sell, "vendor" end
  return ah, scan and "ah" or "ref"
end

local function names(loc) return MG.farmNames[loc] or MG.farmNames.enUS end

-- 一個點的數字：每隻經驗取點內怪物等級的中間值
function F.Calc(s, lv)
  local lo, hi = 99, 0
  for _, m in ipairs(s.mobs) do lo, hi = math.min(lo, m.lv[1]), math.max(hi, m.lv[2]) end
  local stable, all, ah = s.coin, s.coin, false
  for _, d in ipairs(s.drops) do
    local price, from = F.Price(d[1], d[4], d[5])
    local v = d[2] / 100 * (d[3] or 1) * price
    all = all + v
    if d[2] >= RARE then stable = stable + v end
    if from == "ah" then ah = true end
  end
  local ui, game = names(MG.uiLoc), names(MG.gameLoc)
  local first = s.mobs[1].id
  return {
    s = s, lo = lo, hi = hi,
    xph = s.kph * F.KillXP((lo + hi) / 2, lv),
    gph = s.kph * stable, gphAll = s.kph * all, ah = ah,
    -- 給 UI.GoGrind：箭頭指到最密集的點、巨集目標換成這種怪
    g = { mob = ui[first], mobG = game[first], lv = { s.lv[1], s.lv[2] }, map = s.map, x = s.x, y = s.y },
  }
end

-- 目前等級能打的點：等級範圍包含自己、不會灰；排序 mix＝金幣和經驗各自除以清單最大值再相加
function F.Spots(lv)
  local list, maxG, maxX = {}, 1, 1
  local faction = UnitFactionGroup("player")
  for _, s in ipairs(MG.farm or {}) do
    if lv >= s.lv[1] and lv <= s.lv[2] and s.map and (not s.only or s.only == faction) then
      local c = F.Calc(s, lv)
      c.danger = s.danger == faction
      list[#list + 1] = c
      maxG, maxX = math.max(maxG, c.gph), math.max(maxX, c.xph)
    end
  end
  local mode = MG.db.farmSort or "mix"
  local function score(c)
    if mode == "gold" then return c.gph elseif mode == "xp" then return c.xph end
    return c.gph / maxG + c.xph / maxX
  end
  table.sort(list, function(a, b) return score(a) > score(b) end)
  return list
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
