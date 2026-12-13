-- The outhouse asks for its key before a normal quest-log objective exists.
local faction, bag, key, map, on, completed, instance
function IsInInstance() return instance ~= nil end
function GetInstanceInfo() return nil,nil,nil,nil,nil,nil,nil,instance end
function UnitFactionGroup() return faction end
function GetItemCount(id) return id == key and bag or 0 end
function strtrim(s) return s:match('^%s*(.-)%s*$') end
function InCombatLockdown() return false end
local frame = setmetatable({GetFrameLevel=function() return 1 end}, {__index=function() return function(self) return self end end})
function CreateFrame() return frame end
for _, side in ipairs({"Alliance","Horde"}) do
  faction = side
  for _, loc in ipairs({"zhTW","enUS","zhCN","deDE","esES","esMX","frFR","koKR","ptBR","ruRU"}) do
    local ns = {C={impl={}, AreaName=function() end, IsOnQuest=function(q) return on==q end,
      IsTurnedIn=function(q) return completed==q end, Position=function() return map end}, uiZh=true, gameZh=loc=="zhTW", gameLoc=loc,
      UI={Get=function(k) return k=="markIcon" and 8 or true end}, try=function() end,
      Macro={default={target="target"}}, L={}}
    local function loadAddon(file) assert(loadfile("addon/ShengLeveling/"..file..".lua"))("",ns) end
    local route = side=="Alliance" and "Data/RouteA" or "Data/Route"
    loadAddon(route)
    if not ns.gameZh then loadAddon(route.."_"..loc) end
    loadAddon("Engine")
    ns.E.Localize()
    loadAddon("Target")
    ns.T.Create(frame)
    local mob = ns.Route.quests[5059].tgo[1][1]
    if loc=="zhTW" then assert(mob=="遊蕩的骷髏") end
    if loc=="enUS" then assert(mob=="Wandering Skeleton") end
    local count, covered=0, {}
    local expected = side=="Alliance"
      and {91740,97236,94490,184,968,96138,96137,94885,1392,3181,3884,939,7735,4264}
      or {830,96876,97281,96877,98424,94490,460,97288,883,884,897,885,6981,95664,4881,2,1918,23,24,6564,6922,1480,1392,94973,2876,7738,3884,5123,7761}
    for _, station in ipairs(ns.Route.stations) do
      for _, s in ipairs(station.steps) do
        if s.starter then
          local src=s.starter
          local q=src.quest or s.q
          covered[q]=(covered[q] or 0)+1
          local state={cur=1,steps={{s=s,key=s.t..q}}}
          local function text()
            ns.T.Update(state)
            return ns.T.MacroText()
          end
          key,bag,map,instance=src.item,0,src.map or s.map,src.instanceID
          local first=assert(s.starterMobs[1])
          local body=text()
          assert(#body<=240 and body:find("/tm ",1,true) and body:find("/tar",1,true), loc.." "..q.." "..body)
          if #s.starterMobs==1 then assert(body:find("/targetexact [noexists] "..first,1,true)) end
          if q==939 then assert(first==(loc=="zhTW" and "薩瓦里克" or loc=="enUS" and "Xavaric" or first)) end
          bag=1
          assert(text()=="", "already held "..q)
          if src.container then key=src.container; assert(text()=="") end
          bag,on=0,q
          assert(text()=="")
          on,completed=nil,q
          assert(text()=="")
          completed=nil
          if src.instanceID then instance=nil; assert(text()=="") end
          if src.map then map=1436; assert(text()=="") end
        elseif s.t=="accept" and (s.q==781 or s.q==6681 or s.q==91741 or s.q==4264 or s.q==624 or s.q==7506) then
          assert(#ns.T.Targets({cur=1,steps={{s=s}}})==0, "not a hunt "..s.q)
        end
        if s.q==5059 or s.q==5060 then
          key=12738
          count=count+1
          local state={cur=1,steps={{s=s,key=s.t..s.q}}}
          for _, n in ipairs({0,1}) do
            bag=n
            ns.T.Update(state)
            local text=ns.T.MacroText()
            local wanted=s.q==5059 and s.t~="turnin" and n==0
            assert((text:find("/targetexact [noexists] "..mob,1,true)~=nil)==wanted, side.." "..loc.." "..s.t.." "..text)
            if wanted then assert(text:find("/tm ",1,true)) end
            if s.q==5060 and s.t~="turnin" then assert(text:find(ns.Route.quests[5060].tgo[1][1],1,true)) end
          end
          if s.q==5060 then
            key,bag=12739,1
            ns.T.Update(state)
            assert(ns.T.MacroText()=="")
          end
        end
      end
    end
    assert(count==6)
    for _,q in ipairs(expected) do assert(covered[q]==((q==3181 or q==4264) and 2 or 1), side.." "..loc.." "..q) end
  end
end
print("Drop starters and Locked Away: both factions, ten locales, before and after looting the key passed")
