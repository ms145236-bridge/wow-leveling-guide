-- Labels use the interface language even if the game client is in another language.
local faction
function UnitFactionGroup() return faction end
function UnitRace() if faction=="Alliance" then return "Human","Human",1 end return "Orc","Orc",2 end
function UnitClass() return "Warrior","WARRIOR" end
function UnitLevel() return 55 end
function wipe(t) for k in pairs(t) do t[k]=nil end end
local function test(side,loc)
  faction=side
  local alliance=side=="Alliance"
  local route="Data/Route"..(alliance and "A" or "")
  local ns={uiLoc=loc,uiZh=loc=="zhTW",gameLoc="zhTW",gameZh=true,
    Pad=function(s) return s end, C={IsOnQuest=function() return false end,IsTurnedIn=function() return false end,
    AreaName=function() return "客戶端地名" end,MapName=function() end},
    db={skip={},mark={},latch={},notNow={},pin={},dNo={},start=alliance and "Human" or "Orc"}}
  local function loadAddon(file) assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling",ns) end
  loadAddon(route)
  if not ns.uiZh then
    loadAddon("Locales/"..loc)
    loadAddon(route.."_"..loc)
    ns.L=assert(ns.Locales[loc])
    assert(ns.L["%s前置"] and ns.L["黑龍開門前置"],loc)
  else
    ns.L=setmetatable({},{__index=function(_,key) return key end})
  end
  loadAddon("Engine")
  loadAddon("UI")
  ns.UI.Get=function() return false end
  local E,UI=ns.E,ns.UI
  E.Localize()
  E.Build()
  local mail
  for _,station in ipairs(ns.Route.stations) do
    for _,s in ipairs(station.steps) do
      if s.t=="do" and s.q==93406 then
        mail=s
        assert(s.desc and s.desc:find("4",1,true) and s.map==1452,loc.." 93406")
      end
    end
  end
  assert(mail,side.." Missing Mail")
  if alliance then
    local dragon, scout = 0, 0
    for _,station in ipairs(ns.Route.stations) do
      for _,s in ipairs(station.steps) do
        if s.t=="do" and s.q==4182 then
          dragon=dragon+1
          local name=loc=="zhTW" and "火鱗龍人" or loc=="zhCN" and "火鳞龙人"
          assert(s.hint and s.hint:find("4",1,true) and (not name or s.hint:find(name,1,true)),loc.." 4182 "..station.id)
        elseif s.t=="do" and s.q==94888 then
          scout=scout+1
          assert(s.desc and s.desc~="" and s.map==2548 and s.x and s.y,loc.." 94888 "..station.id)
          if loc=="zhTW" then assert(s.desc:find("暮光鑰匙",1,true)) end
        end
      end
    end
    assert(dragon>=3 and scout>=2,"missing route or dungeon prerequisites")
    local targets=ns.Route.quests[4182].tgo
    assert(targets[3][1]=="火鱗龍人" and targets[4][1]=="黑色幼龍","match quest log order")
  end
  local function check(q,d)
    local name=d.name=="黑石深淵 第二趟" and "黑石深淵" or d.name
    assert(name and name~=d.id and name~="",loc.." "..d.id)
    local label=ns.L["%s前置"]:format(name)
    for _,verb in ipairs({"accept","do","turnin"}) do
      local s={t=verb,q=q}
      local title=UI.StepTitle(s)
      assert(title:find(label,1,true) and title:find(E.Title(s),1,true),side.." "..loc.." "..q.." "..title.." missing "..label)
    end
  end
  local n=0
  for _,d in ipairs(E.dungeons) do
    for _,step in ipairs(d.list) do
      local s=step.s
      if s.ph=="pre" and s.t=="turnin" and s.q then
        local title=UI.StepTitle(s)
        if alliance and (s.q>=4182 and s.q<=4186 or s.q==4223 or s.q==4224) then
          assert(title:find(ns.L["黑龍開門前置"],1,true))
        else check(s.q,d) end
        n=n+1
      end
    end
  end
  assert(n>0)
  local upper=assert(E.byId[alliance and "05-d27" or "05-d34"])
  check(4726,upper)
  if loc=="frFR" then assert(upper.name=="Pic Rochenoire supérieur",upper.name) end
  if not ns.uiZh then
    for _,d in ipairs(E.dungeons) do
      assert(d.name~="客戶端地名")
      if loc~="enUS" then assert(d.name~="Excavation Site: Wetlands",loc) end
    end
  end
  if alliance then
    check(5089,upper)
    check(4022,E.byId["05-d12"])
    local target={t="do",q=4024}
    assert(UI.StepTitle(target)==E.Title(target),"same-name dungeon objective is not the prerequisite")
    check(5065,E.byId["05-d26"])
    check(132,E.byId["05-d3"])
    if loc=="zhTW" then assert(UI.StepTitle({t="do",q=4726}):find("黑石塔上層前置",1,true)) end
  else check(1489,E.byId["05-d4"]) end
  -- The quest is picked up outside, but its objective is inside the dungeon.
  local s={t="accept",q=alliance and 386 or 1102}
  assert(UI.StepTitle(s)==E.Title(s),loc.." mislabelled a dungeon objective")
  print("Dungeon prereqs",side,loc,n,UI.StepTitle({t="do",q=4726}))
end
for _,side in ipairs({"Alliance","Horde"}) do
  for _,loc in ipairs({"zhTW","zhCN","enUS","deDE","esES","esMX","frFR","koKR","ptBR","ruRU"}) do
    test(side,loc)
    collectgarbage("collect")
  end
end
