-- Check the shipped steps and their save keys after the faction-specific route is built.
local faction
function UnitFactionGroup() return faction end
function UnitRace()
  if faction=="Alliance" then return "Human","Human",1 end
  return "Orc","Orc",2
end
function UnitClass() return "Warrior","WARRIOR" end
function UnitLevel() return 58 end
function wipe(t) for k in pairs(t) do t[k]=nil end end

local function build(side,first,second)
  faction=side
  local ns={db={}, C={IsOnQuest=function() return false end}}
  local route=side=="Alliance" and "Data/RouteA" or "Data/Route"
  for _,file in ipairs({route,"Engine"}) do
    assert(loadfile("addon/ShengLeveling/"..file..".lua"))("ShengLeveling",ns)
  end
  ns.E.Build()

  -- Index by action and quest ID so a duplicate with a ~2 suffix also fails.
  local steps={}
  for _,st in ipairs(ns.E.stations) do
    for i,row in ipairs(st.list) do
      local s=row.s
      if s.q then
        local key=s.t:sub(1,1)..":"..s.q
        steps[key]=steps[key] and {duplicate=true} or {st=st,i=i,row=row}
      end
    end
  end
  local function at(station,key)
    local tag=side.." "..station.." "..key
    local step=assert(steps[key],tag.." missing")
    assert(not step.duplicate,tag.." repeated")
    assert(step.st.id==station,tag.." found in "..step.st.id)
    assert(step.row.key==key and step.row.s.map==2482,tag.." changed key or map")
    return step.i
  end
  assert(ns.E.byId[first].index<ns.E.byId[second].index,side.." stations out of order")
  return function(key) return at(first,key) end, function(key) return at(second,key) end
end

local function crow(pos)
  local start=pos("t:93773")
  for n,key in ipairs({"a:96930","a:92171","t:96930","a:96931"}) do
    assert(pos(key)==start+n,faction.." detour before "..key)
  end
end

local south,north=build("Horde","04-61","04-62")
crow(south)
assert(north("a:96145")<north("t:96145") and north("t:96145")<north("t:92171"))
assert(north("t:92171")<north("a:92500") and north("a:92500")<north("d:92500"))

local west,summit=build("Alliance","04-58","04-60")
crow(west)
-- Delayed shrine XP and a lost crate can leave the player short of level 57.
assert(west("t:93617")<west("a:96674") and west("a:92591")<west("a:90702"))
assert(west("t:92009")<west("t:93773"))
assert(west("t:96550")<west("a:92591") and west("t:96674")<west("a:92591"))
assert(west("a:92591")<west("d:92591") and west("d:92591")<west("t:92591"))
assert(summit("t:93269")+1==summit("t:90647") and summit("t:90647")<summit("a:92169"))
assert(west("a:96931")+1==west("a:92702") and west("a:92702")<west("a:96145"))
assert(west("a:96145")<west("d:96931") and west("d:96931")<west("t:96931"))
assert(west("t:96931")<west("a:92317") and west("a:92317")<west("d:92317"))
assert(summit("a:92335")<summit("d:92335") and summit("d:92335")<summit("t:92011"))
assert(summit("t:92011")<summit("t:92328") and summit("t:92328")<summit("t:92329"))

-- One trip from the workshop to the shrine, the nests, the shrine and the cave.
-- Allow either NPC's offers first and any order within the harpy objectives.
local last=summit("t:96145")
assert(last==summit("t:92329")+1)
local function group(name,keys)
  for _,key in ipairs(keys) do
    local pos=summit(key)
    assert(last<pos and pos<=last+#keys,"expected "..name.." step "..key)
  end
  last=last+#keys
end
group("shrine",{"t:92171","a:92147","a:96252","a:91883","a:92500"})
assert(summit("t:92171")<summit("a:92500"))
group("harpies",{"d:92147","d:96252","d:91883","d:92500","a:96296","d:96296"})
assert(summit("a:96296")<summit("d:96296"))
group("shrine return",{"t:92147","t:96252","t:91883","t:96296"})
for n,key in ipairs({"t:92500","t:92317","t:92335","a:90647"}) do
  assert(summit(key)==last+n,"expected cave step "..key)
end
print("Hyjal Aviana: Alliance west first, single shrine trip after the ruins, Horde crow first passed")
