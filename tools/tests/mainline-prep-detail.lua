-- From the project root: lua5.1 tools/tests/mainline-prep-detail.lua
-- 主線上的副本前置接取（1.13.36：奧格瑪 Nogg 的設備之戰 2841，05-d15 諾姆瑞根）：
-- NPC 直接跳出任務內容（QUEST_DETAIL）時，依即時日誌空位與前置設定決定是否接取。
local quest, prep = 2841, "05-d15"
local active, log = {}, {}
local now, offered = 100, quest
local handlers, accepted = {}, {}
local settings = {optional=true, dPre=true, auto=true}
function UnitFactionGroup() return "Horde" end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitRace() return "Orc", "Orc", 2 end
function UnitLevel() return 36 end
function UnitXP() return 0 end
function UnitXPMax() return 67100 end
function GetTime() return now end
function GetQuestID() return offered end
function IsShiftKeyDown() return false end
function AcceptQuest() accepted[#accepted + 1] = offered end
function CreateFrame()
  return {RegisterEvent=function() end, SetScript=function(_, event, handler) handlers[event] = handler end}
end
function wipe(t) for k in pairs(t) do t[k] = nil end end
SlashCmdList = {}

local ns = {
  C = {IsOnQuest=function(q) return active[q] end, IsReady=function() return false end,
       IsTurnedIn=function() return false end, LogQuestIDs=function() return log end,
       XPBuff=function() return false end, Position=function() end, ZoneTexts=function() end,
       Bind=function() end, Objectives=function() end},
  db = {skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, fpNodes={}, station="03-18"},
  UI = {Get=function(k) return settings[k] or false end},
  L = setmetatable({}, {__index=function(_, key) return key end}),
  msg = function() end,
  try = function(_, f, ...) return f(...) end,
}
for _, file in ipairs({"Data/Route.lua", "Engine.lua", "Core.lua"}) do
  assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
end
local E = ns.E
E.Build()
local st = assert(E.byId["03-18"])
local step
for _, w in ipairs(st.list) do if w.s.t == "accept" and w.s.q == quest then step = w.s end end
assert(step and step.when and step.when.dungeonPrep == prep, "2841 的主線接取是 05-d15 的副本前置")

local function fillLog(held)
  log = {}
  for k = 1, held do log[k] = 100000 + k end
end
local function tryAccept()
  local count = #accepted
  handlers.OnEvent(nil, "QUEST_DETAIL")
  now = now + 4
  return #accepted > count
end

local function checkCapacity(card)
  for held = 0, 40 do
    fillLog(held)
    assert(tryAccept() == (held < 40), ("%s，日誌已用 %d 格，有空位才自動接取"):format(card, held))
  end
end
checkCapacity("主卡尚未刷新")

fillLog(0)
ns.db.dNo[prep] = true
assert(not tryAccept(), "選「不打」不接")
ns.db.dNo[prep] = nil
settings.dPre = false
assert(not tryAccept(), "關閉副本前置不接")
settings.dPre = true
settings.optional = false
assert(not tryAccept(), "副本分頁的同一任務不能繞過主線的選做設定")
settings.optional = true
ns.db.skip["a:" .. quest] = true
assert(not tryAccept(), "手動略過不接")
ns.db.skip["a:" .. quest] = nil
assert(tryAccept(), "恢復前置設定後可以接取")
-- 設諾姆瑞根為目標，再回到主線，兩種卡片都依即時空位接取。
local upvalue
for i = 1, math.huge do
  local key = debug.getupvalue(handlers.OnUpdate, i)
  if key == "lastState" then upvalue = i; break end
  if not key then break end
end
assert(upvalue, "inject the state Core's regular refresh supplies")
local gnomeregan = assert(E.byId[prep])
E.RunDungeon(gnomeregan)
assert(ns.db.station == prep and ns.db.dungeonFrom == "03-18")
debug.setupvalue(handlers.OnUpdate, upvalue, {st = gnomeregan, steps = {}})
checkCapacity("副本卡")
fillLog(39)
settings.optional, settings.dPre = false, false
assert(tryAccept(), "手選副本時，依該副本的必接步驟接取")
settings.optional, settings.dPre = true, true
ns.db.station, ns.db.dungeonFrom = "03-18", nil
debug.setupvalue(handlers.OnUpdate, upvalue, E.Locate(st))
checkCapacity("回到主線卡")
print("Mainline dungeon prep: QUEST_DETAIL checks live capacity before refresh, on the dungeon card and back on the main card")
