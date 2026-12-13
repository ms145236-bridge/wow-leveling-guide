-- A Crumpled Up Note starts with a drop in BRD, before there is a journal entry.
local instance, level, slots, bag, optional = 230, 59, 39, 0, true
local active, done = {}, {}
function UnitFactionGroup() return "Alliance" end
function UnitClass() return "Priest", "PRIEST" end
function UnitRace() return "Human", "Human", 1 end
function UnitXP() return 0 end
function UnitXPMax() return 10000 end
function UnitLevel() return level end
function IsInInstance() return instance ~= nil end
function GetInstanceInfo() return nil,nil,nil,nil,nil,nil,nil,instance end
function GetItemCount(item) return item == 11446 and bag or 0 end
function GetNumQuestLogEntries() return slots, slots end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local db = {skip={}, mark={}, notNow={}, dNo={}, latch={}, pin={}, carry={}, fpNodes={}}
local ns = {
  db=db, Macro={default={target="target"}}, gameZh=true, uiZh=true, L=setmetatable({}, {__index=function(_,k) return k end}),
  UI={Get=function(k) return k == "optional" and optional end},
  C={IsOnQuest=function(q) return active[q] end, IsReady=function(q) return active[q] end,
     IsTurnedIn=function(q) return done[q] end, Position=function() end,
     XPBuff=function() return false end, GreenRange=function() return 8 end,
     LogQuestIDs=function() return {} end, Objectives=function() end, ZoneTexts=function() end},
}
for _,file in ipairs({"Data/RouteA", "Engine", "Target"}) do
  assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling",ns)
end
local E = ns.E
E.Build()
local _, visits = E.DungeonByInstance(230)
local first, second = E.byId["05-d11"], E.byId["05-d12"]
local hunt, accept, turn
for _,step in ipairs(second.list) do
  local s = step.s
  if s.fq == 4264 and s.pick then hunt = step end
  if s.q == 4264 and s.t == "accept" then accept = step end
  if s.q == 4264 and s.t == "turnin" then turn = step end
end
assert(hunt and accept and turn and hunt.s.ph=="in" and hunt.s.starter and accept.s.manualAccept)
local function noteStep(row)
  return row and (row.s.fq == 4264 or row.s.q == 4264)
end
local function check(expected, why)
  local state = E.InstanceState(first, visits)
  local found
  for _, row in ipairs(state and state.steps or {}) do
    if noteStep(row) then
      assert(not found and (row.st == second or row.s == turn.s), why.." duplicate or wrong visit")
      found = row.s
    end
  end
  assert(found == (expected and expected.s), why.." instance")
  local nextRow = E.DungeonNext(second, true)
  local nextStep = nextRow and nextRow.step
  assert((noteStep(nextStep) and nextStep.s or nil) == found, why.." next")
  local located = E.Locate(second)
  local visible
  for i, row in ipairs(located.steps) do
    if noteStep(row) and not located.done[i] then
      assert(not visible, why.." duplicate in route")
      visible = row.s
    end
  end
  assert(visible == found, why.." locate")
end
for count=0,1 do
  bag, done[4242] = count, nil
  check(nil,"missing prerequisite")
  done[4242] = true
  for _,id in ipairs({0, 229}) do instance=id; check(nil,"wrong instance") end
  instance=nil; check(nil,"outside")
  instance=230
  level=49; check(nil,"low level"); level=59
  slots=40; check(nil,"log full"); slots=39
  optional=false; check(nil,"optional off"); optional=true
  db.skip[accept.key]=true; check(nil,"skipped quest"); db.skip[accept.key]=nil
  db.dNo[second.id]=true; check(nil,"skipped visit"); db.dNo[second.id]=nil
  if count == 0 then
    db.skip[hunt.key]=true; check(nil,"skipped hunt"); db.skip[hunt.key]=nil
  end
  level=50; check(count == 0 and hunt or accept, "at minimum level"); level=59
  check(count == 0 and hunt or accept, "ready")
  local state=assert(E.InstanceState(second))
  assert(state.steps[state.cur].s == (count == 0 and hunt.s or accept.s))
  local targets=ns.T.Targets(state)
  if count == 0 then
    assert(#targets == #hunt.s.starterMobs and targets[1] == "鐵怒獄卒")
  else
    assert(#targets == 0,"item is not an NPC")
  end
end
bag, active[4264] = 0, true
check(turn,"note consumed")
active[4264], done[4264] = nil, true
check(nil,"turned in")
local function reset()
  wipe(active); wipe(done); bag, level, instance, slots, optional = 0,59,230,39,true
end
reset()
done[4242], done[4361] = true, true
for _,q in ipairs({4362,4126,4136,7848}) do active[q] = true end
local wasReady = ns.C.IsReady
ns.C.IsReady = function() return false end
local order = E.InstanceState(first, visits).steps
ns.C.IsReady = wasReady
for i,q in ipairs({4264,4126,4136,7848,4362}) do
  local s = order[i].s
  assert((s.q or s.fq)==q, "BRD journal order at "..i.." expected "..q.." got "..(s.q or s.fq))
end
reset()
instance=nil
ns.C.Position=function() return 1427,34.8,85.3 end
for _,step in ipairs(first.list) do
  local q=step.s.q
  if q and q~=4242 and q~=4361 then done[q]=true end
end
active[4242],active[4361]=true,true
local function outside(q)
  local loc = E.Locate(first)
  local nextQ = loc.cur and loc.steps[loc.cur].s.q
  assert(nextQ==q,"tracker handoff expected "..q.." got "..tostring(nextQ))
  local row = E.DungeonNext(first,false)
  assert(row and row.kind=="post" and row.step.s.q==q,"next handoff "..q)
end
outside(4242)
active[4242],done[4242]=nil,true
outside(4361)
reset()
for _,q in ipairs({4136,4362,4242,4264,4282,4322,4126,7848,4361}) do done[q]=true end
assert(not E.DungeonDone(second),"princess still has a follow-up")
assert(E.DungeonNext(second,true).step.s.q==4363,"take the princess's reply")
active[4363],instance=true,nil
assert(E.DungeonNext(second,false).step.s.q==4363,"deliver the princess's reply")
active[4363],done[4363]=nil,true
assert(E.DungeonDone(second))
print("BRD note: second visit, item hunt, manual acceptance, and handoff passed")
