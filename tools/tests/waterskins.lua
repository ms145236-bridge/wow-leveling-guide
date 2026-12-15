-- Alliance waterskins: the fill sites differ from the hand-in and the Horde pond.
-- Player observations: https://github.com/Questie/QuestieDB/issues/358
function UnitFactionGroup() return "Alliance" end
local ns = {}
assert(loadfile("addon/ShengLeveling/Data/RouteA.lua"))("",ns)
local sites = {
  [94497]={1437,64.8,74.8}, [94499]={1433,66.3,62.9},
  [94500]={1440,34.2,47.8}, [94502]={1436,45.59,59.91},
}
local count = 0
for _,station in ipairs(ns.Route.stations) do
  for _,s in ipairs(station.steps) do
    local p = sites[s.q]
    if p and s.t=="do" then
      assert(s.map==p[1] and s.x==p[2] and s.y==p[3], "water objective "..s.q)
      assert(s.when.class[1]=="SHAMAN")
      sites[s.q]=nil
      count=count+1
    end
  end
end
assert(count==4)
print("Alliance Call of Water: 3 fill sites and Westfall pond OK")
