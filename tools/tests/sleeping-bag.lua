-- Exercise the manual Sleeping Bag station against the generated faction route.
local side = arg[1]
assert(side == "Alliance" or side == "Horde")
local alliance = side == "Alliance"
local start = alliance and "Human" or "Orc"
local first, second = alliance and 1436 or 1413, alliance and 1413 or 1436
local anchor
local active, turned, map, x, y, level = nil, {}, first, 50, 50, 14
function UnitFactionGroup() return side end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitRace() return start, start, alliance and 1 or 2 end
function UnitLevel() return level end
function UnitXPMax() return 20000 end
function UnitXP() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end
local db = { skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, drop={}, fpNodes={}, start=start }
local C = {}
function C.IsOnQuest(q) return q ~= nil and (q == active or q == anchor) end
function C.IsReady(q) return C.IsOnQuest(q) end
function C.IsTurnedIn(q) return turned[q] or false end
function C.LogQuestIDs() return { active } end
function C.Position() return map, x, y end
function C.Bind() return "" end
function C.ZoneTexts() return "" end
function C.Objectives() end
function C.GreenRange() return 8 end
function C.XPBuff() return false end
function C.HearthLeft() return 0 end
function C.RecallReady() return false end
local ns = { gameZh=true, uiZh=true, db=db, C=C, L=setmetatable({}, {__index=function(_,key) return key end}) }
local function loadAddon(file)
  assert(loadfile("addon/ShengLeveling/" .. file .. ".lua"))("ShengLeveling", ns)
end
loadAddon(alliance and "Data/RouteA" or "Data/Route")
loadAddon("Engine")
loadAddon("UI")
ns.UI.Get = function() return false end
local E = ns.E
E.Build()
local st = assert(E.byId["02-99"], "missing manual Sleeping Bag station")
assert(st.name == "睡袋任務" and not st.index and not st.dungeon)
for _, main in ipairs(E.stations) do
  assert(main ~= st and E.Next(main) ~= st, "leveling diverted at " .. main.id)
end
assert(not E.Next(st), "manual station must not advance into leveling")
-- The route tab alone inserts the trip between the two leveling maps.
local rows, n = {}, 0
ns.UI.AddRouteStations(rows)
local previous, following = alliance and "02-15" or "02-10", alliance and "02-16" or "02-11"
for i, row in ipairs(rows) do
  if row.st == st then
    n = n + 1
    assert(rows[i-1].st.id == previous and rows[i+1].st.id == following)
    assert(E.Next(rows[i-1].st) == rows[i+1].st, "manual trip became mandatory")
  end
end
assert(n == 1, "expected a single Sleeping Bag entry")

-- Each row is {quest, pickup map, hand-in map}. Only the first leg reverses.
local chain = {
  {alliance and 79008 or 79007, first, second},
  {79192, second, 1442},
  {79980, 1442, 1442},
  {79974, 1442, 1432},
  {79975, 1432, 1417},
  {79976, 1417, 1417},
}
local function checkTitle(s, label)
  assert(ns.UI.StepTitle(s) == E.QName(s.q) .. " |cffd9b25f" .. label .. "|r", "title " .. s.q)
end
local n, verb, firstPickup = 1, "accept"
for _, row in ipairs(st.list) do
  local s = row.s
  if s.q and s.q ~= 80001 then
    local leg = chain[n]
    assert(leg and s.q == leg[1], "unexpected quest " .. s.q)
    firstPickup = firstPickup or s
    checkTitle(s, "睡袋任務")
    if s.t == "do" then
      assert(verb == "turnin", "objective before pickup " .. s.q)
    else
      assert(s.t == verb, "expected " .. verb .. " " .. s.q)
      assert(s.map == leg[verb == "accept" and 2 or 3], "map for " .. verb .. " " .. s.q)
      if verb == "accept" then verb = "turnin" else n, verb = n + 1, "accept" end
    end
  end
end
assert(n == #chain + 1, "missing pickup or hand-in")
local other = {t="accept", q=alliance and 386 or 1102}
assert(ns.UI.StepTitle(other) == E.Title(other), "unrelated quest tagged")

-- The chain must finish with optional quests off and #80001 never accepted.
-- Walk the two approaches in order. Journal events alone advance the quest steps.
local travel = {
  [79192] = {1442,50.90,52.30,1442,40.75,52.57},
  [79975] = {1424,87.30,49.60,1417,22.48,24.14},
}
local function expect(action, q)
  local state = E.Locate(st)
  while state.cur do
    local row = state.steps[state.cur]
    local s = row.s
    if s.q then
      assert(s.q == q and s.t == action, ("expected %s %s, got %s %s"):format(
        tostring(action), tostring(q), s.t, s.q))
      map = s.map
      return
    end
    local path = assert(travel[q], "unexpected blocking step " .. row.key)
    assert(s.t == "travel" and active == q and s.map == path[1] and s.x == path[2] and s.y == path[3])
    if q == 79975 then
      -- 從濕地北上會先經阿拉希。還沒到牆，不能因為已進交件地圖就跳過車架。
      map, x, y = 1417, 45, 85
      state = E.Locate(st)
      assert(state.steps[state.cur].key == row.key and not s.via, "cart skipped in Arathi")
    end
    map, x, y = path[1], path[2], path[3]
    state = E.Locate(st)
    if q == 79192 then
      assert(state.steps[state.cur].key == row.key and E.ViaWalked(row) == 1, "early completion " .. row.key)
      local target = E.ViaTarget(row)
      assert(target[1] == path[4] and target[2] == path[5] and target[3] == path[6], "wrong final target")
      map, x, y = path[4], path[5], path[6]
      state = E.Locate(st)
    end
    local dest = state.steps[state.cur].s
    assert(dest.q == q and dest.t == "turnin" and dest.map == path[4] and dest.x == path[5] and dest.y == path[6], "wrong turn-in after approach")
    travel[q] = nil
  end
  assert(not q, "stopped before " .. tostring(q))
end
local main = assert(E.Current())
assert(main.index)
E.Select(st)
assert(E.Current() == st)
level = 13
local low = E.Locate(st)
assert(not low.cur and low.lowLv[1] == 14, "first pickup requires level 14")
level = 14
expect("accept", chain[1][1])
assert(st.lv[1] == 20 and st.lv[2] == 30, "recommended range")
-- An existing character may have picked up the paper before the route changed.
level, active = 14, chain[1][1]
expect("turnin", active)
assert(not E.Locate(st).low[1], "old pickup still shown as level locked")
level, active = 31, nil
assert(not E.Suggest(st), "do not redirect older players from a selected side route")
level = 20
for _, leg in ipairs(chain) do
  local q = leg[1]
  expect("accept", q)
  active = q
  E.Select(main)
  assert(E.Current() == main and E.PickStation() ~= st, "active quest diverted leveling " .. q)
  E.Select(st)
  expect("turnin", q)
  active, turned[q] = nil, true
end
expect(nil, nil)
assert(not next(travel), "skipped an approach")

-- Shared pickups are offered during the local leveling errand even with optional off.
-- Main routes must never import the opposite continent hand-in.
turned = {}
wipe(db.latch)
map, x, y = first, 45, 45
local function inline(id, after, quest, expected)
  local where = assert(E.byId[id])
  E.Select(where)
  active = quest
  local state = E.Locate(where)
  local got, at = {}, nil
  for i,row in ipairs(state.steps) do
    if row.key == after then at = i end
    if row.sleepingBag and not state.na[i] and not state.done[i] then
      assert(at and i > at, id .. " wrong anchor")
      got[#got+1] = row.s.t == "travel" and "travel" or row.key
    end
  end
  assert(table.concat(got,",") == expected, id .. " got " .. table.concat(got,",") .. " expected " .. expected)
end
level = alliance and 14 or 20
local origin = alliance and "02-11" or "02-10"
anchor = alliance and 9 or 98093
local after = "d:" .. anchor
local firstKey = "a:" .. chain[1][1]
inline(origin,after,nil,firstKey)
local farm = E.byId[origin]
local visit = E.Locate(farm)
local offer
for i, row in ipairs(visit.steps) do
  if row.key == firstKey then offer = i; break end
  db.mark[row.key] = true
end
visit = E.Locate(farm)
assert(offer and visit.cur and visit.cur > offer and not visit.na[offer], "paper blocked leveling")
ns.UI.Get = function(k) return k == "optional" end
assert(E.Locate(farm).cur == offer, "optional route missed the paper")
ns.UI.Get = function() return false end
E.PinIndex(visit, offer)
visit = E.Locate(farm)
assert(visit.cur == offer, "cannot select paper from the main route")
active = chain[1][1]
visit = E.Locate(farm)
assert(visit.cur and not visit.steps[visit.cur].sleepingBag and not db.pin[farm.id], "did not resume after pickup")
active = nil
wipe(db.mark)
level = 13
inline(origin,after,nil,"")
level = 14
inline(origin,after,nil,firstKey)
level = 30
inline(origin,after,nil,firstKey)
if alliance then
  anchor = 142
  inline("02-14","a:92747",nil,"")
  anchor = 9
end
level = 20
E.ToggleSkip(firstKey)
inline(origin,after,nil,"")
E.ToggleSkip(firstKey)
inline(origin,after,nil,firstKey)
inline(origin,after,chain[1][1],"")
anchor = nil
inline(origin,nil,nil,"")
level = 36
local stone = alliance and "02-20" or "02-11"
local pass = alliance and "t:1085" or "a:6421"
inline(stone,pass,nil,"")
turned[chain[1][1]] = true
inline(stone,pass,79192,"travel,t:79192")
turned[79192] = true
inline(stone,pass,nil,"a:79980")
inline(stone,pass,79980,"t:79980")
turned[79980] = true
inline(stone,pass,nil,"a:79974")
inline(stone,pass,79974,"")
if alliance then inline("02-12","a:250",79974,"t:79974") end
turned[79974] = true
if alliance then inline("02-12","a:250",nil,"a:79975") end
local approach = alliance and "03-30" or "02-12"
local fort = alliance and "d:681" or "d:1066"
inline(approach,fort,79975,"travel,t:79975")
-- A previous Arathi visit is not evidence that we climbed the cart.
local arathi, past = alliance and "03-30" or "03-16", alliance and 681 or 671
turned[past], map, x, y = true, 1417, 45, 45
local route = assert(E.byId[arathi])
E.Select(route)
local function cart()
  local state = E.Locate(route)
  for i,row in ipairs(state.steps) do
    if row.sleepingBag and row.s.t == "travel" then
      assert(not state.done[i] and not state.passed[i] and not db.latch[row.key], "climb inferred from earlier hand-in")
      return state, i
    end
  end
  error("missing cart")
end
local pending, ci = cart()
for i=1,ci-1 do db.mark[pending.steps[i].key] = true end
pending, ci = cart()
assert(pending.cur == ci, "travel hidden as missed")
map, x, y = 1424, 87.30, 49.60
pending = E.Locate(route)
assert(pending.steps[pending.cur].key == "t:79975", "not guiding to the bag")
wipe(db.mark)

turned[79975] = true
inline(approach,fort,nil,"a:79976")
inline(approach,fort,79976,"t:79976")
turned[79976] = true
inline(approach,fort,nil,"")

-- Check every shipped UI translation and exercise the actual title formatter.
for _, loc in ipairs({"enUS","deDE","esES","esMX","frFR","koKR","ptBR","ruRU","zhCN"}) do
  loadAddon("Locales/" .. loc)
  local label = assert(ns.Locales[loc]["睡袋任務"], loc .. " missing label")
  assert(label ~= "" and ns.Locales[loc]["續解請選「路線」→「睡袋任務」"]:find(label,1,true), loc)
  ns.L["睡袋任務"] = label
  checkTitle(firstPickup, label)
end
print("Sleeping Bag " .. side .. " ok")
