-- Zul'Kunda: keep the remaining ears with the key hunt, before Zimmix leaves.
local function targets(quests, locale)
  local shared = {}
  for _, name in ipairs(quests[189].tgo[1]) do shared[name] = true end
  for _, name in ipairs(quests[97329].tgo[1]) do
    if shared[name] and (not locale or name == locale[1] or name == locale[2]) then return end
  end
  error("No common Bloodscalp target for the ears and key")
end

local function check(faction, path)
  function UnitFactionGroup() return faction end
  local ns, steps, stations = {}, {}, {}
  assert(loadfile(path..".lua"))("", ns)
  for _, station in ipairs(ns.Route.stations) do
    for _, step in ipairs(station.steps) do
      steps[#steps+1] = step
      stations[#steps] = station
    end
  end
  local function find(id, action)
    local at
    for i, step in ipairs(steps) do
      if step.q == id and step.t == action then
        assert(not at, faction.." duplicate "..action.." #"..id)
        at = i
      end
    end
    return assert(at, faction.." missing "..action.." #"..id)
  end

  local key, ears = find(97329, "do"), find(189, "do")
  local cage, unlock = find(97329, "accept"), find(97329, "turnin")
  assert(ears == key + 1, faction.." #189 must immediately follow the #97329 hunt")
  assert(find(189, "accept") < cage and cage < key)
  assert(ears < unlock and unlock < find(97331, "accept"))
  assert(stations[cage] == stations[unlock], faction.." split key hunt")
  for _, i in ipairs({key, ears}) do
    local s = steps[i]
    assert(not s.more and s.map == 1434 and math.abs(s.x-23.43) <= 0.51 and math.abs(s.y-12.37) <= 0.51,
      faction.." #"..s.q.." outside the shared Zul'Kunda camp")
  end
  for _, action in ipairs({"accept", "turnin"}) do
    local i = find(189, action)
    if action == "turnin" then assert(i > ears) end
    local s = steps[i]
    assert(not s.more and s.map == 1434 and s.x == 27 and s.y == 77.13, faction.." missing Kebok at Booty Bay")
  end
  if faction == "Horde" then
    local cargo = find(97328, "do")
    local stash = steps[cargo]
    assert(cage < cargo and cargo < key and stash.map == 1434 and stash.x == 24.14 and stash.y == 12.13,
      "Use the Stolen Shipment spawn, not the quest starter")
    local tusks = find(581, "turnin")
    assert(find(581, "do") < tusks and tusks < find(582, "accept"))
  end

  targets(ns.Route.quests, {"血頂斥候", "血頂獵人"})
  for _, code in ipairs({"enUS","deDE","esES","esMX","frFR","koKR","ptBR","ruRU","zhCN"}) do
    assert(loadfile(path.."_"..code..".lua"))("", ns)
    targets(ns.RouteL[code]().quests, code == "enUS" and {"Bloodscalp Scout", "Bloodscalp Hunter"})
  end
end

check("Horde", "addon/ShengLeveling/Data/Route")
check("Alliance", "addon/ShengLeveling/Data/RouteA")
print("Zul'Kunda: both factions combine Bloodscalp Ears and the Primitive Key before the escort")
