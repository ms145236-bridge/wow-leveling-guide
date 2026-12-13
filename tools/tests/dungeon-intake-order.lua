-- The dungeon pickup itinerary is a read-only view of the same progress as the main route.
local function loadRoute(faction, race, raceID)
  local me = {level=60, log={}, ready={}, turned={}}
  function UnitFactionGroup() return faction end
  function UnitClass() return "Warrior", "WARRIOR" end
  function UnitRace() return race, race, raceID end
  function UnitLevel() return me.level end
  function GetItemCount(id) return me.item == id and 1 or 0 end
  function GetTime() return 100 end
  function UnitXP() return 0 end
  function UnitXPMax() return 10000 end
  function wipe(t) for k in pairs(t) do t[k] = nil end end
  local ns = {
    C = {
      XPBuff=function() return false end, Bind=function() end, ZoneTexts=function() end,
      IsOnQuest=function(q) return me.log[q] end, IsReady=function(q) return me.ready[q] end,
      IsTurnedIn=function(q) return me.turned[q] end, Position=function() end,
      Objectives=function(q) if me.empty then return {} end; if me.log[q] then return {{done=me.ready[q]}} end end,
      LogQuestIDs=function() local a={} for q in pairs(me.log) do a[#a+1]=q end return a end,
    },
    db={skip={},mark={},latch={},notNow={},pin={},carry={},dNo={},dDismiss={},fpNodes={}},
    UI={Get=function(k) return (k=="optional" and me.optional~=false) or k=="dPre" end},
    L=setmetatable({}, {__index=function(_,k) return k end}),
    msg=function() end, try=function(_,f,...) return f(...) end,
  }
  for _, file in ipairs({faction=="Horde" and "Data/Route.lua" or "Data/RouteA.lua", "Engine.lua"}) do
    assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
  end
  local E = ns.E
  E.Build()
  ns.db.station = E.stations[1].id
  local function rows(id) return E.DungeonIntake(assert(E.byId[id], id)) end
  -- Check every wing, including those with no pickups. Do not substitute in-instance jobs.
  assert(#E.dungeons >= (faction=="Horde" and 34 or 30))
  for _, d in ipairs(E.dungeons) do
    local index, n = {}, 0
    for i, step in ipairs(d.list) do
      if step.s.ph=="pre" then index[step.key]=i; n=n+1 end
    end
    if d.itinerary then
      assert(#d.itinerary==#d.list)
      local positions = {}
      for i,step in ipairs(d.list) do positions[step]=i end
      for i,step in ipairs(d.itinerary) do
        assert(positions[step] and (step.s.ph=="pre" or positions[step]==i),d.id)
        positions[step]=nil
      end
    end
    local list, last = rows(d.id), 0
    if n==0 then assert(#list==0, d.id) end
    for _, row in ipairs(list) do
      local step = row.step
      local i = assert(index[step.key], d.id .. " non-prep step " .. step.key)
      local rank=step.s.intake or i
      assert(rank>last and step.s.ph=="pre", d.id .. " invalid order " .. step.key)
      assert(step.s.q==d.list[i].s.q and step.s.t==d.list[i].s.t, step.key)
      assert(step.s.q~=8253 and step.s.q~=91858, "warrior saw a mage or paladin quest")
      last=rank
    end
  end
  assert(ns.db.station==E.stations[1].id and not next(ns.db.skip) and not next(ns.db.mark) and not next(ns.db.pin))
  return me, ns, rows
end

local function find(list, t, q)
  for _, row in ipairs(list) do
    if row.step.s.t==t and row.step.s.q==q then return row end
  end
  error("missing " .. t .. " " .. q)
end

local function inOrder(rows, ...)
  local expected, i={...},1
  for _,row in ipairs(rows) do
    local s=row.step.s
    if s.q and s.t:sub(1,1)..s.q==expected[i] then i=i+1 end
  end
  assert(i>#expected,"missing or misplaced "..tostring(expected[i]))
end
local a, ns, alliance = loadRoute("Alliance", "Human", 1)
inOrder(alliance("05-d3"),"a168","a167","a2040","a65","a92742","a92744","t92742","t92744","a92745","t135","t92748","a155","d155","t155","a166")
inOrder(alliance("05-d5"),"a971","a1275","a1199","a1198")
inOrder(alliance("05-d13"),"a5542","a5543","a5544","d5542","d5543","d5544","t5542","t5543","t5544","a5251","a5214","a5212","a5243")
inOrder(alliance("05-d30"),"a92345","a97327","a92069","a97173","t92345","a92344")
local map = find(alliance("05-d1"),"accept",96391)
assert(map.collect and not map.locked and map.step.s.map==1426 and map.step.s.x==77.5)
a.item=274268
local held = find(alliance("05-d1"),"accept",96391)
assert(not held.collect and not held.locked and not held.step.s.map)
a.item=nil
assert(map.step.s.map==1426)
local dm = "05-d3"
local function defias(t,q) return find(alliance(dm),t,q) end
local main = {}
for _, step in ipairs(ns.E.byId["02-14"].list) do
  if step.s.q==155 then main[step.s.t]=step end
end
assert(main.accept and main["do"] and main.turnin)
assert(defias("accept",155).step.key==main.accept.key)
ns.db.skip[main.accept.key]=true
assert(defias("accept",155).skipped and ns.db.skip[main.accept.key])
ns.db.skip[main.accept.key]=nil
a.log[155]=true
assert(defias("accept",155).done and not defias("turnin",155).done)
local escort = defias("do",155)
assert(not escort.done and not escort.locked and escort.step.s.strictReady and escort.step.key==main["do"].key)
assert(escort.step.s.x==42.5 and escort.step.s.y==71.7 and defias("turnin",155).locked)
a.empty=true
assert(not defias("do",155).done and defias("turnin",155).locked, "empty escort objectives")
a.level=19
for _,q in ipairs({65,132,135,141,142,168,167,2040,92742,92744,92745,92747,92748,92749,92750,92751,92752,92753}) do a.turned[q]=true end
local nextStep=ns.E.DungeonNext(ns.E.byId[dm],false)
assert(nextStep and nextStep.step.s.t=="do" and nextStep.step.s.q==155)
a.empty=nil
a.level=60
a.ready[155]=true
assert(defias("do",155).done and not defias("turnin",155).locked)
assert(find(alliance("05-d27"),"accept",4735).afterExit)
assert(defias("accept",166).locked and defias("accept",166).need==155)
a.log[155],a.turned[155]=nil,true
assert(defias("turnin",155).done and not defias("accept",166).locked)
assert(ns.E.QuickDone(main.turnin) and not next(ns.db.mark), "view must not mark main steps")

-- A conditional pickup stays visible before handing in its explicitly required quest.
local upper = "05-d27"
find(alliance(upper),"need",6501)
local amulet = find(alliance(upper),"accept",6502)
assert(amulet.locked and amulet.need==6501)
a.turned[6501]=true
assert(not find(alliance(upper),"accept",6502).locked)

a.level,a.optional=59,false
local east=ns.E.byId["05-d23"]
ns.E.RunDungeon(east)
local eastState=ns.E.Locate(east)
assert(find(alliance(east.id),"accept",5527).locked)
assert(eastState.steps[eastState.cur].s.q==7488 and ns.E.DungeonNext(east,false).step.s.q==7488)
a.optional=true
local get=ns.UI.Get
-- Manual points for item starters expire on loot, including clicks from the old summary.
assert(loadfile("addon/ShengLeveling/UI.lua"))("ShengLeveling",ns)
ns.UI.Get=get
ns.Refresh=function() end
ns.Clean=function(text) return text end
for _,s in ipairs({map.step.s,find(alliance("05-d17"),"accept",1100).step.s}) do
  ns.UI.WaypointStep(s)
  assert(ns.wpOverride and not ns.wpOverride.done())
  a.item=s.pickupItem
  assert(ns.wpOverride.done())
  ns.wpOverride=nil
  ns.UI.WaypointStep(s)
  assert(not ns.wpOverride)
  a.item=nil
end

-- After picking up both city quests, the outdoor drop must remain visible before entry.
local function field(fn, name, value)
  for i=1,60 do
    local k,v=debug.getupvalue(fn,i)
    if k==name then
      if value~=nil then debug.setupvalue(fn,i,value) end
      return v
    end
  end
  error(name)
end
local build=field(ns.UI.ScrollToDungeon,"buildItems")
field(build,"tab","dg")
field(build,"state",{st=ns.E.stations[1]})
ns.UI.dOpen="05-d1"
a.level,a.log[96394],a.log[96403]=16,true,true
build()
local order,collect
for _,it in ipairs(field(build,"items")) do
  if it.kind=="dphase" then order=it.phase end
  if it.kind=="dorder" and it.entry.step.s.q==96391 and it.entry.collect then collect=true end
end
assert(order=="order" and collect)

local h, hn, horde = loadRoute("Horde", "Orc", 2)
inOrder(horde("05-d1"),"a5726","a5727","d5727","a5761","t5727","a5728","a5723","a5722","a5725")
inOrder(horde("05-d18"),"a2283","a2342","a2258","a2418","a709","t2258","a2202","t2283","a2284")
inOrder(horde("05-d24"),"a4134","a4081","a3906","a4123","a4136","a3801","a3802","a7848","d3906","t3906","a3907","a7201","a3981")
h.level=16
local ragefire=hn.E.byId["05-d1"]
assert(ragefire.list[1].s.q==5722 and hn.E.DungeonNext(ragefire,false).step.s.q==5726)
hn.E.RunDungeon(ragefire)
local active=hn.E.Locate(ragefire)
assert(active.steps[active.cur].s.q==5726 and active.steps[active.cur].s.t=="accept")
h.level,h.optional=46,false
local zf=hn.E.byId["05-d21"]
hn.E.RunDungeon(zf)
active=hn.E.Locate(zf)
assert(find(horde(zf.id),"accept",2846).locked)
assert(active.steps[active.cur].s.q==2865)
assert(hn.E.DungeonNext(zf,false).step.s.q==2865,"optional pickups must not direct the arrow")
h.level,h.optional=60,true
local function rfc(t,q) return find(horde("05-d1"),t,q) end
-- Hidden Enemies has three consecutive quests with the same title.
for _, q in ipairs({5726,5727}) do
  for _, t in ipairs({"accept","do","turnin"}) do assert(not rfc(t,q).done) end
end
assert(rfc("accept",5728).locked)
h.level=8
assert(rfc("accept",5726).low==9)
h.level=60
h.log[5726]=true
assert(rfc("accept",5726).done and not rfc("do",5726).done)
h.ready[5726]=true
assert(rfc("do",5726).done and not rfc("turnin",5726).done and rfc("accept",5727).locked)
h.log[5726],h.turned[5726]=nil,true
assert(rfc("turnin",5726).done and not rfc("accept",5727).locked and rfc("accept",5728).locked)
find(horde("05-d3"),"accept",99156)
local _, _, tauren = loadRoute("Horde", "Tauren", 6)
for _, row in ipairs(tauren("05-d3")) do assert(row.step.s.q~=99156, "Orc/Scourge only") end
print("Dungeon intake order OK (both factions)")
