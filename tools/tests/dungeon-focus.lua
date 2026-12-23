-- Expanding a dungeon temporarily follows its pickups without moving the leveling route.
local function upvalue(fn, name, new)
  for i=1,60 do
    local k,v=debug.getupvalue(fn,i)
    if k==name then
      if new~=nil then debug.setupvalue(fn,i,new) end
      return v
    end
  end
  error("missing UI upvalue "..name)
end

local function fixture(faction,race,raceID,level,station)
  local me={log={},ready={},turned={}}
  function UnitFactionGroup() return faction end
  function UnitClass() return "Warrior","WARRIOR" end
  function UnitRace() return race,race,raceID end
  function UnitLevel() return level end
  function GetItemCount() return 0 end
  function GetTime() return 100 end
  function UnitXP() return 0 end
  function UnitXPMax() return 10000 end
  function wipe(t) for k in pairs(t) do t[k]=nil end end
  local function get(k) return k=="optional" or k=="dPre" end
  local ns={
    C={
      XPBuff=function() return false end, Bind=function() end, ZoneTexts=function() end,
      IsOnQuest=function(q) return me.log[q] end, IsReady=function(q) return me.ready[q] end,
      IsTurnedIn=function(q) return me.turned[q] end, Position=function() end,
      Objectives=function(q) if me.log[q] then return {{done=me.ready[q]}} end end,
      LogQuestIDs=function() local a={} for q in pairs(me.log) do a[#a+1]=q end return a end,
    },
    db={station=station,skip={},mark={},latch={},notNow={},pin={},carry={},dNo={},dDismiss={},fpNodes={}},
    UI={Get=get}, N={Forget=function() end},
    L=setmetatable({}, {__index=function(_,k) return k end}),
    msg=function() end, try=function(_,f,...) return f(...) end,
    Refresh=function() end, Clean=function(text) return text end,
  }
  local route=faction=="Horde" and "Data/Route.lua" or "Data/RouteA.lua"
  for _,file in ipairs({route,"Engine.lua","UI.lua"}) do
    assert(loadfile("addon/ShengLeveling/"..file))("ShengLeveling",ns)
  end
  local E,UI,db=ns.E,ns.UI,ns.db
  UI.Get=get
  E.Build()
  upvalue(upvalue(UI.ScrollToDungeon,"buildItems"),"tab","dg")
  local main=assert(E.byId[station]).list
  db.pin[station]={key=main[2].key,auto=main[1].key,wasDone=false,via=false}
  local function unchanged()
    assert(db.station==station,faction.." changed leveling station")
    local p=assert(db.pin[station],"lost leveling pin")
    assert(p.key==main[2].key and p.auto==main[1].key and not p.wasDone and not p.via,"changed leveling pin")
    for id in pairs(db.pin) do assert(id==station,"unexpected pin "..id) end
  end
  local function check(id,t,q,focus)
    local d=assert(E.byId[id],id)
    local action=assert(E.DungeonNext(d,false),id)
    local expected=action.step.s
    local label=faction.." "..id.." "..t.." "..q
    assert(action.kind=="pre" and expected.t==t and expected.q==q,"unexpected fixture "..label)
    if focus then UI.FocusDungeon(d) end
    local state=assert(UI.DungeonGuide(),"missing guide "..label)
    assert(state.st==d,"wrong dungeon "..label)
    local s=assert(state.steps[state.cur],label).s
    assert(s.t==t and s.q==q and s.ph=="pre","wrong objective "..label)
    assert(s.map==expected.map and s.x==expected.x and s.y==expected.y,"wrong waypoint "..label)
    unchanged()
  end
  local function clear()
    UI.ClearOverride()
    assert(UI.DungeonGuide()==nil,"return kept dungeon guide active")
    unchanged()
  end
  return me,check,clear,ns,unchanged
end

-- 黑喉要塞 with the earlier Azshara pickup already in the log.
local a,check,clear=fixture("Alliance","Human",1,59,"04-56")
a.turned[92345],a.log[92069]=true,true
check("05-d30","accept",97327,true)
a.log[97327]=true
check("05-d30","accept",97173)
check("05-d23","accept",5527,true)
check("05-d30","accept",97173,true)
clear()

-- Ragefire Chasm: the same quest changes from city pickup to outdoor work and back.
local h,check,clear=fixture("Horde","Orc",2,16,"02-9")
check("05-d1","accept",5726,true)
h.log[5726]=true
check("05-d1","do",5726)
h.ready[5726]=true
check("05-d1","turnin",5726)
h.log[5726],h.ready[5726],h.turned[5726]=nil,nil,true
check("05-d1","accept",5727)
clear()
print("dungeon focus: Alliance and Horde OK")

-- Exercise Core's refresh, the real tracker text, both secure buttons and their action-bar macros.
local player,_,_,ns,unchanged=fixture("Alliance","Human",1,59,"04-56")
player.turned[92345],player.log[92069]=true,true
local UI,E=ns.UI,ns.E
local function noop() end
local function widget()
  return setmetatable({
    SetText=function(self,v) self.text=v end, SetAttribute=function(self,k,v) self[k]=v end,
    IsShown=function() return false end, GetStringWidth=function() return 20 end,
    GetStringHeight=function() return 16 end,
  },{__index=function() return noop end})
end
function CreateFrame() return widget() end
SlashCmdList={}
local combat,macros,arrow,pins=false,{}
function InCombatLockdown() return combat end
function GetMacroInfo() end
function GetQuestLogSpecialItemInfo(q) return "item:"..q end
ns.C.LogIndex=function(q) return q end
ns.C.MapName=function(m) if m then return "Map"..m end end
ns.Macro={default={target="Target",item="Item"},Write=function(k,_,_,v) macros[k]=v end}
ns.N.Set=function(map,x,y) arrow={map,x,y} end
ns.N.Clear=function() arrow=nil end
ns.P={Update=function(s) pins=s end}
local opts={markIcon=2,barWidth=320,fontSize=15,itemSize=20,itemPos=2,showItem=true,
  showTarget=true,itemMacro=true,optional=true,dPre=true,objRows=4}
UI.Get=function(k) return opts[k] end
UI.Visible=function() return true end
UI.Animate=noop
for _,file in ipairs({"Target.lua","Item.lua","Core.lua"}) do
  assert(loadfile("addon/ShengLeveling/"..file))("ShengLeveling",ns)
end
local bar=widget()
bar.objs,bar.extra,bar.divs={},{},{}
for _,field in ipairs({"verb","verbBox","title","lv","l2","l2n","l3","strip"}) do bar[field]=widget() end
local hint=widget()
for _,field in ipairs({"tag","label","act","strip","sub","x"}) do hint[field]=widget() end
hint.act.label=widget()
upvalue(UI.Render,"bar",bar)
upvalue(UI.Render,"panel",widget())
upvalue(UI.Render,"more",widget())
upvalue(UI.Render,"hints",{hint})
upvalue(UI.Render,"drawPanel",noop)
local target,item=widget(),widget()
item.icon,item.count=widget(),widget()
upvalue(ns.T.Update,"btn",target)
upvalue(ns.I.Update,"buttons",{item})
local refresh=upvalue(ns.Refresh,"refresh")
local dungeon=E.byId["05-d30"]
ns.wpOverride={step={t="accept",npc="stale"}}
ns.grindActive={mob="stale"}
UI.FocusDungeon(dungeon)
refresh()
assert(pins.guide and pins.steps[1].s.q==97327 and bar.title.text:find(E.QName(97327),1,true))
assert(arrow[1]==1447 and arrow[2]==42 and arrow[3]==38.88 and bar.l2.text:find("Map1447"))
assert(macros.target==target.macrotext and macros.target:find("艾卡爾",1,true) and not macros.target:find("stale"))
assert(hint.h.act==UI.ClearOverride and hint.h.text==dungeon.name)
for _,step in ipairs(dungeon.list) do
  if step.s.q==97327 and (step.s.ph=="post" or step.s.ph=="in") then
    UI.TrackDungeonStep(step)
    refresh()
    assert(not UI.dManual and pins.steps[1].s.t=="accept" and pins.steps[1].s.q==97327)
  end
end
local missing=pins.steps[1].key
ns.db.notNow[missing]=true
refresh()
assert(pins.steps[1].s.q==97173 and not ns.db.skip[missing])
ns.db.notNow[missing]=nil
refresh()
assert(pins.steps[1].s.q==97327)
local other
for _,entry in ipairs(E.DungeonIntake(dungeon)) do
  if entry.step.s.q==97173 and entry.step.s.t=="accept" then other=entry.step end
end
UI.TrackDungeonStep(assert(other))
refresh()
assert(arrow[1]==1416 and macros.target:find("大法師泰彌亞",1,true))
player.log[97173]=true
refresh()
assert(not UI.dManual and pins.steps[1].s.q==97327 and macros.target:find("艾卡爾",1,true))
player.log[97173]=nil
combat=true
player.log[97327]=true
refresh()
assert(pins.steps[1].s.q==97173 and arrow[1]==1416 and bar.title.text:find(E.QName(97173),1,true))
assert(macros.target:find("艾卡爾",1,true))
combat=false
ns.T.Apply()
assert(macros.target==target.macrotext and macros.target:find("大法師泰彌亞",1,true))
local dm=E.byId["05-d23"]
UI.FocusDungeon(dm)
local first=E.DungeonIntake(dm)[1].step
assert(first.s.q==5527)
player.log[5527]=true
UI.TrackDungeonStep(first,true)
refresh()
assert(UI.dManual and UI.dManual.step.s.t=="do")
player.log[5527]=nil
refresh()
assert(not UI.dManual and pins.steps[1].s.t=="accept")
player.log[5527]=true
refresh()
assert(pins.steps[1].s.q==5527 and item.item=="item:5527" and macros.item=="/use item:5527")
UI.WaypointEntrance(dm)
refresh()
assert(pins.steps[1].s.t=="goto" and rawget(item,"item")==nil and not macros.item:find("5527") and target.macrotext=="")
unchanged()
hint.h.act()
assert(UI.DungeonGuide()==nil)
unchanged()
UI.FocusDungeon(dungeon)
function IsInInstance() return true,"party" end
assert(UI.DungeonGuide()==nil)
function IsInInstance() return false end
assert(UI.DungeonGuide()==nil)
print("dungeon tracker, navigation, buttons and macros OK")

-- After leaving the dungeon guide, the outdoor tracker must still explain the summon.
ns.db.grindSkip={}
ns.C.Title=noop
ns.uiZh,ns.sameLang=true,true
ns.C.Objectives=function(q)
  if q==92959 then return {{text="裂皮",have=0,need=1}} end
end
local tree
for _,row in ipairs(E.byId["04-57"].list) do
  if row.s.q==92959 and row.s.t=="do" then tree=row end
end
assert(tree)
UI.Render({state={st=E.byId["04-57"],cur=1,auto=1,steps={tree},fill={}}})
assert(bar.l2.text=="裂皮" and bar.l2n.text=="0/1")
assert(bar.l3.text:find("點腐化樹樁",1,true) and bar.l3.text:find("有隊伍再做",1,true),"missing summon or group warning")
