-- Check the actual main-route steps, not the separate dungeon prerequisites.
local faction = arg[1]
assert(faction == "Alliance" or faction == "Horde")
function UnitFactionGroup() return faction end
local alliance = faction == "Alliance"
local path = "addon/ShengLeveling/Data/" .. (alliance and "RouteA" or "Route")
local ns = {}
assert(loadfile(path .. ".lua"))("ShengLeveling", ns)
local id, index, classId, classIndex
local classQuest, classSteps = alliance and 2359 or 92466, {}
for _, station in ipairs(ns.Route.stations) do
  for i, step in ipairs(station.steps) do
    if not step.ph and step.q == classQuest then
      local classes = step.when and step.when.class
      assert(classes and #classes == 1 and classes[1] == (alliance and "ROGUE" or "SHAMAN"),
             classQuest .. " class restriction")
      if step.t == "do" then classId, classIndex = station.id, i end
      classSteps[step.t] = step
      if alliance then
        local text = (step.desc or "") .. " " .. (step.hint or "")
        assert(not text:find("密封信件"), "2359 wrong item on " .. step.t)
        if step.t == "do" then
          assert(text:find("鑰匙") and text:find("日記"), "2359 requires key and journal")
        end
      end
    end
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
-- Mixed drop tables contain level 9999 variants. Keep the names, average known levels only.
local temple = ns.Route.quests[8422]
assert(temple.mob[1][1] == 51.5 and temple.mob[2][1] == 52 and temple.mob[3][1] == 51,
       "8422 invalid Temple drop levels")
assert(classSteps.accept and classSteps["do"] and classSteps.turnin, classQuest .. " missing class quest step")
if not alliance then
  local step, quest = classSteps["do"], ns.Route.quests[classQuest]
  assert(step.map == 2521 and math.abs(step.x - 47.14) < 0.02 and math.abs(step.y - 20.98) < 0.02,
         "92466 wrong farming location")
  assert(#quest.tgo == 1 and quest.tgo[1][1] == "奧拉凱斯皈依者", "92466 wrong primary target")
  assert(quest.mob[1][1] == 2.5, "92466 convert level range")
  assert(#quest.mob == 1 and quest.mob[1][2] == 1 and step.hint:find("奧基爾徽記"),
         "92466 requires one insignia")
end
for _, locale in ipairs({"enUS","esES","esMX","zhCN","koKR","frFR","ptBR","deDE","ruRU"}) do
  assert(loadfile(path .. "_" .. locale .. ".lua"))("ShengLeveling", ns)
  local route = ns.RouteL[locale]()
  local desc = route.stations[id].steps[index].desc
  local tip = route.stations[classId].steps[classIndex].desc
  assert(tip and tip ~= "" and tip ~= classSteps["do"].desc, classQuest .. " missing tip in " .. locale)
  if alliance then
    if locale == "ptBR" then assert(tip:find(route.quests[2359].drops[1], 1, true), "2359 journal name") end
  else
    local names = route.quests[92466].tgo[1]
    assert(#names == 1 and names[1] ~= "", "92466 localized target in " .. locale)
    if locale == "frFR" then assert(tip:find("chevalière d'Akir", 1, true), "92466 signet name") end
  end
  assert(desc and desc ~= "", "missing landmark in " .. locale)
end
print(faction .. " route landmark OK (10 locales)")
