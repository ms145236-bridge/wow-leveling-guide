-- From the repository root: lua5.1 tools/tests/ungoro-fly-return.lua
-- 聯盟安戈洛第二次（04-52）：第一次來時已交 4243、接了 4244。人在加基森還沒飛，
-- 後面「交 4243」打過勾不能把「飛 馬紹爾營地」當成飛過（12/12 實測：常被跳過）。
-- 真的到了安戈洛才算過；過了之後回加基森交任務，也不再回頭要人飛。
local active, ready, turnedQ, pos = {}, {}, {}, { 1446, 51.5, 28.0 }
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Priest", "PRIEST" end
function UnitRace() return "Human", "Human", 1 end
function UnitLevel() return 52 end
function UnitXPMax() return 20000 end
function UnitXP() return 0 end
function GetItemCount() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local db = { skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, drop={}, fpNodes={}, start="Human", station="04-52" }
local ns = { C={}, db=db, L={} }
ns.UI = { Get=function(k) return k == "dPre" or k == "optional" end }
ns.C.IsOnQuest = function(q) return active[q] end
ns.C.IsReady = function(q) return ready[q] or false end
ns.C.IsTurnedIn = function(q) return turnedQ[q] or false end
ns.C.XPBuff = function() return false end
ns.C.Position = function() return pos[1], pos[2], pos[3] end
ns.C.ZoneTexts = function() end
ns.C.Bind = function() end
ns.C.LogQuestIDs = function() local out = {} for q in pairs(active) do out[#out + 1] = q end return out end
ns.C.Objectives = function() end
ns.C.GreenRange = function() return 8 end
for _, file in ipairs({ "Data/RouteA.lua", "Engine.lua" }) do
  assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
end
local E = ns.E
E.Build()
local st = assert(E.byId["04-52"])
for _, n in ipairs({ "加基森", "馬紹爾營地", "棘齒城" }) do db.fpNodes[n] = true end
for _, q in ipairs({ 3912, 3913, 4243 }) do turnedQ[q] = true end
for _, q in ipairs({ 3914, 4244, 4504, 4502, 4496 }) do active[q] = true end
ready[3914], ready[4244] = true, true

local fails = 0
local function check(cond, what)
  if not cond then fails = fails + 1; print("FAIL " .. what) else print("ok   " .. what) end
end

local state = E.Locate(st)
local fly
for i, step in ipairs(state.steps) do if step.s.t == "fly" and step.s.to == "馬紹爾營地" then fly = i; break end end
assert(fly, "找不到飛 馬紹爾營地")
local turnin4243
for i, step in ipairs(state.steps) do if step.s.t == "turnin" and step.s.q == 4243 then turnin4243 = i end end
check(turnin4243 and turnin4243 > fly and state.done[turnin4243], "後面的交 4243 已打勾")
check(not state.done[fly], "人在加基森：飛 馬紹爾營地沒被帶過")
check(state.cur == fly, "人在加基森：目前是飛 馬紹爾營地")

-- 到了安戈洛（還沒走到林克旁邊）：照舊被後面的進度帶過
pos[1], pos[2], pos[3] = 1449, 60.0, 40.0
state = E.Locate(st)
check(state.done[fly], "到了安戈洛：飛這步算過了")

-- 回加基森交瀝青：不再回頭要人飛
pos[1], pos[2], pos[3] = 1446, 51.5, 28.0
state = E.Locate(st)
check(state.done[fly] and state.cur ~= fly, "回加基森：飛這步維持已過")

if fails > 0 then error(fails .. " failed") end
print("ungoro-fly-return: all passed")
