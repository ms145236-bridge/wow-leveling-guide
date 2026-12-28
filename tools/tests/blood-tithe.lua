-- Run from the ShengLeveling repository root with Lua 5.1.
-- Exercise Core's real point selector without creating frames or running WoW.
local root = "addon/ShengLeveling/"
local file = assert(io.open(root .. "Core.lua", "rb"))
local source = file:read("*a"):gsub("\r\n", "\n")
file:close()
local selector = assert(source:match("(local function navPoint%([^)]+%).-\nend)\n"),
                        "Cannot locate Core.lua navPoint")
local factory = assert(loadstring("local C, MG = ...\n" .. selector .. "\nreturn navPoint"))
local uiFile = assert(io.open(root .. "UI.lua", "rb"))
local ui = uiFile:read("*a"):gsub("\r\n", "\n")
uiFile:close()
local function checkUI(ns, step)
  local env = {
    MG=ns, UI={TurninTip=function() end}, E={VerbTitle=function() return "" end,
      StarFor=function() end, dungeonPrereqs={}}, questBody={}, L={["目標"]="Objective"},
    C={QuestText=function() return "", "game story first" end,
       Objectives=function() return {{text="Find",have=0,need=1},{text="Listen",have=1,need=1,done=true}} end},
    sleepingBag={}, onyPre={}, GOLD={}, TEXT={}, DIM={}, GREEN={},
    GameTooltip={SetOwner=function() end, Show=function() end}, tipScale=function() end,
  }
  local chunk = assert(loadstring(assert(ui:match("function UI.StepTooltip%([^\n]+.-\nend\n")) ..
    assert(ui:match("local function objectiveLines%([^\n]+.-\nend\n")) .. "return objectiveLines"))
  local lines = setfenv(chunk, setmetatable(env, {__index=_G}))()
  for _, same in ipairs({true,false}) do
    ns.sameLang = same
    local text, _, _, count = lines(step)
    assert(text == step.hint and count == "0/1")
    local rowCode = assert(ui:match('if i == state.cur then%s+row.cur:Show%(%)%; row.strip:Show%(%)%s+(if s.t == "do" and s.q then.-)\n    elseif skipped then'))
    local progress
    env.s, env.paint = step, function() end
    env.row = {prog={SetText=function(_, value) progress = value end}}
    local render = setfenv(assert(loadstring(rowCode)), env)
    render()
    assert(progress == "0/1", "optional story counted in step list: "..tostring(progress))
    env.s = {t="do",q=12345}
    render()
    assert(progress == "1/2", "ordinary multi-objective quest lost its second objective")
    local shown = {}
    env.addLine = function(t) shown[#shown+1] = t end
    env.UI.StepTooltip({},step)
    assert(shown[2] == step.hint and #shown == 4, "show route hint and both journal objectives")
  end
end
local failures = 0
for _, case in ipairs({
  {"Alliance", "RouteA", 62.10, 73.34},
  {"Horde", "Route", 62.08, 73.17},
}) do
  local faction = case[1]
  function UnitFactionGroup() return faction end
  local ns, steps, stationID, index = {}, {}
  assert(loadfile(root .. "Data/" .. case[2] .. ".lua"))("ShengLeveling", ns)
  for _, station in ipairs(ns.Route.stations) do
    for i, step in ipairs(station.steps) do
      if step.q == 92679 then
        assert(not steps[step.t], faction .. " duplicate " .. step.t)
        steps[step.t] = step
        if step.t == "do" then stationID, index = station.id, i end
      end
    end
  end
  local objectives
  local navPoint = factory({
    Position = function() return 2521, 62.2, 75.3 end,
    Objectives = function(q) assert(q == 92679); return objectives end,
  }, {})
  local function check(stage, label, x, y, tolerance)
    local p = assert(navPoint(assert(steps[stage], faction .. " missing " .. stage)))
    local ok = p[1] == 2521 and math.abs(p[2]-x) < 0.001 and math.abs(p[3]-y) < tolerance
    print(("%s %s: %d %.2f,%.2f %s"):format(faction, label, p[1], p[2], p[3], ok and "OK" or "FAIL"))
    if not ok then failures = failures + 1 end
  end
  check("accept", "accept", case[3], case[4], 0.001)
  objectives = {{have=0, done=false}, {have=0, done=false}}
  check("do", "story skipped", 46.7, 81.95, 0.051)
  objectives[2] = {have=1, done=true}
  check("do", "story heard", 46.7, 81.95, 0.051)
  objectives[1] = {have=1, done=true}
  check("turnin", "turnin", 46.7, 81.95, 0.001)
  local function targets(data, loc)
    local groups = data.quests[92679].tgo
    assert(#groups == 2 and #groups[1] == 1 and #groups[2] == 0, loc .. " optional story target")
    local list = data.stations[stationID].steps
    assert(groups[1][1] == list[index+1].tgt, loc .. " must target the turn-in NPC")
    assert(list[index].hint and #list[index].hint > 0, loc .. " missing hint")
  end
  assert(not steps["do"].more, "unexpected alternate waypoint")
  checkUI(ns, steps["do"])
  local base = ns.Route.quests[92679].tgo
  assert(base[1][1] == steps.turnin.tgt and #base[2] == 0)
  for _, loc in ipairs({"deDE","enUS","esES","esMX","frFR","koKR","ptBR","ruRU","zhCN"}) do
    assert(loadfile(root .. "Data/" .. case[2] .. "_" .. loc .. ".lua"))("ShengLeveling", ns)
    targets(ns.RouteL[loc](), loc)
  end
end
io.stdout:flush()
assert(failures == 0, failures .. " Blood Tithe waypoint checks failed")
