-- 副本分頁點了某個任務：目標巨集跟著那一步（接／交的 NPC、做的怪），不再看目前步驟和同組
local ns = {
  gameLoc="zhTW", uiLoc="zhTW", L=setmetatable({}, {__index=function(_, k) return k end}), Macro={default={target="SLV"}},
  Route={stations={},quests={[2]={tgo={{"深淵祭司"}}}, [9]={tgo={{"路線怪"}}}}},
  C={IsOnQuest=function() return true end, Objectives=function() return {{done=false}} end},
  UI={Get=function() return true end},
}
assert(loadfile("addon/ShengLeveling/Engine.lua"))("", ns)
assert(loadfile("addon/ShengLeveling/Target.lua"))("", ns)
local T = ns.T
local state = {cur=1, steps={{key="a", s={t="do", q=9}}, {key="b", s={t="do", q=9}}}, group={2}}
local function names() return table.concat(T.Targets(state), ",") end

assert(names() == "路線怪", names())
ns.wpOverride = {step={t="accept", q=1, tgt="副本任務 NPC"}}
assert(names() == "副本任務 NPC", names())
ns.wpOverride = {step={t="do", q=2}}
assert(names() == "深淵祭司", names())
ns.wpOverride = {map=1, x=1, y=1} -- 入口之類沒有任務的點：照舊用目前步驟
assert(names() == "路線怪", names())
print("Pinned dungeon quest swaps the target macro to that step and back")
