-- Manual endgame route. Exercise actual generated data and active quest selection.
local side = arg[1]
local alliance = side=="Alliance"
local bind, zone, cooldown, recall = "塔倫米爾", "塔倫米爾", 0, false
local active, turnedQ, pos = {}, {}, { 1424,62.78,19.03 }
function UnitFactionGroup() return side end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitRace() if alliance then return "Human","Human",1 end return "Orc", "Orc", 2 end
function UnitLevel() return 60 end
function UnitXPMax() return 20000 end
function UnitXP() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local db = { skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, drop={}, fpNodes={}, start=alliance and "Human" or "Orc", station="03-15" }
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
for _, file in ipairs({ alliance and "Data/RouteA.lua" or "Data/Route.lua", "Engine.lua" }) do
  assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
end
ns.C.HearthLeft=function() return cooldown end
ns.C.RecallReady=function() return recall end
local E=ns.E
E.Build()
local st=assert(E.byId["04-63"], "missing Onyxia attunement")
if not alliance then
  assert(E.byId["04-61"].index and E.byId["04-62"].index,"keep both Hyjal leveling stations")
end
assert(not E.Next(E.stations[#E.stations]),"must not divert leveling into raids")
db.station=st.id
assert(E.Current()==st)
local accept,turn,work={},{},{}
for i,row in ipairs(st.list) do
  local s=row.s
  if s.t=="accept" then for _,id in ipairs(s.any or {s.q}) do accept[id]=i end
  elseif s.t=="turnin" then turn[s.q]=i
  elseif s.t=="do" then work[s.q]=i end
end
local ids=alliance and {4182,4183,4184,4185,4186,4223,4224,4241,4242,4264,4282,4322,6402,6403,99435,6501,6502}
 or {98325,4903,4941,4974,6566,6567,6568,6569,6570,6582,6583,6584,6585,6601,6602}
local keep = ns.Route.keep
assert(keep[16309] and not keep[16309].q,"Drakefire Amulet remains useful after completion")
assert(keep[16663].q==(alliance and 6502 or 6602),"faction-specific blood handoff")
assert(keep[alliance and 11446 or 12563].q==(alliance and 4264 or 4903),"item starters")
for _,q in ipairs(ids) do
  assert(not ns.Route.offroute[q],"obsolete off-route guidance "..q)
  assert(accept[q] and turn[q] and accept[q]<turn[q],q)
  if work[q] then assert(accept[q]<work[q] and work[q]<turn[q],q) end
end
local function nextQuest()
  local state=E.Locate(st)
  return state.cur and state.steps[state.cur].s.q
end
assert(nextQuest()==ids[1],"first quest")
for _, id in ipairs(ids) do
  if id~=99435 then
    local state=E.Locate(st)
    local step=state.cur and state.steps[state.cur].s
    if id==4264 then
      assert(step and step.pick and step.item==11446)
      function GetItemCount(item) return item==11446 and 1 or 0 end
      state=E.Locate(st)
      step=state.cur and state.steps[state.cur].s
    end
    assert(step and step.q==id and step.t=="accept","resume at "..id)
    turnedQ[id]=true
  end
end
wipe(turnedQ)
GetItemCount=nil
if alliance then
  for _,q in ipairs(ids) do if q==4264 then break end turnedQ[q]=true end
  local state = E.Locate(st)
  local pickup = state.steps[assert(state.cur)].s
  assert(pickup.pick and pickup.item==11446 and pickup.fq==4264,"obtain note after Abandoned Hope")
  function GetItemCount(id) return id==11446 and 1 or 0 end
  assert(nextQuest()==4264,"use the acquired note even with optional quests off")
  active[4264]=true
  GetItemCount=nil
  state=E.Locate(st)
  assert(state.steps[state.cur].s.t=="turnin" and nextQuest()==4264,"do not refarm a consumed note")
  active[4264]=nil
  assert(turn[4242]<accept[4264] and turn[4282]<accept[4322])
  for _,variant in ipairs({6403,99435}) do
    wipe(turnedQ)
    for _,q in ipairs(ids) do if q==6403 then break end turnedQ[q]=true end
    active[variant]=true
    assert(nextQuest()==variant,"active Windsor variant "..variant)
    active[variant]=nil;turnedQ[variant]=true
    assert(nextQuest()==6501,"either Windsor turn-in continues")
  end
else
  for q=6582,6584 do assert(accept[q]<work[6582] and turn[q]<accept[6585]) end
  assert(turn[6585]<accept[6601] and turn[6601]<accept[6602])
end
print("Onyxia "..side.." ok")
