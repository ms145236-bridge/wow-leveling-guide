-- Run from the repository root: lua5.1 tools/tests/dec18-hotfix.lua
local missing = {}
local function requireWords(label, text, ...)
  for _, word in ipairs({...}) do
    if not (text or ""):find(word, 1, true) then
      missing[#missing + 1] = label .. " missing " .. word
    end
  end
end

local function checkRoute(side, file, city, shards)
  function UnitFactionGroup() return side end
  local ns = {}
  assert(loadfile("addon/ShengLeveling/Data/" .. file .. ".lua"))("ShengLeveling", ns)

  -- Check every visit, including the Horde catch-up routes.
  local function each(verb, quest, minimum, check)
    local count = 0
    local label = side .. " " .. verb .. " #" .. quest
    for _, station in ipairs(ns.Route.stations) do
      for _, step in ipairs(station.steps) do
        if step.t == verb and step.q == quest then
          count = count + 1
          check(step, station, label .. " " .. station.id)
        end
      end
    end
    assert(count >= minimum, label .. " missing visit")
  end

  local function undeadPaladin(step, label)
    local when = step.when or {}
    assert(table.concat(when.class or {}, ",") == "PALADIN", label)
    assert(table.concat(when.race or {}, ",") == "Scourge", label)
  end

  each("turnin", 4490, side == "Horde" and 2 or 1, function(step, station, label)
    requireWords(label, step.desc, "學徒騎術", "免費", city)
  end)
  each("do", shards, 1, function(step, station, label)
    assert(station.dungeon and step.ph == "pre" and step.map == 1443, label)
    if side == "Alliance" then assert(step.outsideObjective, label) end
    local hint = step.hint or ""
    assert(hint:find("副本門外", 1, true) or hint:find("副本外", 1, true), label)
    assert(hint:find("%f[%d]10%f[%D]"), label)
    requireWords(label, step.desc, "隊友")
  end)
  if side == "Horde" then
    local ridingTip
    for _, station in ipairs(ns.Route.stations) do
      if station.id == "03-25" then
        for _, step in ipairs(station.steps) do
          if step.t == "travel" and (step.text or ""):find("已學騎術就從卡加斯", 1, true) then
            ridingTip = step.desc
          end
        end
      end
    end
    requireWords("Kargath after turn-in", ridingTip, "免費", "澤弗洛斯特", "丹妮莎", "本族")
    each("turnin", 94971, 2, function(step, station, label)
      undeadPaladin(step, label)
      requireWords(label, step.desc, "丹妮莎", "免費", "學徒騎術")
    end)
    each("do", 99187, 1, function(step, station, label)
      assert(station.dungeon and step.ph == "in" and step.opt, label)
      undeadPaladin(step, label)
      requireWords(label, step.desc, "同隊")
    end)
  else
    each("turnin", 1661, 1, function(step, station, label)
      requireWords(label, step.desc, "暴風城", "格雷森", "免費", "學徒騎術")
    end)
  end
end

checkRoute("Horde", "Route", "奧格瑪", 7068)
checkRoute("Alliance", "RouteA", "暴風城", 7070)
assert(#missing == 0, table.concat(missing, "\n"))
print("December 18 riding and dungeon quest hints passed")
