-- 部落日誌的路線外建議：副本、職業和節慶任務不應沿用戰場說明。
function UnitFactionGroup() return "Horde" end
function UnitRace() return "Orc", "Orc", 2 end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitLevel() return 60 end
function wipe(t) for k in pairs(t) do t[k] = nil end end

local failures = {}
for _, loc in ipairs({"zhTW", "enUS"}) do
  local ns = {
    uiLoc=loc, uiZh=loc=="zhTW", gameLoc="zhTW", gameZh=true, Pad=function(s) return s end,
    L=setmetatable({}, {__index=function(_, k) return k end}),
    C={AreaName=function() end, MapName=function() end, QuestLevel=function() end,
       IsOnQuest=function() return false end, IsTurnedIn=function() return false end},
    db={skip={}}, UI={Get=function() return false end},
  }
  local function loadAddon(file)
    assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling", ns)
  end
  loadAddon("Data/Route")
  if not ns.uiZh then
    loadAddon("Locales/enUS")
    loadAddon("Data/Route_enUS")
    ns.L = ns.Locales.enUS
  end
  loadAddon("Engine")
  ns.E.Localize()
  ns.E.Build()

  local function check(q, pvp)
    local restrictions = {
      [9250]={"限牧師／法師／術士／德魯伊", "Priest, Mage, Warlock, or Druid only"},
      [9251]={"限牧師／法師／術士／德魯伊", "Priest, Mage, Warlock, or Druid only"},
      [7583]={"限術士", "Warlock only"}, [7634]={"限獵人", "Hunter only"},
      [7509]={"限戰士／聖騎士", "Warrior or Paladin only"},
    }
    local where, verdict, why = ns.E.QuestNote(q)
    local text = (why or ""):lower()
    local battle = text:find("戰場") or text:find("battleground") or text:find("pvp")
    local ok = where == ns.L["不在路線上"] and text:find("%S")
    if pvp then
      ok = ok and verdict == "可放掉" and battle
    else
      ok = ok and verdict == "之後順路" and not battle
      if restrictions[q] then ok = ok and why:find(restrictions[q][ns.uiZh and 1 or 2], 1, true) end
      if q == 4734 or q == 4735 then
        if ns.uiZh then ok = ok and (text:find("黑石塔") or text:find("孵化間"))
        else ok = ok and (text:find("blackrock spire") or text:find("rookery")) end
      end
    end
    if not ok then
      failures[#failures+1] = ("%s #%d %s / %s / %s"):format(loc, q, tostring(where), tostring(verdict), tostring(why))
    end
  end
  for _, q in ipairs({4734,4735,4907,9250,9251,5127,7509,7583,7634,5721,6821,9178,8748,8868}) do check(q, false) end
  for _, q in ipairs({9422,9665,8368,8171,98887}) do check(q, true) end
end
assert(#failures == 0, table.concat(failures, "\n"))
print("OK: Horde off-route quest notes (zhTW/enUS)")
