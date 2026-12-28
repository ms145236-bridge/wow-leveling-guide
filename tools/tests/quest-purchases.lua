-- From the repository root: lua5.1 tools/tests/quest-purchases.lua
-- 濕地「第三艦隊」交件會消耗蜜酒，買酒和交件之間還有另一條任務線。
local active = {[484]=true, [279]=true, [463]=true, [288]=true, [942]=true, [95737]=true}
local ready, turned, bags = {[942]=true, [95737]=true}, {[741]=true}, {[4654]=1}
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Priest", "PRIEST" end
function UnitRace() return "Human", "Human", 1 end
function UnitLevel() return 25 end
function GetItemCount(id) return bags[id] or 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end

local db = {skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, fpNodes={["米奈希爾港"]=true}}
local C = {
  IsOnQuest=function(q) return active[q] end,
  IsReady=function(q) return ready[q] end,
  IsTurnedIn=function(q) return turned[q] end,
  Position=function() return 1437, 10.9, 59.64 end,
  ZoneTexts=function() end,
  Bind=function() end,
  XPBuff=function() return false end,
  LogQuestIDs=function() local ids = {} for q in pairs(active) do ids[#ids + 1] = q end return ids end,
  Objectives=function(q) return ready[q] and {} or {{done=false}} end,
}
local function loadEngine()
  local ns = {
    db=db, C=C, UI={Get=function(k) return k == "optional" end},
    L=setmetatable({}, {__index=function(_, key) return key end}),
  }
  for _, file in ipairs({"Data/RouteA.lua", "Engine.lua"}) do
    assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
  end
  ns.E.Build()
  return ns.E
end

local E = loadEngine()
local function expect(action, id, reason)
  local state = E.Locate(assert(E.byId["02-21"]))
  local cur = state.auto and state.steps[state.auto].s
  assert(cur and cur.t == action and (cur.item or cur.q) == id,
    reason .. "，實際為 " .. (cur and (cur.t .. " " .. tostring(cur.item or cur.q)) or "無"))
  for i, step in ipairs(state.steps) do
    if step.s.t == "buy" and step.s.item == 2594 then
      assert((state.done[i] or state.na[i] or false) == (action ~= "buy"), reason .. "，買酒狀態錯誤")
      return
    end
  end
  error("濕地缺少買蜜酒步驟")
end

expect("buy", 2594, "已接第三艦隊，空袋需先買蜜酒")
local goals = C.Objectives
C.Objectives = function(q) if q == 288 then return {} end return goals(q) end
expect("buy", 2594, "日誌暫無目標，空袋仍須買蜜酒")
C.Objectives = goals
bags[2594] = 1
expect("turnin", 942, "買到一壺就完成購買，先交化石")
ready[288] = true
active[942], ready[942], bags[4654], turned[942] = nil, nil, nil, true
expect("accept", 943, "交完化石可接下一段")
active[943] = true
expect("turnin", 288, "接完後回大副交第三艦隊")

-- QUEST_TURNED_IN 已到，交件查詢還未更新。重載後則只剩查詢結果。
active[288], ready[288], bags[2594], E.session[288] = nil, nil, nil, true
expect("turnin", 95737, "第三艦隊消耗蜜酒後應找凱特林，不再買酒")
turned[288] = true
E = loadEngine()
expect("turnin", 95737, "重載後第三艦隊已交，不再買酒")
-- 日誌可能比交件事件晚更新。物品已扣除但任務還在日誌時，也要認得已交。
active[288] = true
expect("turnin", 95737, "交件查詢已更新，日誌還沒移除第三艦隊")
active[288], turned[288] = nil, nil

local function needsBuy(station, item)
  local state = E.Locate(assert(E.byId[station]))
  for i, step in ipairs(state.steps) do
    if step.s.t == "buy" and step.s.item == item then
      return not (state.na[i] or state.done[i])
    end
  end
  error(station .. " missing buy " .. item)
end
assert(not needsBuy("02-21", 2594), "沒接第三艦隊不買蜜酒")
-- 針鋒相對是直接交桶的任務，日誌沒有收集麥酒的分項。
function UnitRace() return "Dwarf", "Dwarf", 3 end
E = loadEngine()
active[310], ready[310] = true, true
assert(needsBuy("01-4", 2686), "針鋒相對可交時仍可先買酒引開守衛")
turned[310] = true
assert(not needsBuy("01-4", 2686), "針鋒相對已交，日誌尚未刷新也不重買")
active[310], ready[310] = nil, nil
assert(not needsBuy("01-4", 2686), "交完針鋒相對不回頭買酒")
assert(needsBuy("02-14", 4371), "觀星仍可先買青銅管")
active[174] = true
C.Objectives = function() return {} end
assert(needsBuy("02-14", 4371), "觀星空目標不等於已有青銅管")
ready[174] = true
assert(not needsBuy("02-14", 4371), "觀星原生已可交不催買")
active[174], ready[174], turned[174] = nil, nil, true
assert(not needsBuy("02-14", 4371), "已交觀星不補買青銅管")
assert(not needsBuy("03-35", 2842), "未走破碎的項鏈不催買銀錠")
active[2198], bags[2842] = true, 4
assert(needsBuy("03-35", 2842), "持有項鏈任務可提早補銀錠")
active[2198], turned[2198], active[2199] = nil, true, true
assert(needsBuy("03-35", 2842), "昂貴的知識空目標時仍缺一塊銀錠")
C.Objectives = goals
bags[2842] = 5
assert(not needsBuy("03-35", 2842), "銀錠已足")
active[2199], turned[2199], bags[2842] = nil, true, nil
assert(not needsBuy("03-35", 2842), "交完昂貴的知識不再買銀錠")
print("quest-purchases: all passed")
