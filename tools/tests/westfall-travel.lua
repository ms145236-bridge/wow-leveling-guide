-- From the repository root: lua5.1 tools/tests/westfall-travel.lua
-- 站尾回出發地交過的任務，不代表已出發。途中不適用的職業或選做步驟也不能改變出發地。
local horde, pos, turned = false, {1453, 66, 71}, {[97914]=true}
function UnitFactionGroup() return horde and "Horde" or "Alliance" end
function UnitRace() if horde then return "Orc", "Orc", 2 end return "Human", "Human", 1 end
function UnitClass() if horde then return "Warrior", "WARRIOR" end return "Priest", "PRIEST" end
function UnitLevel() return horde and 53 or 14 end
function UnitXPMax() return 20000 end
function UnitXP() return 0 end
function GetItemCount() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end

local active = {}
local function newDB()
  return {skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, drop={}, fpNodes={},
          start=UnitRace(), station=horde and "04-42" or "02-11"}
end

local function loadEngine(db)
  local ns = {C={}, db=db, L={}, UI={Get=function() return false end}}
  ns.C.IsOnQuest = function(q) return active[q] or false end
  ns.C.IsReady = function() return false end
  ns.C.IsTurnedIn = function(q) return turned[q] or false end
  ns.C.XPBuff = function() return false end
  ns.C.Position = function() return unpack(pos) end
  ns.C.ZoneTexts = function() end
  ns.C.Bind = function() end
  ns.C.LogQuestIDs = function() return {} end
  ns.C.Objectives = function() end
  ns.C.GreenRange = function() return 8 end
  for _, file in ipairs({horde and "Data/Route.lua" or "Data/RouteA.lua", "Engine.lua"}) do
    assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
  end
  ns.E.Build()
  local st = assert(ns.E.byId[db.station])
  return function()
    local state = ns.E.Locate(st)
    for i, step in ipairs(state.steps) do
      local s = step.s
      if (s.t == "travel" and s.text and s.text:find("出暴風城", 1, true)) or (s.t == "fly" and s.to == "烈焰峰") then
        assert(not state.na[i] or db.skip[step.key], "交通不應被隱藏")
        return state, i, step.key
      end
    end
    error("找不到 " .. st.id .. " 的出發步驟")
  end, st
end

local failures = 0
local function check(ok, label)
  if not ok then failures = failures + 1; print("FAIL " .. label) end
end

-- 第一刷可能只有 passed，第二刷讀回 latch 才會在清單打勾。兩次都不能略過。
local function atOrigin(db, locate, label, expected)
  local key
  for n = 1, 2 do
    local state, i, k = locate()
    key = k
    local cur = state.steps[state.cur]
    local ok = not state.done[i] and not state.passed[i] and not state.autoDone[i] and not db.latch[k]
    check(ok and cur and cur.key == (expected or k),
      ("%s 第 %d 刷 cur=%s done=%s passed=%s auto=%s latch=%s"):format(label, n,
        tostring(cur and cur.key), tostring(state.done[i]), tostring(state.passed[i]),
        tostring(state.autoDone[i]), tostring(db.latch[k])))
  end
  return key
end

local db = newDB()
local locate, st = loadEngine(db)
local fp = st.list[1]
assert(fp.s.t == "fp" and fp.s.node == "暴風城")
local key = atOrigin(db, locate, "暴風城未開點", fp.key)

-- 舊版自動誤勾與玩家手動勾選分別載入，避免沿用上次引擎的暫存。
db = newDB()
db.latch[key] = true
atOrigin(db, loadEngine(db), "舊存檔自動誤勾", fp.key)
db = newDB()
db.mark[key] = true
locate = loadEngine(db)
for n = 1, 2 do
  local state, i = locate()
  check(state.done[i] and db.mark[key] and not state.passed[i], "保留手動完成 " .. n)
end

db = newDB()
db.skip[key], db.latch[key] = true, true
local skipState = loadEngine(db)
local skipped, si = skipState()
check(skipped.na[si] and db.skip[key] and db.latch[key], "保留手動略過及原進度")

db = newDB()
db.latch[key], turned[97914] = true, nil
local previous, at = loadEngine(db)()
check(previous.done[at] and db.latch[key], "沒有回城交件證據不重設舊交通")
turned[97914] = true

-- 首次升級前可能早已接過回城段任務，或越過第一個接任點後另接目的地任務。
db = newDB()
db.latch[key], active[353], turned[97914] = true, true, nil
atOrigin(db, loadEngine(db), "只有回城段已接的任務", fp.key)
active[353], turned[97914] = nil, true
db = newDB()
db.latch[key], active[64] = true, true
previous, at = loadEngine(db)()
check(previous.done[at] and db.latch[key], "首次升級已有西部荒野任務 #64")
active[64], active[184] = nil, true
db = newDB()
db.latch[key] = true
atOrigin(db, loadEngine(db), "地契可從背包接，仍未出發", fp.key)
active[184] = nil

-- 暴風城的牧師職業任務也交了，下一步才是出城。
db = newDB()
db.fpNodes["暴風城"], turned[94773] = true, true
locate = loadEngine(db)
atOrigin(db, locate, "暴風城已開點")
pos = {1429, 24.23, 74.45}
local state, i = locate()
check(state.done[i] and state.autoDone[i] and db.latch[key] and state.steps[state.cur].key == "a:109",
      "抵達瑞尼爾副隊長後才完成交通並接 #109")
pos = {1436, 60, 19.4} -- 離開判定半徑再重載，不能靠再次抵達通過測試
state, i = loadEngine(db)()
check(state.done[i] and state.autoDone[i] and db.latch[key] and state.cur > i, "重載保留實際抵達紀錄")

pos = {1453, 66, 71}
state, i = loadEngine(db)()
check(state.done[i] and db.latch[key], "真正抵達後回出發地不再重設")
db = newDB()
db.latch[key], turned[109] = true, true
state, i = loadEngine(db)()
check(state.done[i] and db.latch[key], "已交 #109 不重設")

-- 部落關閉選做 #3906，仍在卡加斯、已交鼻環，尚未出發去烈焰峰。
horde, pos, turned = true, {1418, 3.02, 47.81}, {[3821]=true, [3822]=true}
db = newDB()
local fly = atOrigin(db, loadEngine(db), "卡加斯前往烈焰峰", "a:4061")
db = newDB()
db.latch[fly] = true
atOrigin(db, loadEngine(db), "卡加斯舊存檔", "a:4061")
db = newDB()
db.latch[fly], active[4726] = true, true
previous, at = loadEngine(db)()
check(previous.done[at] and db.latch[fly], "首次升級已有烈焰峰任務 #4726")
active[4726], turned[4324] = nil, true
db = newDB()
db.latch[fly] = true
previous, at = loadEngine(db)()
check(previous.done[at] and db.latch[fly], "首次升級已有烈焰峰交件 #4324")
assert(failures == 0, failures .. " failures")
print("westfall-travel: all ok")
