-- Regression for the optional Cortello trip at the end of the Western Plaguelands.
-- Use the shipped Alliance data, with a different journal and flight map for each case.
local race, raceID, level = "Human", 1, 55
local active, completed, position = {}, {}, {}
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Mage", "MAGE" end
function UnitRace() return race, race, raceID end
function UnitLevel() return level end
function UnitXPMax() return 7600 end
function UnitXP() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local db = { skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, fpNodes={} }
local ns = { C={}, db=db, UI={Get=function() return false end}, L=setmetatable({}, {__index=function(_, key) return key end}) }
ns.C.IsOnQuest = function(q) return active[q] end
ns.C.IsReady = function(q) return completed[q] end
ns.C.IsTurnedIn = function() return false end
ns.C.XPBuff = function() return false end
ns.C.Position = function() return unpack(position) end
ns.C.ZoneTexts = function() end
ns.C.Bind = function() end
ns.C.LogQuestIDs = function() return {} end
ns.C.Objectives = function() end -- Some clients expose completion before refreshing objective counters.
for _, file in ipairs({"Data/RouteA.lua", "Engine.lua"}) do
  assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
end
local E = ns.E

local turned, home, cd = {[625]=true}, "暴風城", 0
ns.gameZh=true
ns.C.IsTurnedIn=function(q) return turned[q] end
ns.C.Bind=function() return home end
ns.C.HearthLeft=function() return cd end
ns.C.ZoneTexts=function() return "", "", "" end
E.Build()
local west, east=assert(E.byId["04-55"]),assert(E.byId["04-56"])
local function check(st,expected)
  local state=E.Locate(st)
  local pending={}
  for i,row in ipairs(state.steps) do
    if not state.na[i] and not state.done[i] and not state.wait[i] then
      local s=row.s
      if st==west or s.t=="travel" then
        pending[#pending+1]=s.t..(s.q or "")..(s.way and (":"..s.way) or "")
      end
    end
  end
  local actual=table.concat(pending,",")
  assert(actual==expected,st.id..": expected "..expected..", got "..actual)
  return state
end
for _,r in ipairs(west.list) do
  if r.s.q==4986 then break end
  db.mark[r.key]=true
end
active[4986]=true
db.fpNodes["鷹巢山"]=true
position={1422,53.73,64.66}
check(west,"")
local direct=check(east,"travel")
for i,row in ipairs(direct.steps) do
  if not direct.na[i] and row.s.t=="travel" then assert(not row.s.text:find("鷹巢山")) end
end
active[626]=true
check(west,"goto,bind,turnin626")
db.skip["t:626"]=true
check(west,"")
db.skip["t:626"]=nil
position={1425,13.8,41.6}
check(east,"travel")
check(west,"bind,turnin626")
home="鷹巢山"
check(west,"turnin626")
position={1425,80.79,46.82}
active[626]=nil
turned[626]=true
check(west,"hearth")
cd=120
check(west,"hearth:1")
position={1422,53,65}
check(west,"")
print("Cortello detour and return travel passed")
