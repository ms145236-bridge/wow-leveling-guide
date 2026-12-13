-- Keep the player, step and map cache fixed while only the journal changes.
local faction, active, position, journal, locked, events, written
function UnitFactionGroup() return faction end
function UnitRace()
  if faction == "Alliance" then return "Human","Human",1 end
  return "Orc","Orc",2
end
function UnitClass() return "Mage","MAGE" end
function UnitLevel() return 60 end
function UnitXP() return 0 end
function UnitXPMax() return 20000 end
local held
function GetItemCount(id) return id==held and 1 or 0 end
function GetTime() return 100 end
function InCombatLockdown() return locked end
function GetMacroInfo() return 1 end
function wipe(t) for k in pairs(t) do t[k]=nil end end
function strtrim(s) return s:match("^%s*(.-)%s*$") end

local function noop() end
local widgets = setmetatable({GetFrameLevel=function() return 1 end,
  SetScript=function(_,event,handler) if event=="OnEvent" then events=handler end end}, {__index=function() return noop end})
function CreateFrame() return setmetatable({}, {__index=widgets}) end
widgets.CreateTexture, widgets.CreateFontString = CreateFrame, CreateFrame
UIParent = {GetEffectiveScale=function() return 1 end}
local world, mini = {}, {}
local function point(map,x,y) return string.format("%d:%.4f,%.4f",map,x,y) end
local pins = {
  RemoveAllWorldMapIcons=function() world={} end,
  RemoveAllMinimapIcons=function() mini={} end,
  AddWorldMapIconMap=function(_,_,_,m,x,y) world[#world+1]=point(m,x*100,y*100) end,
  AddMinimapIconMap=function(_,_,_,m,x,y) mini[#mini+1]=point(m,x*100,y*100) end,
}
function LibStub() return pins end

local settings = {arrow=true,mapSteps=0,miniSteps=1,pinSize=18,miniPinSize=16,pinMergeX=1,
  pinAlpha=100,optional=true,markOn=true,markIcon=8,showTarget=true}
local function setup(route)
  local ns = {
    C={impl={}, IsOnQuest=function(q) return q==active end, LogQuestIDs=function() return {active} end,
       Objectives=function(q) if q==active then return journal end end, Position=function() return unpack(position) end,
       IsReady=noop, IsTurnedIn=noop, XPBuff=noop, ZoneTexts=noop, Bind=noop},
    UI={Get=function(k) return settings[k] end}, L=setmetatable({}, {__index=function(_,k) return k end}),
    db={skip={},mark={},latch={},notNow={},pin={},fpNodes={},carry={},dNo={}},
    Macro={default={target="target"},Find=function() return 1 end,Write=function(_,_,_,body) written=body end}, try=function(_,fn,...) return fn(...) end, gameLoc="zhTW",gameZh=true,
  }
  for _,f in ipairs({route,"Engine","Map","Target"}) do
    assert(loadfile("addon/ShengLeveling/"..f..".lua"))("ShengLeveling",ns)
  end
  ns.E.Build()
  ns.T.Create(CreateFrame())
  return ns
end

local function hunt(ns,q)
  for _,station in ipairs(ns.Route.stations) do
    for _,s in ipairs(station.steps) do
      if s.t=="do" and s.q==q then return s,station.id end
    end
  end
  error("missing hunt "..q)
end

-- With a nearby yeti hunt, exact commands may not all fit in one macro.
-- Rotating must still reach everyone without matching the completed guard.
local function checkMacro(ns,row)
  local state = {cur=1,steps={row,{s=hunt(ns,3783),key="d:3783"}},group={2}}
  ns.T.Update(state)
  local names, allowed, first = ns.T.Targets(state), {}, {}
  assert(#names==4 and not table.concat(names):find("冬泉巢穴守衛",1,true))
  for _,name in ipairs(names) do allowed[name]=true end
  for _=1,#names do
    local body = ns.T.MacroText()
    assert(#body<=240 and body:find("/run MGTP()",1,true),body)
    local lead
    for line in body:gmatch("[^\n]+") do
      if line:find("^/tar") then
        local name = line:match("^/targetexact %[noexists%] (.+)$") or (not lead and line:match("^/targetexact (.+)$"))
        assert(allowed[name], "unsafe command: "..line)
        lead = lead or name
      end
    end
    for name in pairs(allowed) do assert(body:find(" "..name.."\n",1,true), body) end
    assert(lead and not first[lead],body)
    first[lead]=true
    MGTP()
  end
  local saved = written
  locked=true
  journal[1].done=true
  ns.T.Update(state)
  assert(saved==written,"macro changed in combat")
  locked=false
  events(nil,"PLAYER_REGEN_ENABLED")
  assert(written~=saved and not written:find("冬泉薩滿",1,true) and written:find("冬泉巨熊怪",1,true))
  journal[1].done=false
end

local function points(s)
  local list = {point(s.map,s.x,s.y)}
  for _,p in ipairs(s.more or {}) do list[#list+1]=point(unpack(p)) end
  return list
end
local function snapshot(s)
  local list = points(s)
  for i,group in ipairs(s.mobPoints or {}) do
    list[#list+1] = "group"..i
    for _,p in ipairs(group) do list[#list+1]=point(unpack(p)) end
  end
  return table.concat(list,"|")
end

local loot = {[358]={"防腐劑",8}, [891]={"塞拉摩徽章",10}}
local function check(ns,q)
  local s,id = hunt(ns,q)
  local row = {s=s,key="d:"..q}
  local st = {id=id,map=s.map,lv={1,2},list={row}}
  row.st = st
  active,position = q,{s.map,s.x,s.y}
  local info, original = ns.Route.quests[q],snapshot(s)
  local function update(mask,reverse)
    local tag = faction.." "..q.." mask "..mask..(reverse and " reversed" or "")
    local expected, kills, locations = {},{},{}
    journal = {}
    for i,group in ipairs(info.tgo) do
      local done = math.floor(mask/2^(i-1))%2==1
      local kill = info.mob[i][3]==1
      local label,need = group[1],loot[q] and 1 or info.mob[i][2]
      if not kill then label,need = unpack(loot[q]) end
      local have = done and need or need-1
      local entry = {text=label..": "..have.."/"..need,have=have,need=need,done=done}
      table.insert(journal,reverse and 1 or #journal+1,entry)
      if not done then
        for _,name in ipairs(group) do
          expected[name]=true
          if kill then kills[name]=true end
        end
        for _,p in ipairs(s.mobPoints and s.mobPoints[i] or {}) do locations[point(unpack(p))]=true end
      end
    end
    local state = ns.E.Locate(st)
    assert(state.cur==1 and state.steps[1].key==row.key,tag.." changed step")
    local names = ns.T.Targets(state)
    local drops = false
    for _,name in ipairs(names) do
      assert(expected[name],tag.." duplicate or completed target "..name)
      assert(not drops or not kills[name],tag.." kill after loot source "..name)
      if not kills[name] then drops=true end
      expected[name]=nil
    end
    assert(not next(expected),tag.." missing target "..tostring(next(expected)))
    if q==8464 and mask==2 and not reverse then checkMacro(ns,state.steps[1]) end

    local current = points(state.steps[1].s)
    if mask==0 then
      assert(table.concat(current,"|")==table.concat(points(s),"|"),tag.." changed initial route")
    end
    local visible = {}
    for _,p in ipairs(current) do
      assert(mask==0 or locations[p],tag.." point outside pending objectives "..p)
      visible[p]=true
    end
    ns.P.Update(state)
    assert(#mini==1 and mini[1]==current[1],tag.." stale minimap "..table.concat(mini," "))
    assert(#world>0,tag.." missing world pins")
    assert(table.concat(world,"|"):find(current[1],1,true),tag.." merged pin lost navigation point")
    for _,p in ipairs(world) do assert(visible[p],tag.." stale world pin "..p) end
    assert(snapshot(s)==original,tag.." mutated route")
    table.sort(current)
    return table.concat(current,"|")
  end
  local full = 2^#info.tgo-1
  local initial = update(0)
  local single = {}
  for mask=1,full-1 do
    local actual = update(mask)
    assert(update(mask,true)==actual,q.." journal order changed points")
    if q==8464 and (mask==3 or mask==5 or mask==6) then
      assert(not single[actual],faction.." 8464 identical locations for distinct mobs")
      single[actual]=true
    end
  end
  assert(update(0)==initial,q.." reset did not restore locations")
end

-- Reversed item rows without an item cache, including one remaining instance drop.
local function checkLoot(ns,q,missing,label,mob)
  active=q
  local s=hunt(ns,q)
  local info=ns.Route.quests[q]
  assert(info.drops[missing]==label)
  journal={}
  for i,text in ipairs(info.drops) do
    table.insert(journal,1,{kind="item",text=text,done=i~=missing})
  end
  local view=ns.E.MobAction(s)
  local names=ns.T.Targets({cur=1,steps={{s=view}}})
  assert(table.concat(names,"|")==table.concat(info.tgo[missing],"|") and table.concat(names):find(mob,1,true),q)
  if q==82084 then
    assert(not view.x and not view.more,"no outdoor pin for an instance drop")
  else
    local group=s.mobPoints[missing]
    assert(view.x==group[1][2] and view.y==group[1][3],q)
  end
end

for _,side in ipairs({"Alliance","Horde"}) do
  faction = side
  local alliance = side=="Alliance"
  local ns = setup(alliance and "Data/RouteA" or "Data/Route")
  checkLoot(ns,8421,1,"腐爛的木頭","鐵木遊蕩者")
  checkLoot(ns,92553,1,"小蛋","逐風者")
  if alliance then
    checkLoot(ns,317,1,"大塊野豬肉","峭壁野豬")
    active=4450
    journal={{text="古德斯迪爾的長劍",done=true},{text="延誤的包裹",done=false},
             {text="水晶蜘蛛腿",done=true},{text="古德斯迪爾的帳本",done=true}}
    local parcel=ns.E.MobAction(hunt(ns,4450))
    assert(parcel.mobState=="3" and not parcel.x,"wrong quest item after reversing the ledger objectives")
    active=4282
    local state={cur=1,steps={{s=hunt(ns,4282)}}}
    for i,id in ipairs({11464,11465}) do
      held=id
      assert(table.concat(ns.T.Targets(state))==ns.Route.quests[4282].tgo[3-i][1])
    end
    held=nil
  else checkLoot(ns,82084,3,"法拉克莎草紙","祖爾法拉克殭屍") end
  for _,q in ipairs(alliance and {8464,3823,96137} or {8464,380,358,891}) do check(ns,q) end
end
print("Both factions: hunt targets, macro rotation and map pins follow journal progress and resets")
