-- From the repository root: lua5.1 tools/tests/stale-travel-sweep.lua
-- 兩個陣營每一段跨地圖的飛、船、路程：人還在出發地、目的地的任務還沒做完，但同站更後面的任務早就交掉了。
-- 這時不能把這段交通當成走過或漏掉，直接跳到更後面（12/12 連續三次實測回報）。
local QUEST = { accept = true, ["do"] = true, turnin = true }
local MOVE = { fly = true, boat = true, travel = true }
local side
local active, turnedQ, pos = {}, {}, {}
function UnitFactionGroup() return side == "A" and "Alliance" or "Horde" end
function UnitClass() return "Warrior", "WARRIOR" end
function UnitRace() if side == "A" then return "Human", "Human", 1 end return "Orc", "Orc", 2 end
function UnitLevel() return 60 end
function UnitXPMax() return 20000 end
function UnitXP() return 0 end
function GetItemCount() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end end

local total, bad = 0, {}
for _, which in ipairs({ "A", "H" }) do
  side = which
  local db = { skip={}, mark={}, latch={}, notNow={}, pin={}, carry={}, dNo={}, drop={}, fpNodes={}, start=side == "A" and "Human" or "Orc" }
  local ns = { C={}, db=db, L={} }
  ns.UI = { Get=function(k) return k == "optional" end }
  ns.C.IsOnQuest = function(q) return active[q] end
  ns.C.IsReady = function(q) return active[q] or false end
  ns.C.IsTurnedIn = function(q) return turnedQ[q] or false end
  ns.C.XPBuff = function() return false end
  ns.C.Position = function() return pos[1], pos[2], pos[3] end
  ns.C.ZoneTexts = function() end
  ns.C.Bind = function() end
  ns.C.LogQuestIDs = function() local out = {} for q in pairs(active) do out[#out + 1] = q end return out end
  ns.C.Objectives = function() end
  ns.C.GreenRange = function() return 99 end
  for _, file in ipairs({ side == "A" and "Data/RouteA.lua" or "Data/Route.lua", "Engine.lua" }) do
    assert(loadfile("addon/ShengLeveling/" .. file))("ShengLeveling", ns)
  end
  local E = ns.E
  E.Build()
  for _, st in ipairs(E.stations) do
    for _, step in ipairs(st.list) do if step.s.t == "fp" then db.fpNodes[step.s.nodeK or step.s.node] = true end end
  end
  for _, st in ipairs(E.stations) do
    local list = st.list
    for i, move in ipairs(list) do
      if MOVE[move.s.t] and not move.s.localTransfer and not move.s.classTransfer then
        local last, at, to
        local leg = {} -- 這一段要去做的任務：在日誌裡、都可交；同站其他任務早就交了
        for k = i + 1, #list do
          local s = list[k].s
          if last and E.SOFT[s.t] and s.t ~= "fp" and s.t ~= "goto" then break end
          if QUEST[s.t] then last = k; leg[s.q] = true; to = to or s.map end
        end
        for k = i - 1, 1, -1 do if list[k].s.map and list[k].s.x then at = list[k].s; break end end
        if at and to and to ~= at.map then
          for _, t in ipairs({ active, turnedQ, db.latch, db.mark, db.pin }) do wipe(t) end
          db.station = st.id
          for q in pairs(leg) do active[q] = true end
          for _, step in ipairs(list) do if step.s.q and not leg[step.s.q] then turnedQ[step.s.q] = true end end
          for k = 1, i - 1 do if not list[k].s.q then db.mark[list[k].key] = true end end
          pos[1], pos[2], pos[3] = at.map, at.x, at.y
          local state = E.Locate(st)
          local idx, waiting, seen -- waiting＝這一段裡還有沒做完的任務（全做完了本來就不用再去）
          for k, step in ipairs(state.steps) do
            local t = step.s.t
            if step.key == move.key then idx = k
            elseif idx and seen and E.SOFT[t] and t ~= "fp" and t ~= "goto" then break
            elseif idx and QUEST[t] and not state.na[k] then seen = true; waiting = waiting or not state.done[k] end
          end
          if idx and not state.na[idx] and waiting then
            total = total + 1
            if state.cur and state.cur > idx then bad[#bad + 1] = side .. " " .. move.key .. " → " .. state.steps[state.cur].key end
          end
        end
      end
    end
  end
end
for _, line in ipairs(bad) do print("FAIL " .. line) end
assert(total > 60, "掃到的交通太少：" .. total)
if #bad > 0 then error(#bad .. "／" .. total .. " 段被早就交掉的任務跳過") end
print("stale-travel-sweep: " .. total .. " legs passed")
