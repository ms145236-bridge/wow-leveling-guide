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

-- 同一站後段：在棘齒城用爐石回阿斯特蘭納，再去達納蘇斯，最後才「飛 阿斯特蘭納」。
-- 更後面的「返回鐵爐堡」（2977）早就交過：爐石回到阿斯特蘭納時不能把後面那段飛、船先記成走過（12/12 實測）。
wipe(db.latch)
turnedQ[2977] = true
for _, q in ipairs({ 3914, 3941, 4492, 4491, 4244, 4245, 4284, 974, 4285, 4287, 4288, 4321, 4301, 4504, 4496, 4502 }) do turnedQ[q], active[q] = true, nil end
for _, q in ipairs({ 978, 4441, 5159, 3942 }) do active[q] = true end
ready[5159], ready[3942] = true, true
local function index(t, to, after)
  for i = after or 1, #state.steps do local s = state.steps[i].s; if s.t == t and s.to == to then return i end end
end
pos[1], pos[2], pos[3] = 1440, 36.9, 49.2
state = E.Locate(st)
local ast, boat = index("fly", "阿斯特蘭納"), index("boat", "米奈希爾港")
assert(ast and boat and boat > ast, "找不到後段的飛、船")
check(not state.done[ast] and not state.done[boat], "爐石在阿斯特蘭納：後段的飛、船都還沒過")
ready[4441] = true -- 在達納蘇斯裝好水
pos[1], pos[2], pos[3] = 1457, 35.4, 8.4
state = E.Locate(st)
check(not state.done[ast], "人在達納蘇斯：飛 阿斯特蘭納還沒過")
check(not state.done[boat], "人在達納蘇斯：船 米奈希爾港還沒過")
check(state.cur and state.cur <= ast, "人在達納蘇斯：不會先叫人去交淨化過的水")
-- 費伍德交完「淨化！」、剩順路的銀爪鐵心：下一步是回奧伯丁搭船，不能因為鐵爐堡那幾件早就交過就跳到索瑞森廢墟（12/12 實測）
for _, q in ipairs({ 5159, 4441, 3942, 4442 }) do turnedQ[q], active[q] = true, nil end
turnedQ[2964], active[4084], active[980] = true, true, true; db.boundK = "奧伯丁"
pos[1], pos[2], pos[3] = 1448, 51.3, 81.5
state = E.Locate(st)
local function cur() return state.cur and state.steps[state.cur].s or {} end
check(state.cur and state.cur > ast and state.cur < boat and cur().t == "travel", "費伍德交完淨化：目前是走回去搭船")
pos[1], pos[2], pos[3] = 1439, 36.7, 44.9
state = E.Locate(st)
check(state.cur == boat, "到奧伯丁：目前是船 米奈希爾港")
pos[1], pos[2], pos[3] = 1437, 5.0, 60.0
state = E.Locate(st)
check(cur().t == "fly" and cur().to == "鐵爐堡", "到米奈希爾港：目前是飛鐵爐堡")
-- 費伍德交完，人到鐵爐堡（自己改走別條路）：後段交通都算過，不拉回去
for _, q in ipairs({ 5159, 4441, 3942, 4442, 4084 }) do turnedQ[q], active[q] = true, nil end
pos[1], pos[2], pos[3] = 1455, 55.5, 47.8
state = E.Locate(st)
check(state.done[ast] and state.done[boat], "到了鐵爐堡：前面的飛、船算過了")

if fails > 0 then error(fails .. " failed") end
print("ungoro-fly-return: all passed")
