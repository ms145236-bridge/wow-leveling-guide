-- Check the actual main-route steps, not the separate dungeon prerequisites.
local faction = arg[1]
assert(faction == "Alliance" or faction == "Horde")
function UnitFactionGroup() return faction end
local alliance = faction == "Alliance"
local path = "addon/ShengLeveling/Data/" .. (alliance and "RouteA" or "Route")
local ns = {}
assert(loadfile(path .. ".lua"))("ShengLeveling", ns)
local id, index
for _, station in ipairs(ns.Route.stations) do
  for i, step in ipairs(station.steps) do
    if not step.ph and step.q == (alliance and 965 or 93786) and step.t == (alliance and "accept" or "do") then
      assert(not id, "duplicate main-route landmark")
      id, index = station.id, i
      local text = step.desc or ""
      if alliance then
        assert(step.map == 1439 and step.x == 39.05 and step.y == 43.55)
        assert(station.steps[i-1].q == 4761 and step.tgt == "哨兵艾麗莎·星風")
        assert(text:find("上樓") and text:find("朝西的陽台"), "missing upper balcony")
      else
        assert(step.map == 2548 and step.x == 45.2 and step.y == 80.7)
        assert(station.steps[i+1].q == 93787 and step.hint:find("草原溪地雇農 ×12"))
        assert(text:find("南方守望南側繞開聯盟衛兵"), "missing guard detour")
      end
    end
  end
end
assert(id, "missing landmark")
for _, locale in ipairs({"enUS","esES","esMX","zhCN","koKR","frFR","ptBR","deDE","ruRU"}) do
  assert(loadfile(path .. "_" .. locale .. ".lua"))("ShengLeveling", ns)
  local desc = ns.RouteL[locale]().stations[id].steps[index].desc
  assert(desc and desc ~= "", "missing landmark in " .. locale)
end
print(faction .. " route landmark OK (10 locales)")
