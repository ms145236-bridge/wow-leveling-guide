-- Stable Hyjal coordinates independent of route revisions. Exercise the real pin groups and both navigation APIs.
local settings = {arrow=true, mapSteps=10, miniSteps=3, pinSize=24, miniPinSize=15, pinMergeX=1.1, pinAlpha=100}
local clicked
local function noop() end
local ns = {
  db={}, UI={Get=function(k) return settings[k] end}, C={Position=function() return 2482,81.3,68.4 end},
  E={PinIndex=function(_,i) clicked=i end}, Refresh=noop, try=function(_,fn,...) return fn(...) end,
}
local widgets = setmetatable({}, {__index=function() return noop end})
function CreateFrame() return setmetatable({}, {__index=widgets}) end
widgets.CreateTexture, widgets.CreateFontString = CreateFrame, CreateFrame
function widgets:SetText(value) self.text=value end
function widgets:SetScript(event,fn) self[event]=fn end
UIParent = {GetEffectiveScale=function() return 1 end}
local world, mini, pins = {}, {}, {}
function pins:RemoveAllWorldMapIcons() world={} end
function pins:RemoveAllMinimapIcons() mini={} end
local function key(x,y) return string.format("%.2f,%.2f",x*100,y*100) end
function pins:AddWorldMapIconMap(_,b,map,x,y)
  assert(map==2482 and not world[key(x,y)])
  world[key(x,y)]=b
end
function pins:AddMinimapIconMap(_,b,map,x,y) mini[key(x,y)]=b end
function LibStub() return pins end
assert(loadfile("addon/ShengLeveling/Map.lua"))("ShengLeveling",ns)

local egg = {t="do",q=95569,map=2482,x=74.3,y=78.4,more={{2482,81.3,68.4}}}
local nextStep = {t="do",q=93759,map=2482,x=73.45,y=75.25}
local st = {st={id="04-57"},steps={{s=egg},{s=nextStep}},num={1,2},cur=1,done={},na={}}
ns.navPick={s=egg,p=egg.more[1]}
ns.P.Update(st)
local function checkMain()
  assert(world["81.30,68.40"].num.text=="1" and mini["81.30,68.40"].num.text=="1")
end
checkMain()
assert(not world["74.30,78.40"], "a faint alternative cannot displace the next objective")
assert(world["73.45,75.25"].num.text=="2")
settings.pinMergeX=0
ns.P.Update(st)
assert(world["74.30,78.40"].num.text=="" and world["73.45,75.25"].num.text=="2")
settings.pinMergeX=1.1

-- All four remaining pickup locations, even when a later numbered step overlaps a pickup.
egg.pickups={{1,74.3,78.4},{2,81.3,68.4},{3,50,50},{4,25,25}}
egg.pickupState="1:2:3:4"
egg.more={{2482,81.3,68.4},{2482,50,50},{2482,25,25}}
ns.P.Update(st)
checkMain()
assert(world["50.00,50.00"].num.text=="" and world["25.00,25.00"].num.text=="")
local merged=assert(world["74.30,78.40"])
assert(merged.num.text=="2+" and merged.group[1].i==2 and merged.group[2].i==1)
merged:OnClick()
assert(clicked==2)
egg.pickupState="1:2:3"
table.remove(egg.more)
ns.P.Update(st)
assert(not world["25.00,25.00"] and world["50.00,50.00"])

-- A nearby remaining part never moves the bright point away from the arrow.
egg.more[2]={2482,81.4,68.4}
ns.P.Update(st,true)
checkMain()
assert(not world["81.40,68.40"])

for _,mode in ipairs({"native","WaypointUI"}) do
  local wp, writes=nil,0
  local function place(p) wp,writes=p,writes+1 end
  local function point(map,x,y) return {uiMapID=map,position={x=x,y=y}} end
  C_Map={HasUserWaypoint=function() return wp~=nil end,GetUserWaypoint=function() return wp end,SetUserWaypoint=place}
  UiMapPoint={CreateFromCoordinates=point}
  if mode=="WaypointUI" then
    WaypointUIAPI={Navigation={NewUserNavigation=function(o) place(point(o.mapID,o.x/100,o.y/100));wp.flag=o.flags end,
      IsUserNavigationFlagged=function(flag) return wp and wp.flag==flag end}}
  end
  ns.db.wp=nil
  assert(loadfile("addon/ShengLeveling/Nav.lua"))("ShengLeveling",ns)
  ns.N.Set(2482,54.48,63.91,"96252")
  ns.N.Set(2482,54.31,63.95,"92171")
  assert(writes==2 and key(wp.position.x,wp.position.y)=="54.31,63.95",mode.." retained the previous NPC")
  ns.N.Forget()
  wp.position.x=wp.position.x+1e-8
  ns.N.Set(2482,54.31,63.95,"92171")
  assert(writes==2,mode.." repeated an unchanged point")
  C_Map.ClearUserWaypoint=function() wp=nil end
  wp=point(2482,0.5440,0.6393)
  ns.N.Set(2482,54.48,63.91,"96252")
  assert(writes==2 and wp.position.x==0.5440,mode.." overwrote a close player waypoint")
  ns.N.Clear()
  assert(wp and wp.position.x==0.5440,mode.." cleared a close player waypoint")
  wp=point(2482,0.2,0.3)
  ns.N.Set(2482,54.48,63.91,"96252")
  assert(writes==2 and wp.position.x==0.2,mode.." overwrote a player waypoint")
end
print("Hyjal pins: faint alternatives, all pending pickups, nearby NPCs and player waypoint protection passed")
