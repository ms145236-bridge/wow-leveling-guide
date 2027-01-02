-- Check the generated Hyjal do steps with the real progress and waypoint selection.
local faction, active, journal, bag
function UnitFactionGroup() return faction end
function UnitRace()
  if faction=="Alliance" then return "Human","Human",1 end
  return "Orc","Orc",2
end
function UnitClass() return "Warrior","WARRIOR" end
function UnitLevel() return 57 end
function UnitXP() return 0 end
function UnitXPMax() return 180800 end
function wipe(t) for k in pairs(t) do t[k]=nil end end
function GetItemCount(id)
  assert(id>0, "interactions must not query the bag")
  return bag[id] or 0
end

local function noop() end
local function setup(side)
  faction, active, journal, bag = side, nil, nil, {}
  local ns = {
    C={IsOnQuest=function(q) return q==active end, LogQuestIDs=function() return {active} end,
       Objectives=function(q) if q==active then return journal end end,
       Position=function() return 2482,65,80 end,
       IsReady=noop, IsTurnedIn=noop, XPBuff=noop, ZoneTexts=noop, Bind=noop},
    UI={Get=noop}, L=setmetatable({}, {__index=function(_,k) return k end}),
    db={skip={},mark={},latch={},notNow={},pin={},fpNodes={},carry={},dNo={}},
  }
  local route = side=="Alliance" and "Data/RouteA" or "Data/Route"
  for _,file in ipairs({route,"Engine"}) do
    assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling",ns)
  end
  ns.E.Build()
  return ns.E
end

local function step(E,q)
  active, journal, bag = q, nil, {}
  for _,st in ipairs(E.stations) do
    for _,row in ipairs(st.list) do
      if row.key=="d:"..q then
        assert(row.s.t=="do" and row.s.q==q and row.s.map==(q==98095 and 1416 or 2482))
        return row.s, {id=st.id, map=st.map, lv=st.lv, list={row}}
      end
    end
  end
  error(faction.." missing do step "..q)
end

local function checkPoints(view, expected, tag)
  assert(view.q==active and view.t=="do",tag)
  assert(#(view.more or {})==math.max(0,#expected-1),tag.." extra point count")
  if #expected==0 then
    assert(not view.x and not view.y,tag.." stale point")
  end
  for i,p in ipairs(expected) do
    local actual = i==1 and {view.map,view.x,view.y} or view.more[i-1]
    assert(actual[1]==(p[5] or 2482) and actual[2]==p[2] and actual[3]==p[3],tag.." point "..i)
  end
end

local function objectives(E,q,targets)
  local s, station = step(E,q)
  local tag = faction.." "..q
  assert(s.pickups and #s.pickups==#targets,tag.." missing pickups")
  for i,p in ipairs(targets) do
    local data = s.pickups[i]
    assert(data[1]==p[1] and (data[4] or 1)==(p[4] or 1),tag.." item/count "..i)
    if not p[2] then p[2],p[3]=data[2],data[3] end
    assert(p[2] and p[3],tag.." missing coordinates "..i)
  end
  local function check(expected, test)
    local name = tag.." "..test
    local row = E.Locate(station).steps[1]
    assert(row.key=="d:"..q,name.." changed step key")
    checkPoints(row.s,expected,name)
    local view = E.PickupAction(s)
    checkPoints(view,expected,name)
    assert(view.pickupState and view.pickupState==row.s.pickupState,name.." pickupState")
    return view.pickupState
  end

  local states = {}
  for mask=0,2^#targets-1 do
    local pending, counts, rows = {}, {}, {}
    for i,p in ipairs(targets) do
      local done = math.floor(mask/2^(i-1))%2==1
      local need = p[4] or 1
      local have = done and need or need-1
      rows[i]={done=done,have=have,need=need}
      if not done then pending[#pending+1]=p end
      if p[1]>0 then counts[p[1]]=have end
    end
    journal, bag = rows, {}
    local state = check(pending,"journal "..mask)
    assert(not states[state],tag.." reused pickupState for different remaining targets "..mask)
    states[state]=true
    if targets[1][1]>0 then
      journal, bag = nil, counts
      check(pending,"bag only "..mask)
      for _,r in ipairs(rows) do r.done,r.have=false,0 end
      journal = rows
      check(pending,"stale journal "..mask)
    end
  end
  journal, bag = nil, {}
  check(targets,"no journal")
  journal = {{done=true,have=1,need=1}}
  check(targets,"short journal")
end

for _,side in ipairs({"Alliance","Horde"}) do
  local E = setup(side)
  if side=="Horde" then
    -- Valuable Vantages: western vial in Alterac, northern and southern in Hillsbrad.
    local vials = step(E,98095)
    assert(vials.opt and not vials.roam and #vials.more==2, "98095 three guided peaks")
    objectives(E,98095,{{0,38.58,95.09,1,1416},{0,71.52,30.38,1,1424},{0,74.24,73.36,1,1424}})
  end
  local tree, stop = step(E,92959)
  assert(tree.opt and tree.desc and tree.desc:find("點腐化樹樁",1,true),side.." missing Sunderbark summon")
  checkPoints(E.Locate(stop).steps[1].s,{{0,63.5,73.9}},side.." Corrupted Tree")
  objectives(E,93747,{{0,66.3,79.0},{0,62.8,82.8},{0,66.2,83.3}})
  objectives(E,95316,{{0,49.6,69.7},{0,46.4,67.7},{0,44.4,68.5},{0,42.8,72.0}})
  if side=="Horde" then objectives(E,96622,{{0,12.86,53.69},{0,11.86,48.64}}) end
  objectives(E,95319,{{274412,nil,nil,8},{268990,48.08,82.64,1}})
  objectives(E,93759,{{251641,nil,nil,2},{267289,nil,nil,6}})
  if side=="Alliance" then
    objectives(E,96992,{{276087,nil,nil,30},{276088,nil,nil,6}})
    objectives(E,92011,{{250775,nil,nil,5},{269244,nil,nil,5},{269246,nil,nil,5}})
    local work=step(E,96992)
    journal={{done=true,have=6,need=6},{done=false,have=0,need=0}}
    checkPoints(E.PickupAction(work),{work.pickups[1]},"missing nail quantity")
  end
  local _,station = step(E,95611)
  checkPoints(E.Locate(station).steps[1].s,{{0,66.6,84.1}},side.." 95611 altar")
  print(side.." Hyjal interactions, collection counts and altar passed")
end
