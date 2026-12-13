-- From the project root: lua5.1 tools/tests/early-turnins.lua
local faction, map, x, y
local now, log, delivered = 0, {}, {}
local settings = {groupOn=true, groupMax=3, groupDist=8, detourOn=true, detourDist=3}
function UnitFactionGroup() return faction end
function UnitRace()
  if faction == "Alliance" then return "Human", "Human", 1 end
  return "Orc", "Orc", 2
end
function UnitClass() return "Hunter", "HUNTER" end
function UnitLevel() return 60 end
function UnitXP() return 0 end
function UnitXPMax() return 180800 end
function GetItemCount() return 0 end
function GetTime() return now end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local function noop() end

local function loadRoute(side)
  faction, log, delivered = side, {}, {}
  local ns = {
    C = {Position=function() return map, x, y end,
         IsOnQuest=function(q) return log[q] ~= nil end,
         IsReady=function(q) return log[q] == true end,
         IsTurnedIn=function(q) return delivered[q] end,
         LogQuestIDs=function()
           local ids = {}
           for q in pairs(log) do ids[#ids+1] = q end
           return ids
         end,
         Objectives=noop, ZoneTexts=noop, Bind=noop, XPBuff=noop},
    db = {skip={}, mark={}, latch={}, dNo={}, notNow={}, pin={}, carry={}, fpNodes={}},
    UI = {Get=function(k) return settings[k] end},
    L = setmetatable({}, {__index=function(_, k) return k end}),
  }
  for _, file in ipairs({side == "Alliance" and "Data/RouteA" or "Data/Route", "Engine"}) do
    assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling", ns)
  end
  ns.E.Build()
  return ns.E, ns
end

local function index(steps, key)
  for i, step in ipairs(steps) do if step.key == key then return i end end
  error("Missing route step "..key)
end

-- Isolate a single current step so local errands do not compete with the reminder.
local function current(st, key)
  local step = st.list[index(st.list, key)]
  return {st=st, steps={step}, cur=1, done={}, na={}, wait={}, group={}, inGroup={}}
end

local function check(E, q, from, to, zone, contactKey, otherKey)
  local st, later = assert(E.byId[from]), assert(E.byId[to])
  local key = "t:"..q
  local contact, other = current(st, contactKey), current(st, otherKey)
  local s = later.list[index(later.list, key)].s
  local function expectTurnin(step)
    assert(step and step.key == key and step.st == later, "Expected "..key.." in "..to)
    assert(step.s.q == q and step.s.t == "turnin" and step.s.map == zone)
    assert(step.s.npc == s.npc and step.s.x == s.x and step.s.y == s.y)
  end
  local function hidden(reason)
    assert(#E.MergedTurnins(contact) == 0, key.." merged "..reason)
    assert(not E.Detour(other), key.." suggested "..reason)
    now = now + 4
    assert(not E.Detour(other), key.." suggested "..reason)
  end

  map, x, y = nil, nil, nil
  log[q] = false
  expectTurnin(E.TurninPlan(q, st))
  map, x, y = zone, s.x, s.y
  hidden("before ready")
  log[q] = true
  E.ToggleSkip(key)
  hidden("while skipped")
  E.ToggleSkip(key)

  -- The current delivery itself must never be added as an extra.
  if contact.steps[1].s.t == "turnin" then log[contact.steps[1].s.q] = true end
  local extras = E.MergedTurnins(contact)
  assert(#extras == 1, "Expected exactly one extra at "..contactKey)
  expectTurnin(extras[1])
  settings.groupMax=1
  assert(#E.MergedTurnins(contact)==0,"current step already fills the group")
  settings.groupMax=3
  assert(#E.MergedTurnins(other) == 0, "Different NPC")
  contact.steps[2], contact.group[1], contact.inGroup[2] = extras[1], 2, true
  assert(#E.MergedTurnins(contact) == 0, "Already in group")
  contact.steps[2], contact.group[1], contact.inGroup[2] = nil, nil, nil
  settings.groupOn = false
  assert(#E.MergedTurnins(contact) == 0, "Grouping disabled")
  settings.groupOn = true
  log[contact.steps[1].s.q] = nil

  x = s.x + settings.detourDist + 1
  assert(not E.Detour(other))
  now = now + 4
  assert(not E.Detour(other), "Outside configured range")
  x, settings.detourOn = s.x, false
  assert(not E.Detour(other))
  now = now + 4
  assert(not E.Detour(other), "Detours disabled")
  settings.detourOn = true
  local function nearby()
    assert(not E.Detour(other))
    now = now + 2
    assert(not E.Detour(other), "Reminder appeared too soon")
    now = now + 1
    expectTurnin(E.Detour(other))
  end
  nearby()
  E.DetourNo(key)
  assert(not E.Detour(other))
  now = now + 119
  assert(not E.Detour(other), "Dismissal must last two minutes")
  now = now + 1
  nearby()

  delivered[q] = true -- Quest log can lag behind the turn-in event.
  assert(not E.TurninPlan(q, st))
  hidden("after delivery")
  log[q], delivered[q] = nil, nil
  assert(not E.TurninPlan(q, st))
  hidden("after removal from log")
  delivered[q] = true
  local state = E.Locate(later)
  local i = index(state.steps, key)
  assert(state.autoDone[i] and state.done[i] and state.cur ~= i, key.." repeated at "..to)
end

local E, ns = loadRoute("Alliance")
log[155]=false
assert(E.TurninPlan(155).st.id=="02-14","estimate must not require readiness")
log[155]=nil
check(E, 101, "03-22", "03-25", 1431, "t:262", "t:57")

-- The hand-in for the Winterspring objective is in Eastern Plaguelands.
map, x, y = 1452, 55.1, 43
log[5245] = false
local plan = assert(E.TurninPlan(5245, assert(E.byId["04-53"])))
assert(plan.key == "t:5245" and plan.st == E.byId["04-59"])
assert(plan.s.t == "turnin" and plan.s.q == 5245 and plan.s.map == 1423)

-- A later, restricted hand-in must not be bypassed by an earlier unrestricted copy.
log[6184]=true
local revisit=current(E.byId["04-59"],"t:5223")
map,x,y=1422,45,84
assert(not E.Detour(revisit))
now=now+4
assert(not E.Detour(revisit),"old 6184 must not bypass the second-visit range")
map,x,y=1422,43.42,84.83
function UnitOnTaxi() return true end
assert(not E.Detour(revisit))
now=now+4
assert(not E.Detour(revisit),"do not suggest a hand-in in flight")
UnitOnTaxi=nil
log[6184]=nil

-- Tracker and quest-log tooltips name the actual map, not the title of the later station.
local lines = {}
GameTooltip = {AddLine=function(_, text) lines[#lines+1]=text end}
ns.C.MapName=function(id) if id==1423 then return "東瘟疫之地" end end
ns.Clean=function(text) return text end
ns.Macro={default={target="target"}}
assert(loadfile("addon/ShengLeveling/Target.lua"))("ShengLeveling",ns)
ns.Refresh=noop
local get=ns.UI.Get
assert(loadfile("addon/ShengLeveling/UI.lua"))("ShengLeveling",ns)
ns.UI.Get=get
local UI=ns.UI
UI.TurninTip(5245)
assert(lines[1]:find("東瘟疫之地",1,true) and lines[1]:find("奧蘿拉",1,true) and lines[1]:find("59 級左右",1,true),lines[1])
assert(not lines[1]:find("西瘟疫",1,true))
local shift, scans = false, 0
function IsShiftKeyDown() return shift end
local questIDs = ns.C.LogQuestIDs
ns.C.LogQuestIDs = function()
  scans = scans + 1
  return questIDs()
end
log[5245]=true
UI.PendingTurnins()
assert(scans==0 and #lines==1, "normal tracker hover must not scan the log or list distant turn-ins")
shift=true
log[5245]=false
UI.PendingTurnins()
assert(scans==1 and #lines==1, "no extra heading if nothing is ready")
log[5245]=true
UI.PendingTurnins()
assert(lines[#lines]:find(E.QName(5245),1,true))
shift=false
ns.C.LogQuestIDs=questIDs
local h=UI.TurninHint(plan)
h.act()
local o=assert(ns.wpOverride)
assert(o.map==1423 and o.x==plan.s.x and o.y==plan.s.y and o.keep and not o.done())
map,x,y=o.map,o.x,o.y
local visit=current(E.byId["04-53"],"t:3783")
assert(ns.T.Targets(visit)[1]==(plan.s.tgt or plan.s.npc),"target macro must follow the temporary waypoint")
assert(not E.Detour(visit))
now=now+4
assert(not E.Detour(visit),"no duplicate prompt while following an override")
E.session[5245]=true
assert(o.done() and not E.TurninPlan(5245))
ns.wpOverride=nil
h.act()
assert(not ns.wpOverride,"stale button after a hand-in must not redirect the player")

-- The nearby list must not add back something the player has dismissed or can already see.
delivered[101]=nil
log[101],log[262]=true,true
local night=E.byId["03-22"]
local busy=current(night,"t:262")
local anchor=busy.steps[1].s
map,x,y=anchor.map,anchor.x,anchor.y
settings.groupMax=1
assert(not E.Detour(busy))
now=now+4
local first=assert(E.Detour(busy))
assert(first.s.q==101)
settings.groupMax=3
local full=current(night,"t:262")
full.steps[2],full.steps[3]=night.list[index(night.list,"a:265")],night.list[index(night.list,"t:57")]
full.group={2,3}
local same,rest=E.Detour(full)
assert(same and same.s.q==101 and rest and #rest==0)
E.DetourNo(first.key)
local pass=current(night,"t:57")
pass.steps[2]=busy.steps[1]
assert(not E.Detour(pass))
now=now+4
local other,extras=E.Detour(pass)
assert(other==2 and extras and #extras==0,"dismissed 101 leaked into the nearby 262 group")
log[101],log[262]=nil,nil

-- Two completed objectives at the very same Hyjal hand-in should share a hint and waypoint.
log[92500],log[92317]=true,true
local pair=assert(E.TurninPlan(92500,E.byId["04-58"]))
map,x,y=pair.s.map,pair.s.x,pair.s.y
local atHyjal = current(E.byId["04-58"],"a:92317")
assert(not E.Detour(atHyjal))
now=now+4
local primary,otherRows=E.Detour(atHyjal)
assert(primary and otherRows and #otherRows==1)
local both=UI.TurninHint(primary,otherRows)
assert(both.full:find(E.QName(92500),1,true) and both.full:find(E.QName(92317),1,true))
both.act()
local shared=assert(ns.wpOverride)
E.session[92500]=true
assert(not shared.done(),"the second hand-in still needs this waypoint")
E.session[92317]=true
assert(shared.done())

check(loadRoute("Horde"), 4289, "04-41", "04-55", 1449, "a:4292", "t:4243")
print("Both factions: planned hand-ins, same-NPC grouping and early turn-in reminders passed")
