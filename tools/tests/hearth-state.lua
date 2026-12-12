-- Verify the active step, not just the transport label.
local bind, zone, cooldown, recall = "塔倫米爾", "塔倫米爾", 0, false
local active, turnedQ, pos = {}, {}, { 1424,62.78,19.03 }
function UnitFactionGroup() return "Horde" end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitRace() return "Orc", "Orc", 2 end
function UnitLevel() return 30 end
function UnitXPMax() return 20000 end
function UnitXP() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local db = { skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, drop={}, fpNodes={}, start="Orc", station="03-15" }
local ns = { gameZh=true,uiZh=true,C={}, db=db, L={} }
ns.UI = { Get=function(k) return false end } -- 帶副本前置（預設開）
ns.C.IsOnQuest = function(q) return active[q] end
ns.C.IsReady = function(q) return active[q] or false end -- 日誌裡的都做完了，只差交
ns.C.IsTurnedIn = function(q) return turnedQ[q] or false end
ns.C.XPBuff = function() return false end
ns.C.Position = function() return pos[1], pos[2], pos[3] end
ns.C.ZoneTexts = function() return zone end
ns.C.Bind = function() return bind end
ns.C.LogQuestIDs = function() local out = {} for q in pairs(active) do out[#out + 1] = q end return out end
ns.C.Objectives = function() end
ns.C.GreenRange = function() return 8 end
for _, file in ipairs({ "Data/Route.lua", "Engine.lua" }) do
  assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
end
ns.C.HearthLeft=function() return cooldown end
ns.C.RecallReady=function() return recall end
local E = ns.E
E.Build()

local function current(id)
  db.station=id
  local state=E.Locate(assert(E.byId[id]))
  return state.cur and state.steps[state.cur].s
end
assert(E.FlightMaster(1424,62.78,19.03).map==1424,"local flight master before first taxi scan")
db.fpNodes["塔倫米爾"]=true
local s=current("03-15")
assert(s and s.map~=1458 and s.t~="hearth" and s.t~="fly","already at Tarren Mill")
active[513]=true
wipe(db.latch)
local visit=current("03-15")
assert(visit and visit.q==513 and visit.map==1458,"unclaimed Undercity delivery")
active[513]=nil
pos,zone={1420,60.74,58.87},"布瑞爾"
wipe(db.latch)
assert(current("03-15").t=="hearth","rejoining at Brill")
cooldown=35
assert(current("03-15").way=="fly","short cooldown still requires alternative")
recall=true
assert(current("03-15").way=="recall","independent astral recall")
recall=false
bind="幽暗城"
cooldown=0
assert(current("03-15").way=="fly","wrong bind")
bind=nil
assert(current("03-15").way=="fly","unknown bind")
db.fpNodes["塔倫米爾"]=nil
assert(type(current("03-15").way)=="number","undiscovered destination")
bind="十字路口"
pos,zone={1421,43.4,40.86},"瑟伯切爾"
db.fpNodes["十字路口"]=true
wipe(db.latch)
local st=E.byId["02-9"]
for _,row in ipairs(st.list) do
  if row.s.t=="hearth" and row.s.bind==bind then break end
  if row.s.q==530 and row.s.t=="turnin" then break end
  if row.s.t=="fly" and row.s.to=="幽暗城" and row.s.when then break end
  db.mark[row.key]=true
end
local function back() return current("02-9") end
s=back()
assert(s.t=="hearth" and not s.way and not s.x,"return directly from Silverpine")
cooldown=1800
s=back()
assert(s.way and s.map==1420 and s.x==60.74,"zeppelin on cooldown")
bind="幽暗城"
cooldown=0
assert(back().map==1420,"zeppelin with other bind")
pos,zone={1411,51,13},"杜洛塔"
assert(back().way=="fly","transfer after arriving in Kalimdor")
db.fpNodes["十字路口"]=nil
assert(back().map==1413 and back().x,"walk if destination unknown")
pos,zone={1413,51.98,29.94},"十字路口"
assert(not back() or back().t~="hearth","walking to the destination")
wipe(db.latch)
pos,zone={1421,43.4,40.86},"瑟伯切爾"
db.fpNodes["幽暗城"]=true
active[530]=true
assert(back().to=="幽暗城","deliver before returning")
assert(not E.AtNode("十字路口",1413,62,37),"Ratchet is not Crossroads")
assert(not E.AtNode("十字路口",1420,51.5,30.3),"same coordinates on another map")
assert(E.AtNode("十字路口",1413,51.5,30.3),"walking to the flight master")
assert(E.HearthBound({bind="鷹巢山"})==false)
bind="蠻錘城堡"
assert(E.HearthBound({bind="鷹巢山"})==true)
local q=assert(ns.Route.quests[530])
assert(E.QuestXP(530,q.lvl+8)==q.xp*0.5,"Forever overlevel floor")
print("hearth-state: ok")
