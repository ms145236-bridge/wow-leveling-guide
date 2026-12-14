-- Check pickup order in the shipped stations and the actual level gate at Elderwild.
local faction,level,rank,inLog,ready
C_Reputation={GetFactionDataByID=function(id)
  assert(id==2747)
  return rank and {reaction=rank}
end}
function UnitFactionGroup() return faction end
function UnitRace()
  if faction=="Alliance" then return "Human","Human",1 end
  return "Orc","Orc",2
end
function UnitClass() return "Warrior","WARRIOR" end
function UnitLevel() return level end
function UnitXP() return 0 end
function UnitXPMax() return 180800 end
function GetTime() return 100 end
function CreateFrame() return {RegisterEvent=function() end,SetScript=function() end} end
function wipe(t) for k in pairs(t) do t[k]=nil end end

local failures={}
local function check(ok,msg)
  if not ok then failures[#failures+1]=faction.." "..msg end
end
local function run(side,station,post)
  faction,level=side,56
  local db={station=station,skip={},mark={},latch={},notNow={},pin={},carry={},dNo={},fpNodes={}}
  local ns={db=db,UI={Get=function(k) return k=="optional" end}}
  C_QuestLog={
    IsQuestFlaggedCompleted=function(q) return q==post end,
    IsOnQuest=function(id) return id==inLog end,
    IsComplete=function(id) return id==ready end,
  }
  local route=side=="Alliance" and "Data/RouteA" or "Data/Route"
  for _,name in ipairs({"Compat",route,"Engine","Target"}) do
    assert(loadfile("addon/ShengLeveling/"..name..".lua"))("ShengLeveling",ns)
  end
  ns.C.Position=function() return 2482,18.8,62 end
  ns.C.ZoneTexts=function() return "","海加爾山" end
  ns.C.XPBuff=function() return false end
  ns.E.Build()
  local st=assert(ns.E.byId[station])
  local index={}
  for i,row in ipairs(st.list) do index[row.key]=i end
  local function pos(key) return assert(index[key],side.." missing "..key) end
  check(pos("t:"..post)<pos("a:90865"),"turn in The Western Post before Eyes of the Watchers")
  check(pos("a:90865")<pos("d:90865") and pos("d:90865")<pos("t:90865"),"Eyes of the Watchers order")
  check(pos("a:92100")<pos("t:92100") and pos("t:92100")<pos("a:96550"),"veteran before Battle Recall")
  local veteran=st.list[pos("a:92100")].s
  local tip=(veteran.desc or "").." "..(veteran.hint or "")
  check(tip:find("被遺忘的士兵",1,true) and (tip:find("打") or tip:find("殺") or tip:find("擊敗")),
    "missing Forgotten Soldier trigger on a:92100")

  local function targets(key)
    return ns.T.Targets({cur=pos(key),steps=st.list})
  end
  local names=targets("a:92100")
  check(names[1]=="第三次大戰的老兵" and names[2]=="被遺忘的士兵","veteran first, soldier fallback")
  check(#targets("t:96550")==1,"scabbard turn-in must not target soldiers")
  local water=st.list[pos("d:96979")].s
  check(math.abs(water.x-41.6)<0.5 and math.abs(water.y-45.4)<0.5,"fill the gourd by the bridge")
  if side=="Alliance" then
    for _,q in ipairs({93833,93828,93830,95108}) do
      check(pos("t:93826")<pos("a:"..q) and pos("t:93825")<pos("a:"..q),"early burrow pickup "..q)
    end
    check(pos("a:96979")<pos("d:96979") and pos("d:96979")<pos("d:96931")
      and pos("t:96931")<pos("t:96979"),"use the crow bridge on the way, return later")
  end

  -- Isolate each pickup without pinning it or bypassing E.Locate's level filter.
  local function pickup(key,lv,need)
    level=lv
    wipe(db.skip)
    for _,row in ipairs(st.list) do if row.key~=key then db.skip[row.key]=true end end
    local state=ns.E.Locate(st)
    for i,row in ipairs(state.steps) do
      if row.key==key then
        if need then
          assert(state.low[i] and state.lowLv[i]==need and state.cur~=i,key.." missing level gate")
        else
          assert(not state.low[i] and state.cur==i,side.." "..key.." unavailable at "..lv)
        end
        return
      end
    end
    error("missing pickup "..key)
  end
  pickup("a:90865",56)
  if side=="Alliance" then
    assert(pos("t:91698")<pos("a:91696"),"escort before rescue")
    pickup("a:92591",56,57)
    pickup("a:92591",57)
    for q,need in pairs({[94504]=4,[96666]=5}) do
      local when=st.list[pos("t:"..q)].s.when
      inLog=q
      rank=need-1
      check(not ns.E.Applies(when),"early reputation hand-in "..q)
      ready=q
      check(ns.E.Applies(when),"journal ready "..q)
      ready=nil
      rank=need
      check(ns.E.Applies(when),"unlocked reputation hand-in "..q)
      rank,inLog=nil,nil
    end
    local pond=st.list[pos("d:93830")].s
    check(math.abs(pond.x-23)<0.5 and math.abs(pond.y-65)<0.5,"outside pond, not the den")
    for _,q in ipairs({93833,93828,93830}) do
      local step=st.list[pos("a:"..q)].s
      rank=3
      check(not ns.E.Applies(step.when),"unfriendly pickup "..q)
      inLog=q
      check(ns.E.Applies(st.list[pos("d:"..q)].s.when),"existing log "..q)
      inLog=nil
      rank=4
      check(ns.E.Applies(step.when),"neutral pickup "..q)
      rank=nil
      check(ns.E.Applies(step.when),"unknown reputation "..q)
    end
  end
end

run("Alliance","04-58",91881)
run("Horde","04-62",94782)
-- Older clients report the reaction as the third return value.
local modern=C_Reputation
C_Reputation=nil
function GetFactionInfoByID(id) assert(id==2747);return "Barkskin",nil,rank end
local legacy={}
assert(loadfile("addon/ShengLeveling/Compat.lua"))("ShengLeveling",legacy)
for _,value in ipairs({3,4,5,0}) do
  rank=value
  assert(legacy.C.FactionRank(2747)==(value>0 and value or nil))
end
C_Reputation,GetFactionInfoByID,rank=modern,nil,nil

-- Repeated macro presses must keep preferring a newly spawned veteran.
function InCombatLockdown() return false end
local frame=setmetatable({GetFrameLevel=function() return 1 end},{__index=function() return function(self) return self end end})
function CreateFrame() return frame end
for _,side in ipairs({"Alliance","Horde"}) do
  faction=side
  local route=side=="Alliance" and "Data/RouteA" or "Data/Route"
  for _,loc in ipairs({"zhTW","zhCN","enUS","koKR","deDE","frFR","esES","esMX","ptBR","ruRU"}) do
    local ns={C={impl={},AreaName=function() end,IsOnQuest=function() return false end,IsTurnedIn=function() return false end},
      uiZh=true,gameZh=loc=="zhTW",gameLoc=loc,UI={Get=function(k) return k=="markIcon" and 8 or true end},
      try=function() end,Macro={default={target="target"}},L={}}
    local function loadAddon(name) assert(loadfile("addon/ShengLeveling/"..name..".lua"))("",ns) end
    loadAddon(route)
    if not ns.gameZh then loadAddon(route.."_"..loc) end
    loadAddon("Engine")
    ns.E.Localize()
    loadAddon("Target")
    ns.T.Create(frame)
    local mob=ns.Route.quests[side=="Alliance" and 92449 or 95026].tgo[1][1]
    local found=false
    for _,st in ipairs(ns.Route.stations) do
      for _,s in ipairs(st.steps) do
        if s.t=="accept" and s.q==92100 then
          found=true
          ns.T.Update({cur=1,steps={{key="a:92100",s=s}}})
          for i=1,2 do
            local body=ns.T.MacroText()
            local first=body:find(s.tgt,1,true)
            local second=body:find(mob,1,true)
            check(first and second and first<second and #body<=255,loc.." veteran priority "..i)
            MGTP()
          end
        end
      end
    end
    assert(found)
  end
end
assert(#failures==0,table.concat(failures,"\n"))
print("Hyjal pickups: Western Post, veteran trigger, rescue and level checks passed")
