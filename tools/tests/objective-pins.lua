-- Keep the same quest step, map cache and player position while picking up relics.
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Mage", "MAGE" end
function UnitRace() return "Human", "Human", 1 end
function UnitLevel() return 55 end
function UnitXPMax() return 7600 end
function UnitXP() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end

local settings = { arrow=true, mapSteps=0, miniSteps=1, pinSize=18, miniPinSize=16, pinMergeX=1, pinAlpha=100 }
local bag, objectives = {}, {}
function GetItemCount(id) return bag[id] or 0 end
local ns = {
  C={IsOnQuest=function(q) return q == 5245 end, IsReady=function() return false end,
     IsTurnedIn=function(q) return q == 5244 end, LogQuestIDs=function() return {5245} end,
     Position=function() return 1452,55.1,43 end, XPBuff=function() return false end,
     ZoneTexts=function() end, Bind=function() end, Objectives=function(q) if q == 5245 then return objectives end end},
  UI={Get=function(k) return settings[k] end}, L=setmetatable({}, {__index=function(_,k) return k end}),
  db={skip={},mark={},latch={},notNow={},pin={},fpNodes={},carry={},dNo={}},
}

local widgets = {}
local function unused() end
setmetatable(widgets, {__index=function() return unused end})
function CreateFrame() return setmetatable({}, {__index=widgets}) end
widgets.CreateTexture, widgets.CreateFontString = CreateFrame, CreateFrame
UIParent = {GetEffectiveScale=function() return 1 end}
local world, mini = {}, {}
local function point(map, x, y)
  return string.format("%d:%.2f,%.2f", map, x * 100, y * 100)
end
local pins = {
  RemoveAllWorldMapIcons=function() world={} end,
  RemoveAllMinimapIcons=function() mini={} end,
  AddWorldMapIconMap=function(_, _, _, map, x, y) world[#world+1]=point(map,x,y) end,
  AddMinimapIconMap=function(_, _, _, map, x, y) mini[#mini+1]=point(map,x,y) end,
}
function LibStub() return pins end
for _,file in ipairs({"Data/RouteA.lua","Engine.lua","Map.lua"}) do
  assert(loadfile("addon/ShengLeveling/"..file))("ShengLeveling",ns)
end
local E = ns.E
E.Build()
local st = assert(E.byId["04-53"])
for _,row in ipairs(st.list) do
  if row.key ~= "d:5245" then ns.db.skip[row.key] = row.key end
end

local fragments = {"1452:55.14,42.98", "1452:50.88,41.71", "1452:53.31,43.44", "1452:52.42,41.50"}
local function update(progress, allCollected)
  for i = 1,4 do
    local count = tonumber(progress:sub(i,i))
    objectives[i] = {text="Relic Fragment "..i, have=count, need=1, done=count == 1}
  end
  local state = E.Locate(st)
  if progress == "1111" then
    assert(not state.cur, "all four fragments complete")
  elseif not allCollected or state.cur then
    assert(state.cur and state.steps[state.cur].key == "d:5245", progress.." must stay on the same step")
  end
  ns.P.Update(state)
  local oldWorld, oldMini = world, mini
  ns.P.Update(E.Locate(st))
  assert(world == oldWorld and mini == oldMini, "unchanged progress should reuse both maps")
  local large, small = table.concat(world, " "), table.concat(mini, " ")
  assert(large == small, progress.." map mismatch: world ["..large.."], mini ["..small.."]")
  return large
end

local function check(progress, target)
  local actual, expected = update(progress, target == nil), fragments[target] or ""
  assert(actual == expected, progress.." expected ["..expected.."], got ["..actual.."]")
end

local first = update("0000")
local second = update("1000")
assert(first ~= second, "first fragment complete but both maps still show "..second)
assert(first == fragments[1] and second == fragments[2], "unexpected first two locations: "..first.." -> "..second)
check("1100", 3)
check("1110", 4)
check("1111")
check("0000", 1)
check("0101", 1)
check("1101", 3)

-- The journal can lag behind a pickup. Use the bag and journal together.
bag[12896] = 1
check("0000", 2)
bag[12897] = 1
check("0000", 3)
bag[12898] = 1
check("0000", 4)
bag[12899] = 1
check("0000") -- No fragment left to mark while waiting for quest completion.
wipe(bag)
bag[12897] = 1
check("1010", 4)
wipe(bag)
check("0000", 1)
print("Winterspring relic pins follow quest and bag progress on both maps, including resets and cached refreshes")

-- Exercise Core with a stationary player, including the dungeon tab's persistent waypoint.
SlashCmdList, MetroGuideDB = {}, {}
local callbacks = {}
widgets.SetScript = function(_,event,fn) callbacks[event]=fn end
E.built=true
wipe(ns.db.skip)
for _,row in ipairs(st.list) do
  if row.key~="d:5245" then ns.db.mark[row.key]=true end
end
function GetTime() return 100 end
ns.try=function(_,f,...) return f(...) end
ns.T,ns.I={Update=unused},{Update=unused}
ns.UI.Visible=function() return false end
ns.db.skipNote,ns.db.optNote,ns.db.station={},{},st.id
ns.C.GreenRange=function() return 8 end
ns.Clean=tostring
ns.msg=unused
local arrow
ns.N={Set=function(m,x,y) arrow={m,x,y} end,Clear=function() arrow=nil end,Forget=unused}
assert(loadfile("addon/ShengLeveling/Core.lua"))("ShengLeveling",ns)
local function event(name)
  callbacks.OnEvent(nil,name)
  callbacks.OnUpdate(nil,0.3)
end
event("PLAYER_ENTERING_WORLD")
event("QUEST_LOG_UPDATE")
ns.Refresh(true) -- baseline, no pending redraw
assert(arrow and arrow[1]==1452 and arrow[2]==55.14)
bag[12896]=1
event("BAG_UPDATE_DELAYED")
assert(arrow and arrow[2]==50.88 and arrow[3]==41.71, "bag event alone must move the arrow to the second fragment")
wipe(bag)
local d=assert(E.byId["05-d21"])
for _,row in ipairs(d.list) do if row.key~="d:96010" then ns.db.skip[row.key]=true end end
ns.C.IsOnQuest=function(q) return q==5245 or q==96010 end
ns.C.IsTurnedIn=function(q) return q==5244 or q==92914 end
local nextStep=assert(E.DungeonNext(d,false)).step
assert(nextStep.key=="d:96010",nextStep.key)
ns.wpOverride={step=nextStep.s,keep=true,map=nextStep.s.map,x=nextStep.s.x,y=nextStep.s.y}
ns.Refresh(true)
assert(arrow and arrow[1]==1443 and arrow[2]==68.06, "first Maraudon pickup")
bag[255656]=1
event("BAG_UPDATE_DELAYED")
assert(arrow and arrow[2]==36.2 and arrow[3]==85.65, "pinned dungeon waypoint must follow the second item")
assert(E.DungeonNext(d,false).step.s.x==36.2,"new dungeon selection must follow progress")
bag[255657]=1
event("BAG_UPDATE_DELAYED")
assert(not ns.wpOverride and arrow and arrow[1]==1452)
wipe(bag)
print("Quest arrow and dungeon override follow pickup progress")

-- Run all completion orders through the actual step adjustment for both route files.
local seen, rows, checks = {}, 0, 0
for _, faction in ipairs({"Horde","Alliance"}) do
  function UnitFactionGroup() return faction end
  local route = faction=="Alliance" and "RouteA" or "Route"
  local sim = {C=ns.C, db=ns.db, L=ns.L, UI=ns.UI}
  assert(loadfile("addon/ShengLeveling/Data/"..route..".lua"))("",sim)
  assert(loadfile("addon/ShengLeveling/Engine.lua"))("",sim)
  assert(loadfile("addon/ShengLeveling/Map.lua"))("",sim)
  wipe(sim.db.skip)
  wipe(sim.db.mark)
  sim.E.Build()
  for _,station in ipairs(sim.Route.stations) do
    for _,s in ipairs(station.steps) do
      if s.pickups then
        seen[s.q], rows = true, rows+1
        sim.C.IsOnQuest = function(q) return q==s.q end
        sim.C.LogQuestIDs = function() return {s.q} end
        sim.C.Objectives = function(q) if q==s.q then return objectives end end
        local solo = {id="test", lv={1,2}, list={{s=s,key="d:"..s.q}}, map=s.map}
        wipe(objectives)
        for mask=0,2^#s.pickups-1 do
          local pending = {}
          for i,p in ipairs(s.pickups) do
            local have = math.floor(mask/2^(i-1))%2
            local need = p[4] or 1
            objectives[i]={done=have==1,have=have*need,need=need}
            if have==0 then pending[#pending+1]=p end
          end
          local v=sim.E.Locate(solo).steps[1].s
          assert(v.q==s.q and v.x==(pending[1] and pending[1][2]) and v.y==(pending[1] and pending[1][3]),s.q.." mask "..mask)
          if pending[1] then assert(v.map==(pending[1][5] or s.map),s.q.." primary map "..mask) end
          local extra=(s.more or s.roam) and math.max(0,#pending-1) or 0
          assert(#(v.more or {})==extra)
          for j,p in ipairs(v.more or {}) do
            assert(p[1]==(pending[j+1][5] or s.map) and p[2]==pending[j+1][2] and p[3]==pending[j+1][3])
          end
          if s.q==98095 then
            for _,obj in ipairs(objectives) do obj.need,obj.have=nil,nil end
            local state=sim.E.Locate(solo)
            local view=state.steps[1].s
            assert(view.pickupState==v.pickupState, "98095 completion flags without counts "..mask)
            local position=sim.C.Position
            for i,nav in ipairs(pending) do
              sim.C.Position=function() return nav[5],nav[2],nav[3] end
              sim.navPick={s=view,p={nav[5],nav[2],nav[3]}}
              sim.P.Update(state)
              local expected={}
              for _,pt in ipairs(pending) do expected[#expected+1]=point(pt[5],pt[2]/100,pt[3]/100) end
              assert(#mini==1 and mini[1]==expected[i],"98095 minimap must match the selected peak")
              table.sort(world)
              table.sort(expected)
              assert(table.concat(world," ")==table.concat(expected," "),"98095 missing world pin "..mask)
            end
            sim.C.Position,sim.navPick=position,nil
          end
          checks=checks+1
        end
      end
    end
  end
end
assert(seen[5245] and seen[96822] and seen[3881] and not seen[1089] and not seen[335] and not seen[6185])
local count=0
for _ in pairs(seen) do count=count+1 end
print("Both factions:",count,"quests",rows,"steps",checks,"progress combinations")
