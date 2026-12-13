-- Exercise actual route graphs and the same popup callbacks as the three manual skip actions.
local frames = dofile("tools/tests/popup-stub.lua")
local faction = assert(arg[1])
local alliance = faction=="Alliance"
function UnitFactionGroup() return faction end
function UnitRace() if alliance then return "Human","Human",1 end return "Orc","Orc",2 end
local on, turned, refresh = {}, {}, 0
local db={skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, fpNodes={},station="04-55"}
local ns={db=db,C={IsOnQuest=function(q) return on[q] end,IsTurnedIn=function(q) return turned[q] end},
  L=setmetatable({},{__index=function(_,k) return k end}), Clean=function(s) return s end,
  Refresh=function() refresh=refresh+1 end}
MetroGuideDB={}
local function loadAddon(file) assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling",ns) end
loadAddon(alliance and "Data/RouteA" or "Data/Route")
loadAddon("Engine")
loadAddon("UI")
local E,UI=ns.E,ns.UI
UI.Get=function() return false end
E.Build()
local function click(b) rawget(b,"_onOnClick")() end
local function popup() return frames.MetroGuideConfirmPopup end
local function absent() return not popup() or not popup():IsShown() end
local key,child=alliance and "a:4984" or "a:10",alliance and 4985 or 110
UI.RequestSkip(key)
local p=assert(popup())
assert(p:IsShown() and next(db.skip)==nil)
assert(p.text.value:find(E.QName(child),1,true))
assert(p.ok.label.value=="是" and p.no.label.value=="否")
if alliance then assert(p.text.value:find(E.QName(4986),1,true)) end
click(p.no)
assert(absent() and not next(db.skip))
UI.RequestSkip(key); p:Hide() -- Esc
assert(not next(db.skip))
UI.RequestSkip(key); click(p.ok)
assert(db.skip[key]==key and db.skip["a:"..child]==key and refresh==1)
UI.RequestSkip("a:"..child)
assert(absent() and not next(db.skip))
UI.RequestSkip("04-55#travel:foo")
assert(absent() and db.skip["04-55#travel:foo"])
UI.RequestSkip("04-55#travel:foo")
-- A prerequisite with alternative paths, a join, a cycle and a duplicate name.
local Q=ns.Route.quests
if alliance then
  UI.RequestSkip("a:4182")
  assert(p:IsShown() and p.text.value:find(E.QName(4183),1,true))
  assert(not next(db.skip))
  click(p.no)
end
local A,B,F,G,H=700001,700002,700003,700004,700005
Q[A]={n="A",fol={F}}
Q[B]={n="B",fol={F}}
Q[F]={n="Same",ps={A,B},fol={G,H}}
Q[G]={n="Same",pg={F},fol={H}}
Q[H]={n="Last",pg={F,G},fol={F}}
UI.RequestSkip("a:"..A)
assert(absent() and db.skip["a:"..A] and not db.skip["a:"..F])
local k="t:"..B.."~2"
UI.RequestSkip(k)
assert(p:IsShown() and not db.skip[k] and p.text.value:find("Last",1,true))
assert(p.text.value:find(tostring(F),1,true) and p.text.value:find(tostring(G),1,true))
local _,hits=E.SkipImpact(k)
assert(#hits==3)
click(p.ok)
assert(db.skip["t:"..H] and not db.skip["a:"..B])
UI.RequestSkip(k)
assert(absent() and not db.skip["a:"..F])
on[F]=true
UI.RequestSkip(k)
assert(absent() and db.skip[k] and not db.skip["a:"..F])
UI.RequestSkip(k)
on[F]=nil
turned[F]=true
UI.RequestSkip(k)
assert(absent() and db.skip[k] and not db.skip["a:"..F])
UI.RequestSkip(k)
turned[F]=nil
UI.RequestSkip(k);db.station="04-56";click(p.ok)
assert(not db.skip[k])
UI.RequestSkip(k);on[H]=true;click(p.ok)
assert(p:IsShown() and not db.skip[k] and not p.text.value:find("Last",1,true))
click(p.no);on[H]=nil
wipe(db.skip)
E.ToggleSkip("a:"..F)
local _,already=E.SkipImpact("a:"..G)
assert(not already or #already==0)
wipe(db.skip)
for i=1,24 do Q[800000+i]={n="Chain"..i,fol=i<24 and {800001+i} or nil} end
UI.RequestSkip("d:800001")
assert(p:IsShown() and p.nextPage:IsShown() and p.text.value:find("Chain2",1,true))
click(p.nextPage)
assert(p.text.value:find("Chain8",1,true))
click(p.prevPage)
assert(p.text.value:find("Chain2",1,true))
rawget(p,"_onOnMouseWheel")(p,-1)
assert(p.text.value:find("Chain8",1,true))
for i=1,25 do click(p.nextPage) end
assert(p.text.value:find("Chain24",1,true) and not next(db.skip))
click(p.no)
UI.RequestSkip(key)
assert(not p.nextPage:IsShown())
click(p.no)
for _,loc in ipairs({"enUS","zhCN","esES","esMX","koKR","ptBR","ruRU","deDE","frFR"}) do
  loadAddon("Locales/"..loc)
  local L=ns.Locales[loc]
  assert(L["是"] and L["否"] and L["要略過「%s」嗎？"]:format("Test"):find("Test",1,true))
  assert(L["將一併略過 %d 個後續任務"]:format(15):find("15",1,true))
end
print(faction.." skip confirmation: choices, cancellation, chains, alternate paths, pages and translations passed")
