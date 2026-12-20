-- Run from the repository root: lua5.1 tools/tests/azshara-tome.lua
function UnitFactionGroup() return "Horde" end
local ns = {}
assert(loadfile("addon/ShengLeveling/Data/Route.lua"))("ShengLeveling", ns)

local function checkTome(step)
  local label = step.t .. " #" .. step.q
  assert(step.npc == "辛多雷召喚寶典" or step.npc == "Sin'dorei Tome of Summoning",
    label .. " wrong NPC: " .. tostring(step.npc))
  assert(step.tgt == "辛多雷召喚寶典", label .. " wrong target")
  assert(step.map == 1447 and step.x == 59.52 and step.y == 31.31, label .. " wrong waypoint")
end

local found = false
for _, station in ipairs(ns.Route.stations) do
  local steps = station.steps
  for i, step in ipairs(steps) do
    if step.t == "turnin" and step.q == 3505 then
      found = true
      checkTome(step)
      local function expect(offset, verb, quest)
        local nextStep = steps[i + offset]
        assert(nextStep and nextStep.t == verb and nextStep.q == quest,
          "Expected " .. verb .. " #" .. quest .. " at offset " .. offset .. " after #3505")
        return nextStep
      end
      checkTome(expect(1, "accept", 91497))
      expect(2, "do", 91497)
      expect(3, "turnin", 91497)
      expect(4, "accept", 91500)
    end
  end
end
assert(found, "Missing Horde turn-in #3505")
print("Azshara summoning tome handoff passed")
