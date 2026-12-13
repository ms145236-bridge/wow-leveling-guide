-- Exercise both the authored Alliance BRD route and the actual pickup checklist.
local level, active, ready, done, pos=59,{},{},{},{}
function UnitFactionGroup() return "Alliance" end
function UnitRace() return "Human","Human",1 end
function UnitClass() return "Priest","PRIEST" end
function UnitLevel() return level end
function GetItemCount() return 0 end
function IsInGroup() return true end
function wipe(t) for k in pairs(t) do t[k]=nil end end
local ns={
  db={skip={},mark={},notNow={},dNo={},latch={},pin={},carry={},fpNodes={}},
  UI={Get=function(k) return k=="optional" or k=="dPre" end},
  C={IsOnQuest=function(q) return active[q] end, IsReady=function(q) return ready[q] end,
     IsTurnedIn=function(q) return done[q] end, Position=function() return unpack(pos) end,
     LogQuestIDs=function() return {} end, Objectives=function() end, ZoneTexts=function() end},
  L=setmetatable({}, {__index=function(_,k) return k end}), msg=function() end,
}
for _,file in ipairs({"Data/RouteA.lua","Engine.lua"}) do
  assert(loadfile("addon/ShengLeveling/"..file))("ShengLeveling",ns)
end
local E=ns.E
E.Build()
local first,second=E.byId["05-d11"],E.byId["05-d12"]
assert(first.after=="04-54" and first.pickAt=="04-52" and second.after=="04-59","BRD anchors")
local function sequence(st,ph,...)
  local i=0
  for _,action in ipairs({...}) do
    local t,q=action:match("^(%a+)(%d+)$")
    repeat
      i=i+1
      local step=assert(st.list[i],st.id.." missing or out of order: "..action)
      local s=step.s
    until s.t==t and s.q==tonumber(q) and (not ph or s.ph==ph)
  end
end
sequence(E.byId["04-52"],nil,"accept3701")
sequence(E.byId["04-54"],nil,"do3701","turnin3701")
sequence(E.byId["04-54"],nil,"accept4186","turnin4186","accept4223","turnin4223","accept4224","do4224","turnin4224")
sequence(E.byId["04-63"],nil,"accept4241","turnin4241","accept4242","turnin4242","accept4264","turnin4264",
  "accept4282","do4282","turnin4282","accept4322","do4322","turnin4322")

local function targets(st,required,excluded)
  local actual={}
  for _,row in ipairs(E.DungeonTargets(st)) do actual[row.q]=true end
  for _,q in ipairs(required) do assert(actual[q],st.id.." missing carry-in "..q) end
  for _,q in ipairs(excluded) do assert(not actual[q],st.id.." wrong visit "..q) end
end
sequence(E.byId["04-54"],nil,"accept4185","do4185","turnin4185")
for _,step in ipairs(first.list) do
  local s=step.s
  if s.q==4182 and s.t=="do" then assert(s.map==1428,"Dragonkin Menace is in Burning Steppes") end
end
ns.C.Bind=function() return "" end
for _,step in ipairs(E.Locate(E.byId["04-54"]).steps) do
  assert(step.s.q~=3801 and step.s.q~=3802,"do not require ghost pickups during outdoor leveling")
end
local prison,throne={3802,4286,4123,4024,4341,4241,4263},{4362,4126,4136,7848}
targets(first,prison,throne)
targets(second,throne,prison)
sequence(first,"pre","accept3801","turnin3801","accept3802")
sequence(first,"pre","accept3701","do3701","turnin3701","accept4341")
sequence(first,"pre","accept4022","turnin4022","accept4024")
sequence(first,"pre","accept4186","turnin4186","accept4223","turnin4223","accept4224","do4224","turnin4224","accept4241")
sequence(first,"pre","accept4262","turnin4262","accept4263")
sequence(first,"in","turnin4341","accept4342","do4342","turnin4342","accept4361")
sequence(first,"in","turnin4241","accept4242")
sequence(first,"post","turnin4242")
sequence(first,"post","turnin4361")
sequence(second,"in","turnin4362","accept4363")
sequence(second,"in","accept4264","turnin4264","accept4282","do4282","turnin4282","accept4322","do4322")
sequence(second,"post","turnin4322")
sequence(second,"post","turnin4363")

local function pickup(st,q)
  for _,row in ipairs(E.DungeonIntake(st)) do
    local s=row.step.s
    if s.t=="accept" and s.q==q then return row end
  end
  error(st.id.." missing pickup "..q)
end
local function gated(st,prev,q)
  local s=pickup(st,q).step.s
  pos={s.map,s.x,s.y}
  active[prev],ready[prev]=true,true
  local before=pickup(st,q)
  assert(before.locked and before.need==prev,"must hand in "..prev.." before "..q)
  active[prev],ready[prev],done[prev]=nil,nil,true
  local after=pickup(st,q)
  assert(not after.done and not after.skipped and not after.locked,"still blocked "..q)
end
gated(first,3701,4341)
gated(first,4224,4241)
gated(first,4262,4263)
gated(second,4361,4362)
level=54
local low=pickup(second,7848)
assert(low.locked and low.low==55)
level=55
assert(not pickup(second,7848).locked)
print("Alliance BRD: main route, two distinct visits and gated pickups passed")
