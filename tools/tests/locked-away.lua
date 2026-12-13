-- The outhouse asks for its key before a normal quest-log objective exists.
local faction, bag
function UnitFactionGroup() return faction end
function GetItemCount(id) return id == 12738 and bag or 0 end
function InCombatLockdown() return false end
local frame = setmetatable({GetFrameLevel=function() return 1 end}, {__index=function() return function(self) return self end end})
function CreateFrame() return frame end
for _, side in ipairs({"Alliance","Horde"}) do
  faction = side
  for _, loc in ipairs({"zhTW","enUS","zhCN","deDE","esES","esMX","frFR","koKR","ptBR","ruRU"}) do
    local ns = {C={impl={}, AreaName=function() end, IsOnQuest=function() return false end}, uiZh=true, gameZh=loc=="zhTW", gameLoc=loc,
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
    local count=0
    for _, station in ipairs(ns.Route.stations) do
      for _, s in ipairs(station.steps) do
        if s.q==5059 or s.q==5060 then
          count=count+1
          local state={cur=1,steps={{s=s,key=s.t..s.q}}}
          for _, n in ipairs({0,1}) do
            bag=n
            ns.T.Update(state)
            local text=ns.T.MacroText()
            local wanted=s.q==5059 and s.t~="turnin" and n==0
            assert((text:find("/targetexact [noexists] "..mob,1,true)~=nil)==wanted, side.." "..loc.." "..s.t.." "..text)
            if wanted then assert(text:find("/tm ",1,true)) end
            if s.q==5060 and s.t=="do" then assert(text:find(ns.Route.quests[5060].tgo[1][1],1,true)) end
          end
        end
      end
    end
    assert(count==6)
  end
end
print("Locked Away: both factions, ten locales, before and after looting the key passed")
