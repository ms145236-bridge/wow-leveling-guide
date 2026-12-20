-- T0.5 is a manual route. Use Forever quest IDs, independent of the generated route.
local side = arg[1]
assert(side == "Alliance" or side == "Horde")
local alliance = side == "Alliance"
-- Class, Alliance/Horde race, four upgrades per faction, left and right amulet chains.
local cases = {
  {"DRUID",   "NightElf","Tauren",  {84147,84163,84179,84195}, {84155,84171,84187,84203}, 8963,8967, 8986,8989},
  {"HUNTER",  "NightElf","Orc",     {84148,84164,84180,84196}, {84156,84172,84188,84204}, 8964,8968, 8988,8992},
  {"MAGE",    "Human",   "Troll",   {84149,84165,84181,84197}, {84157,84173,84189,84205}, 8962,8966, 8987,8991},
  {"PALADIN", "Dwarf",   "Scourge", {84150,84166,84182,84198}, {97411,97412,97413,97414}, 8965,8969, 8986,8989},
  {"PRIEST",  "Human",   "Troll",   {84151,84167,84183,84199}, {84158,84174,84190,84206}, 8965,8969, 8987,8991},
  {"ROGUE",   "Human",   "Orc",     {84152,84168,84184,84200}, {84159,84175,84191,84207}, 8964,8968, 8985,8990},
  {"SHAMAN",  "Dwarf",   "Tauren",  {97447,97448,97449,97450}, {84160,84176,84192,84208}, 8965,8969, 8986,8989},
  {"WARLOCK", "Gnome",   "Orc",     {84153,84169,84185,84201}, {84161,84177,84193,84209}, 8963,8967, 8988,8992},
  {"WARRIOR", "Gnome",   "Tauren",  {84154,84170,84186,84202}, {84162,84178,84194,84210}, 8962,8966, 8985,8990},
}
local raceIDs = {Human=1, Orc=2, Dwarf=3, NightElf=4, Scourge=5, Tauren=6, Gnome=7, Troll=8}
local class, race, active, ready, turned
function UnitFactionGroup() return side end
function UnitClass() return class, class end
function UnitRace() return race, race, raceIDs[race] end
local level, instance = 60
function UnitLevel() return level end
function IsInInstance() return instance ~= nil, "party" end
function GetInstanceInfo() return nil,nil,nil,nil,nil,nil,nil,instance end
function UnitXPMax() return 20000 end
function UnitXP() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local C = {}
function C.IsOnQuest(q) return q ~= nil and q == active end
function C.IsReady(q) return C.IsOnQuest(q) and ready end
function C.IsTurnedIn(q) return turned[q] or false end
function C.LogQuestIDs() return { active } end
function C.Position() return alliance and 1455 or 1454, 50, 50 end
function C.Bind() return "" end
function C.ZoneTexts() return "" end
function C.Objectives() return {} end
function C.GreenRange() return 8 end
function C.XPBuff() return false end
function C.HearthLeft() return 0 end
function C.RecallReady() return false end
local ns = {Macro={default={target="test"}},gameZh=true, uiZh=true, C=C, L=setmetatable({}, {__index=function(_,k) return k end})}
for _, file in ipairs({alliance and "Data/RouteA" or "Data/Route", "Engine", "UI", "Target"}) do
  assert(loadfile("addon/ShengLeveling/" .. file .. ".lua"))("ShengLeveling", ns)
end
ns.UI.Get = function(key) return key=="barWidth" and 340 or false end
-- Run the real banner render through its third text line without a game frame.
local widget = setmetatable({}, {__index=function() return function() end end})
local captured, stop = nil, {}
local mock = setmetatable({l3={SetText=function(_,v) captured=v; error(stop) end}}, {__index=function() return widget end})
for i=1,60 do
  if debug.getupvalue(ns.UI.Render,i)=="bar" then debug.setupvalue(ns.UI.Render,i,mock); break end
end
local function banner(state)
  local ok, err = pcall(ns.UI.Render,{state=state})
  assert(not ok and err==stop, tostring(err))
  return captured
end
ns.T.Shown=function() return false end
local E = ns.E
local inventory = {}
function GetItemCount(id) return inventory[id] or 0 end
local function station()
  E.Build()
  local st = assert(E.byId["04-64"], "missing manual T0.5 station")
  assert(st.name == "T0.5 套裝任務" and st.lv[1] == 60 and st.lv[2] == 60)
  assert(ns.UI.StationLevels(st) == "60")
  assert(not st.index and not st.dungeon and not E.Next(st), "T0.5 must remain manual")
  for _, main in ipairs(E.stations) do
    assert(main ~= st and E.Next(main) ~= st, "leveling diverted at " .. main.id)
  end
  assert(not E.Next(E.stations[#E.stations]), "unexpected leveling continuation")
  local rows, count = {}, 0
  ns.UI.AddRouteStations(rows)
  for i, row in ipairs(rows) do
    if row.st == st then
      count = count + 1
      assert(i > 1 and rows[i-1].st.id == "04-63", "T0.5 must follow Onyxia")
    end
  end
  assert(count == 1, "expected one T0.5 route entry")
  return st
end

for _, case in ipairs(cases) do
  class, race = case[1], case[alliance and 2 or 3]
  active, ready, turned, inventory = nil, false, {}, {}
  local upgrade = case[alliance and 4 or 5]
  local left, leftBoss, right, rightBoss = unpack(case, 6)
  local chain = {
    upgrade[1], alliance and 8922 or 8923, 8921, 8924, 8925, 8928, alliance and 8977 or 8978,
    upgrade[2], alliance and 8929 or 8930, 8945, 8946, 8947, 8948, 8949, 8950, 9015,
    upgrade[3], 8960, 8961, left, leftBoss, 8970, right, rightBoss, 8994, 8995, 8996,
    alliance and 8997 or 8998, upgrade[4],
  }
  local mainID = alliance and "04-59" or "04-60"
  ns.db = {optNote={}, skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, drop={}, fpNodes={}, station=mainID}
  local st = station()
  local main = assert(E.byId[mainID])
  assert(main.index and E.Current() == main, "lost saved leveling station")
  E.Select(st)
  assert(E.Current() == st)
  level = 57
  local low = E.Locate(st)
  assert(not low.cur and low.lowLv[1] == 58)
  assert(banner(low) == "差 1 級")
  level = 58
  assert(E.Locate(st).cur)
  level = 60
  local function inside(id, verb, q, target)
    instance = id
    local d, all = E.DungeonByInstance(id)
    assert(d, id)
    local state = E.InstanceState(d, all)
    local s = state and state.steps[1].s
    if verb then
      assert(s and s.q == q and s.t == verb and not s.map and not s.x and not s.more, "instance step " .. q .. " " .. verb)
      if verb=="turnin" and (q==8945 or q==8995) then assert(s.desc and banner(state)==s.desc) end
      if target then assert(ns.T.Targets(state)[1] == target, "instance target " .. target) end
    else
      for _, row in ipairs(state and state.steps or {}) do assert(row.s.q ~= q, "stale dungeon objective") end
    end
    instance = nil
  end
  local function expect(verb, q)
    local state = E.Locate(st)
    local s = state.cur and state.steps[state.cur].s
    assert(s and s.q == q and s.t == verb, ("%s expected %s %d, got %s %s"):format(
      class, verb, q, tostring(s and s.t), tostring(s and s.q)))
    return state
  end

  -- Only this class's pickups may be shown, including grayed-out future steps.
  local allowed, work = {}, {}
  for _, q in ipairs(chain) do allowed[q] = true end
  for _, q in ipairs({upgrade[1],8924,8925,8945,8949,9015,8961,left,leftBoss,8970,right,rightBoss,8995}) do
    work[q] = true
  end
  for _, q in ipairs(chain) do
    local state = expect("accept", q)
    assert(ns.Route.quests[q].tier05 and not ns.Route.offroute[q])
    assert(ns.UI.StepTitle(state.steps[state.cur].s):find("T0.5", 1, true))
    for i, row in ipairs(state.steps) do
      local s = row.s
      if s.q and not state.na[i] then
        assert(allowed[s.q], class .. " sees unrelated quest " .. s.q)
        if s.t == "do" and s.q == q then work[q] = true end
      end
    end
    local pickup = ({[8946]=329,[8949]=429,[8950]=429,[9015]=429,[8996]=229})[q]
    if pickup then inside(pickup, "accept", q) end
    active, ready = q, false
    if q == 8970 then
      E.Select(main)
      assert(E.Current() == main and E.PickStation() ~= st, "active amulet chain diverted leveling")
      E.Select(st)
    end
    if work[q] then expect("do", q) end
    if q == 8961 then
      inside(230,"do",q,"伊森迪奧斯領主")
      inside(229,"do",q,"烈焰衛士艾博希爾")
      inventory[21987] = 1
      inside(230,nil,q)
      inside(229,"do",q,"烈焰衛士艾博希爾")
      inventory[21987] = nil
    end
    local dungeon = ({[8945]=329,[8949]=429,[8950]=429,[9015]=230,[8966]=229,[8967]=429,
      [8968]=329,[8969]=289,[8989]=229,[8990]=429,[8991]=329,[8992]=289,[8994]=229,[8995]=229})[q]
    if dungeon then inside(dungeon,"do",q,q==8945 and "瑞文戴爾男爵" or nil) end
    if q == 8924 or q == 8961 then
      local parts = q == 8924 and {
        {21937,12,1451,"被折磨的德魯伊"}, {21936,12,1452,"受難的精靈貴族"}, {21935,12,1423,"無影僕從"}
      } or {
        {279415,1,1428,"執行官阿夏瑞爾"}, {21987,1,1427,"伊森迪奧斯領主"},
        {21988,1,1427,"烈焰衛士艾博希爾"}, {22014,1,1423,"軍需官米蘭達·布利洛克"}
      }
      local key
      for _, part in ipairs(parts) do
        if class == "PRIEST" then inventory[parts[#parts][1]] = parts[#parts][2] end
        if not inventory[part[1]] then
          inventory[part[1]] = part[2] - 1
          local at = expect("do", q)
          local row = at.steps[at.cur]
          assert(row.s.map == part[3] and (not key or row.key == key))
          key = row.key
          local targets = ns.T.Targets(at)
          assert(targets[1] == part[4], table.concat(targets,","))
          inventory[part[1]] = part[2]
        end
      end
    elseif q == leftBoss or q == rightBoss then
      local targets = ns.T.Targets(expect("do", q))
      assert(#targets == ((q == 8968 or q == 8991) and 2 or 1), table.concat(targets,","))
    elseif q == 8928 then
      assert(ns.T.Targets(expect("do", q))[1] == "維爾")
    end
    ready = true
    expect("turnin", q)
    local delivery = ({[8945]=329,[8948]=429,[8949]=429,[8950]=429,[8995]=229})[q]
    if delivery then inside(delivery, "turnin", q)
    elseif dungeon then inside(dungeon,nil,q) end
    active, turned[q] = nil, true
    if q == 9015 then
      -- Rebuild from the saved selection and server completion flags, without local step history.
      wipe(ns.db.latch)
      st = station()
      assert(E.Current() == st, "lost manual station after rebuild")
      expect("accept", upgrade[3])
    end
  end
  assert(not E.Locate(st).cur, class .. " did not finish T0.5")
  E.Select(main)
  assert(E.Current() == main and not E.Next(main), "lost leveling endpoint")
end
-- Use the same quest eligibility gate that handles quest dialogs, including
-- completed quests already in the log. Do not consume gear automatically.
local scripts = {}
function CreateFrame()
  return { RegisterEvent=function() end, SetScript=function(_,k,v) scripts[k]=v end }
end
SlashCmdList = {}
local completed = 0
function IsShiftKeyDown() return false end
function GetQuestID() return active end
function IsQuestCompletable() return true end
function CompleteQuest() completed=completed+1 end
function GetNumQuestChoices() return 1 end
function GetQuestReward() completed=completed+1 end
function GetTime() return 30 end
ns.try=function(_,fn,...) return fn(...) end
ns.UI.Get=function(key) return key=="auto" end
local function noop() end
ns.N = {Clear=noop,Forget=noop,Set=noop}
ns.P = {Clear=noop,Update=noop}
ns.I = {Update=noop}
ns.Clean = tostring
assert(loadfile("addon/ShengLeveling/Core.lua"))("ShengLeveling",ns)
active=alliance and 84154 or 84162
ready=true
local function turn()
  scripts.OnEvent(nil,"QUEST_PROGRESS")
  scripts.OnEvent(nil,"QUEST_COMPLETE")
end
ns.db.station="04-64"
turn()
ns.db.station="01-1"
turn()
assert(completed==0,"auto turn-in consumed T0")
active=alliance and 4182 or 4903
turn()
assert(completed>0,"ordinary auto turn-in failed")
-- Exercise Core's default instance view, including a bag event without QUEST_LOG_UPDATE.
for i = 1, 20 do
  local name = debug.getupvalue(ns.Refresh,i)
  if name == "ready" or name == "started" then debug.setupvalue(ns.Refresh,i,true) end
end
local renders, shown = 0
ns.T.Update = function(state) renders, shown = renders + 1, state end
ns.UI.SetHidden, ns.UI.Render, ns.UI.StopDungeonGuide = noop,noop,noop
ns.UI.Visible = function() return false end
ns.UI.Get = function(k) return k == "dungeonOnly" end
ns.db.station = "04-64"
active, ready, inventory, instance, level = 8961, false, {}, 230, 58
local reached
for _, row in ipairs(E.byId["04-64"].list) do
  if row.s.q == active then reached = true end
  if reached then turned[row.s.q] = nil end
end
wipe(ns.db.latch)
ns.Refresh(true)
assert(shown and shown.instance and ns.T.Targets(shown)[1] == "伊森迪奧斯領主")
inventory[21987] = 1
scripts.OnEvent(nil, "BAG_UPDATE_DELAYED")
scripts.OnUpdate(nil,0.3)
assert(renders == 2 and (not shown or ns.T.Targets(shown)[1] ~= "伊森迪奧斯領主"))
instance, level = nil, 59
ns.Refresh(true)
assert(ns.db.station=="04-64" and not shown.instance and ns.T.Targets(shown)[1]=="執行官阿夏瑞爾")
print("T0.5 " .. side .. " ok (9 classes)")
