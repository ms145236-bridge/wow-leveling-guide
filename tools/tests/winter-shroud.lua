-- The first order is available on the normal route. Never send players back for a refill.
local side, level, active, complete, delivered, objectives
local q = 92859
function UnitFactionGroup() return side end
function UnitRace()
  if side == "Alliance" then return "Human", "Human", 1 end
  return "Orc", "Orc", 2
end
function UnitClass() return "Hunter", "HUNTER" end
function UnitLevel() return level end
function UnitXP() return 0 end
function UnitXPMax() return 180800 end
function GetItemCount() return 0 end
function wipe(t) for k in pairs(t) do t[k]=nil end end
local function noop() end

for _, faction in ipairs({"Alliance", "Horde"}) do
  side, level, active, complete, delivered = faction, 55, false, false, false
  local alliance = side=="Alliance"
  local ns = {
    db={skip={},mark={},latch={},notNow={},pin={},fpNodes={},carry={},dNo={}},
    C={IsOnQuest=function(id) return id==q and active end,
       LogQuestIDs=function() return active and {q} or {} end,
       IsReady=function(id) return id==q and complete end,
       IsTurnedIn=function(id) return id==q and delivered end,
       Objectives=function(id) if id==q and active then return objectives end end,
       Position=function() return 1452,60.75,37.78 end,
       XPBuff=noop, ZoneTexts=noop, Bind=noop},
    L=setmetatable({}, {__index=function(_,k) return k end}),
    UI={Get=function() return false end}, Macro={default={target="target"}},
  }
  for _, f in ipairs({alliance and "Data/RouteA" or "Data/Route","Engine","Target"}) do
    assert(loadfile("addon/ShengLeveling/"..f..".lua"))("ShengLeveling",ns)
  end
  local E = ns.E
  E.Build()
  local st = E.byId["04-53"]
  local gorge = E.byId[alliance and "04-57" or "04-61"]
  assert(E.Next(st)==gorge and gorge.list[1].s.tag:find("冬泉蔽形藥水",1,true))
  local keys = {}
  for _, station in ipairs(ns.Route.stations) do
    for _, s in ipairs(station.steps) do
      assert(s.q~=98462)
      if s.q==q then
        assert(station.id==st.id and s.map==1452 and not s.opt)
        keys[#keys+1]=s.t
        if s.t~="do" then assert(s.x==60.75 and s.y==37.78) end
      end
    end
  end
  assert(table.concat(keys,",")=="accept,do,turnin")
  for _,row in ipairs(st.list) do if row.s.q~=q then ns.db.skip[row.key]=row.key end end
  local function current(key)
    local state=E.Locate(st)
    local row=state.cur and state.steps[state.cur]
    assert((row and row.key)==key,side.." expected "..tostring(key).." got "..tostring(row and row.key))
    return state
  end
  level=54
  current(nil)
  level=55
  current("a:92859")
  E.ToggleSkip("a:92859")
  current(nil)
  assert(not ns.db.skip["a:98462"])
  E.ToggleSkip("a:92859")
  active=true
  local info=ns.Route.quests[q]
  for i=1,2 do
    objectives={}
    for k,name in ipairs(info.drops) do
      table.insert(objectives,1,{text=name,kind="item",done=k~=i,need=5,have=k==i and 2 or 5})
    end
    local state=current("d:92859")
    local s=state.steps[state.cur].s
    assert(s.mobState==tostring(i) and s.x==s.mobPoints[i][1][2])
    assert(table.concat(ns.T.Targets(state),"|")==table.concat(info.tgo[i],"|"))
  end
  complete=true
  current("t:92859")
  active,delivered=false,true
  current(nil)
  -- Auto-switch waits until Hyjal. Check the actual current step on the Winterspring side.
  local exit=st.list[#st.list]
  ns.db.skip[exit.key]=nil
  ns.db.station=st.id
  ns.C.Position=function() return 1452,59.82,72 end
  local leaving=current(exit.key)
  assert(leaving.cur and leaving.tails[leaving.cur], side.." missing departure")
  local tip=leaving.steps[leaving.cur].s.tag or ""
  assert(tip:find("收寵物",1,true) and tip:find("冬泉蔽形藥水",1,true), side.." missing reminder")
  ns.C.Position=function() return 2482,87,74 end
  assert(current(nil).complete)
end
print("Both factions: first Winterspring shroud order, level gate, skip, drops and Hyjal departure passed")
