-- #5211 counts conversations with spirit 11064. NPCs 8530/8531/8532 all summon it.
local names = {
  zhTW={"達隆郡居民的靈魂","吃人的食屍鬼","喋喋不休的食屍鬼","生病的剝皮者"},
  enUS={"Darrowshire Spirit","Cannibal Ghoul","Gibbering Ghoul","Diseased Flayer"},
}
local faction
function UnitFactionGroup() return faction end
function InCombatLockdown() return false end
function GetMacroInfo() return 1 end
function GetTime() return 100 end
local function noop() end
local widget = {GetFrameLevel=function() return 1 end}
function CreateFrame() return setmetatable({}, {__index=widget}) end
widget.CreateTexture = CreateFrame
setmetatable(widget, {__index=function() return noop end})

local function check(side, game)
  faction = side
  local tag, expected = side.." "..game, names[game]
  local ui = game=="zhTW" and "enUS" or "zhTW"
  local journal = {kind="monster",text=expected[1].." 14/15",have=14,need=15,done=false}
  local written
  local settings = {markOn=true,markIcon=8,showTarget=true}
  local ns = {
    gameLoc=game, gameZh=game=="zhTW", uiLoc=ui, uiZh=ui=="zhTW",
    L=setmetatable({}, {__index=function(_,k) return k end}), Pad=function(s) return s end,
    C={impl={},IsOnQuest=function(q) return q==5211 end, Objectives=function(q) if q==5211 then return {journal} end end,
       IsReady=noop, AreaName=noop, MapName=noop},
    UI={Get=function(k) return settings[k] end}, try=function(_,fn,...) return fn(...) end,
    Macro={default={target="target"},Write=function(_,_,_,body) written=body end},
  }
  local route = "Data/Route"..(side=="Alliance" and "A" or "")
  for _,file in ipairs({route,route.."_enUS","Engine","Target"}) do
    assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling",ns)
  end
  ns.E.Localize()
  local work
  for _,st in ipairs(ns.Route.stations) do
    for _,s in ipairs(st.steps) do if s.q==5211 and s.t=="do" then work=s end end
  end
  local state = {cur=1,steps={{s=assert(work,tag),key="d:5211"}}}
  local T, quest = ns.T, ns.Route.quests[5211]
  assert(#quest.mob==1 and quest.mob[1][2]==15 and #quest.tgo==1,tag.." split the journal objective")
  T.Create(CreateFrame())
  T.Update(state)
  local list = T.Targets(state)
  assert(#list==4 and list[1]==expected[1],tag.." targets: "..table.concat(list,", "))
  -- Always try the spirit first. Rotate the fallback mobs within the byte limit.
  local pending = {}
  for j=2,4 do pending[expected[j]]=true end
  for i=1,3 do
    assert(written==T.MacroText() and #written<=240 and written:find("/run MGTP()",1,true),tag)
    local first,backup = written:match("\n/targetexact ([^\n]+)\n/targetexact %[noexists%] ([^\n]+)")
    first = first and first:gsub("^%[noexists%] ","")
    assert(first==expected[1] and pending[backup],tag.." "..written)
    pending[backup]=nil
    MGTP()
    assert(not ns.E.MobDone(5211)[1],tag.." advanced before spirit credit")
  end
  assert(not next(pending),tag)
  journal.text,journal.have,journal.done = expected[1].." 15/15",15,true
  T.Update(state)
  assert(ns.E.MobDone(5211)[1] and #T.Targets(state)==0,tag)
  assert(T.MacroText()=="" and not written:find("/targetexact",1,true),tag.." stale macro")

  -- #4726 counts one item picked up after using the device on a broodling.
  local broodlings = game=="zhTW" and {"黑色小龍","熾熱小龍"} or {"Black Broodling","Scalding Broodling"}
  ns.C.IsOnQuest = function(q) return q==4726 end
  ns.C.Objectives = function(q) if q==4726 then return {journal} end end
  local count = 0
  for _,st in ipairs(ns.Route.stations) do
    for _,s in ipairs(st.steps) do
      if s.q==4726 and s.t=="do" then
        count = count+1
        local entry = {cur=1, steps={{s=s, key="d:4726:"..count}}}
        journal = {kind="item",text="7/8",have=7,need=8,done=false}
        T.Update(entry)
        assert(#T.Targets(entry)==2,tag.." missing broodling targets")
        for _,name in ipairs(broodlings) do
          assert(written:find(name,1,true) and #written<=240,tag.." "..written)
        end
        journal.have,journal.done = 8,true
        T.Update(entry)
        assert(#T.Targets(entry)==0 and not written:find("/targetexact",1,true),tag.." stale broodling")
      end
    end
  end
  assert(count==(side=="Alliance" and 2 or 1),tag.." check leveling and dungeon steps")

  -- #1027: the slime leaves a chest. Only the item inside counts toward the quest.
  if side=="Alliance" then
    local slime = game=="zhTW" and "腐爛的泥漿怪" or "Rotting Slime"
    local chest = game=="zhTW" and "生鏽的箱子" or "Rusty Chest"
    local info = ns.Route.quests[1027]
    assert(#info.mob==1 and #info.objs==1 and info.objs[1]==chest,tag.." lost #1027 chest objective")
    local step
    for _,st in ipairs(ns.Route.stations) do
      for _,s in ipairs(st.steps) do if s.q==1027 and s.t=="do" then step=s end end
    end
    local entry = {cur=1,steps={{s=assert(step,tag.." missing #1027"),key="d:1027"}}}
    ns.C.IsOnQuest = function(q) return q==1027 end
    ns.C.Objectives = function(q) if q==1027 then return {journal} end end
    journal = {kind="item",text="0/1",have=0,need=1,done=false}
    T.Update(entry)
    local targets = T.Targets(entry)
    assert(#targets==1 and targets[1]==slime,tag.." missing #1027 slime")
    assert(#info.tgo==1 and written:find("/targetexact [^\n]*"..slime) and not written:find(chest,1,true),tag.." "..written)
    journal.text,journal.have,journal.done = "1/1",1,true
    T.Update(entry)
    assert(#T.Targets(entry)==0 and not written:find("/targetexact",1,true),tag.." stale #1027 slime")
  end
end
for _,side in ipairs({"Alliance","Horde"}) do
  for _,game in ipairs({"zhTW","enUS"}) do check(side,game) end
end
print("Darrowshire and broodlings (both factions), Raene's Cleansing (Alliance) passed in zhTW and enUS")
