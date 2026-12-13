-- 選取任務目標：步驟列的準星按鈕（可綁快捷鍵）和動作條巨集「任務目標」用同一段巨集文字：
--   /cleartarget、每個名字 /targetexact [noexists]（塞不下時同開頭的一群改成 /tar [noexists] 共同開頭）、/tm 標記選到的那隻、/run MGTP()（記錄按下）
-- 這個客戶端的限制：SetRaidTarget 是受保護函式；目標相關 API（GetRaidTargetIndex 等）回傳「秘密值」，插件不能比較。
-- 所以插件只寫巨集文字，不讀目標狀態：標記、選取都由遊戲執行巨集完成。
-- 巨集文字只能在戰鬥外更新（按鈕屬性與 EditMacro 都是），戰鬥中有變動就等脫離戰鬥。
local ADDON_NAME, MG = ...
local C = MG.C
local L = MG.L
local T = {}
MG.T = T
T.MARKS = { "星星", "圓圈", "鑽石", "三角", "月亮", "方塊", "叉叉", "骷髏" }

-- 按鍵設定在載入時就要有名字：跟客戶端語言（介面語言要等存檔載入才知道）
BINDING_HEADER_METROGUIDE = MG.gameCJK and "阿聖練等幫手" or "Sheng Leveling"
_G["BINDING_NAME_CLICK MetroGuideTargetButton:LeftButton"] = MG.gameCJK and "選取任務目標" or "Target quest mob"

local btn, pending, rot, names, key = nil, false, 0, {}, ""
local stepKey = "" -- 目前步驟（換步驟時名單和輪換重來）
T.stats = { presses = 0, targetChanged = 0, lastPress = 0, lastTarget = -1 }

-- 目前步驟要找的名字：做＝還沒完成的目標的怪（掉落物就是掉它的怪）；接／交＝NPC（物件、物品不算）
local function mobsOf(q, out, seen)
  local info = MG.Route.quests[q] or {}
  if info.requiredLoot and MG.E.ItemCount(info.requiredLoot) >= (info.lootCount or 1) then return end
  local per = info.tgo or {}
  -- A journal row can still say 1/1 after the trophy leaves the bag.
  local obj = not info.requiredLoot and not info.killCount and C.IsOnQuest(q) and C.Objectives(q)
  for k, list in ipairs(per) do
    -- 遊戲任務日誌的目標順序可能和資料不同：先用目標文字裡的怪名對，對不到才照位置
    local o
    if obj then
      for _, x in ipairs(obj) do
        for _, n in ipairs(list) do if x.text and x.text:find(n, 1, true) then o = x; break end end
        if o then break end
      end
      if not o and #obj == #per then o = obj[k] end
    end
    if not (o and o.done) then
      for _, n in ipairs(list) do if not seen[n] then seen[n] = true; out[#out + 1] = n end end
    end
  end
end
-- Both locked objects need a dropped key before the quest can be accepted.
local objectKeys = { [5059]=12738, [5060]=12739 }
local function workTargets(s, out, seen)
  local keyItem = objectKeys[s.q]
  if keyItem and MG.E.ItemCount(keyItem) > 0 then return end
  local info = MG.Route.quests[s.q]
  if info and info.riftTools then
    local name = s.componentNpcG or s.componentNpc
    if MG.E.RiftPhase() == "capture" and name and not seen[name] then out[#out+1] = name; seen[name] = true end
  elseif info and info.farmMaterial then
    -- The bags decide whether this single plotted objective is still outstanding.
    if MG.E.ItemCount(info.farmMaterial.item) < info.farmMaterial.count then
      for _, group in ipairs(info.tgo or {}) do
        for _, name in ipairs(group) do if not seen[name] then out[#out+1]=name; seen[name]=true end end
      end
    end
  elseif s.ph == "in" and s.when and s.when.missingBag then
    -- An instance component has its own source. World NPCs or the other dungeon's mobs are not targets here.
    local mob = s.componentNpcG or s.componentNpc
    if mob and not seen[mob] then seen[mob] = true; out[#out + 1] = mob end
  else
    mobsOf(s.q, out, seen)
  end
end
function T.Targets(state)
  local step = state and state.cur and state.steps[state.cur]
  -- 副本分頁點了某個任務（臨時航點帶著那一步）：巨集跟著箭頭換成那一步的目標，不看目前步驟和同組
  local pinned = MG.wpOverride and MG.wpOverride.step
  if not (step or pinned) then return {} end
  local s = pinned or step.s
  if s.missingWeapon or s.farmDone or (s.riftPhase and s.riftPhase ~= "capture") then T.objNote = nil; return {} end
  local out, seen = {}, {}
  local gm = MG.grindActive and (MG.grindActive.mobG or MG.grindActive.mob) -- 客戶端語言的怪名
  if gm then out[1] = gm; seen[gm] = true end
  if s.starter then
    local src = s.starter
    local q = src.quest or s.q
    if not C.IsOnQuest(q) and not MG.E.Turned(q) and MG.E.ItemCount(src.item) == 0
        and (not src.instanceID or MG.E.Applies({instanceID=src.instanceID}))
        and (not src.container or MG.E.ItemCount(src.container) == 0)
        and (not src.map or C.Position() == src.map) then
      for _, name in ipairs(s.starterMobs or {}) do
        if not seen[name] then out[#out + 1] = name; seen[name] = true end
      end
    end
  elseif (s.t == "do" and s.q) or (s.t == "accept" and objectKeys[s.q]) then
    workTargets(s, out, seen)
  elseif (s.t == "accept" or s.t == "turnin") and (s.tgt or s.npcG or s.npc) and not s.npcObj and not (s.npcG or s.npc or ""):find("^物件") and not (s.npcG or s.npc or ""):find("^物品") then
    -- 用建置時從 QuestieDB 取的遊戲名（tgt，客戶端語言）；沒有才用路線上的名字，去掉引號類符號
    local n = s.tgt
    if not n then
      n = s.npcG or s.npc
      for _, mark in ipairs({ "『", "』", "「", "」", "《", "》" }) do n = n:gsub(mark, "") end -- 逐個去（不能用字元集，會切壞 UTF-8）
    end
    if not seen[n] then out[#out + 1] = n; seen[n] = true end
  end
  -- 同組（附近一起做）的「做」步驟的怪也算進來
  for _, i in ipairs(not pinned and state.group or {}) do
    local g = state.steps[i].s
    if g.t == "do" and g.q and not g.missingWeapon and not g.farmDone then workTargets(g, out, seen) end
  end
  -- 沒有怪可選、目標是地上的物件（箱子、植物…）→ 巨集印說明
  T.objNote = nil
  if #out == 0 and s.t == "do" and s.q and not s.noObjectTarget then
    local objs = (MG.Route.quests[s.q] or {}).objs
    if objs then
      -- 巨集上限 255 位元組：名字太長就只列前幾個
      local list = {}
      for _, o in ipairs(objs) do if #table.concat(list, ", ") + #o > 90 then break end; list[#list + 1] = o end
      T.objNote = table.concat(list, L["、"])
    end
  end
  return out
end

-- 按鈕實際的顯示狀態：戰鬥中不能改，要等脫離戰鬥才跟上「該不該顯示」
function T.Shown(state)
  if InCombatLockdown() then return btn ~= nil and btn:IsShown() end
  return MG.UI.Get("showTarget") and #T.Targets(state) > 0
end

-- 標記：單人時加 /tm（對已有同一標記的目標再按會取消，主人接受）；組隊時不標，不蓋掉隊長的記號
local function markLine()
  if not MG.UI.Get("markOn") then return nil end
  return "/tm [@target,exists,nodead,nogroup] " .. MG.UI.Get("markIcon")
end

-- 巨集文字（255 字元內）：先全部完整名稱，再部分比對當備援；超過時先丟備援、再丟後面的名字。標記與記錄那兩行一定保留。
local LIMIT = 240 -- 遊戲上限 255 位元組，中文一字 3 位元組；留一點餘裕
local PRESS_LINE = "/run MGTP()"
local function macro()
  if #names == 0 then return "" end
  local order, n = {}, #names
  for k = 0, n - 1 do order[#order + 1] = names[(rot + k) % n + 1] end
  local lines, size = { "/cleartarget" }, #"/cleartarget"
  local mark = markLine()
  size = size + 1 + #PRESS_LINE + (mark and (1 + #mark) or 0)
  local function add(line)
    if size + 1 + #line > LIMIT then return false end
    lines[#lines + 1] = line
    size = size + 1 + #line
    return true
  end
  -- 選到屍體就清掉：/targetexact 挑最近的同名怪，可能是剛打死的屍體
  local DEAD = "/cleartarget [dead]"
  size = size + 1 + #DEAD
  -- 同開頭的一群怪（黑鰭魚人、黑鰭戰士…）：完整名稱塞不下時用共同開頭一行涵蓋
  local fallbacks, groupOf = {}, {}
  local function chars(str) local t = {}; for ch in str:gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end; return t end
  for _, name in ipairs(order) do
    local c = chars(name)
    local cjk = #(c[1] or "") > 1
    local k = cjk and table.concat(c, "", 1, math.min(2, #c)) or name:sub(1, 4)
    local g = groupOf[k]
    if not g then g = { names = {} }; groupOf[k] = g; fallbacks[#fallbacks + 1] = g end
    g.names[#g.names + 1] = name
  end
  for _, g in ipairs(fallbacks) do
    local line = g.names[1]
    if #g.names > 1 then
      local p = chars(g.names[1])
      local n = #p
      for i = 2, #g.names do
        local c = chars(g.names[i])
        local m = 0
        while m < n and m < #c and c[m + 1] == p[m + 1] do m = m + 1 end
        n = m
      end
      local prefix = strtrim(table.concat(p, "", 1, n))
      if (#p[1] > 1 and n >= 2) or #prefix >= 4 then line = prefix end
    end
    g.line = "/tar [noexists] " .. line
  end
  -- 準確優先：全部用完整名稱塞得下就都用完整名稱（部分比對會選到目標已完成的同開頭怪）；
  -- 塞不下才把最省位子的一群改成共同開頭那一行，一群一群收，收到塞得下為止
  local function exactLen(g) local t = 0; for _, nm in ipairs(g.names) do t = t + 1 + #("/targetexact [noexists] " .. nm) end; return t end
  local total = size
  for _, g in ipairs(fallbacks) do
    g.grouped = false
    g.canGroup = #g.names > 1 and g.line ~= "/tar [noexists] " .. g.names[1]
    total = total + exactLen(g)
  end
  while total > LIMIT do
    local best, save = nil, 0
    for _, g in ipairs(fallbacks) do
      if g.canGroup and not g.grouped then
        local s = exactLen(g) - (1 + #g.line)
        if s > save then best, save = g, s end
      end
    end
    if not best then break end
    best.grouped = true
    best.first = best.line
    total = total - save
  end
  local full = false
  for _, g in ipairs(fallbacks) do
    if g.grouped then full = not add(g.first)
    else for _, n in ipairs(g.names) do full = not add("/targetexact [noexists] " .. n); if full then break end end end
    if full then break end
  end
  lines[#lines + 1] = DEAD
  if mark then lines[#lines + 1] = mark end
  lines[#lines + 1] = PRESS_LINE
  return table.concat(lines, "\n")
end
T.MacroText = macro

-- 動作條巨集「任務目標」：內容就是同一段巨集文字（不經過 /click）
local MACRO = MG.Macro.default.target
local ICON = "Ability_Hunter_SniperShot"
local function emptyText()
  if T.objNote then return "/run ShengLv_Msg(\"" .. L["目標是地上的物件（%s），無法選取"]:format((T.objNote:gsub("\"", "'"))) .. "\")" end
  return "/run ShengLv_Msg(\"" .. L["目前步驟沒有要選的目標"] .. "\")"
end
local function macroBody()
  local text = macro()
  return text ~= "" and text or emptyText()
end
function T.SyncMacro()
  if not GetMacroInfo or InCombatLockdown() then return false end
  MG.Macro.Write("target", MACRO, ICON, macroBody(), false)
  return true
end

function T.MakeMacro()
  if InCombatLockdown() then MG.msg(L["戰鬥中不能建立巨集，脫離戰鬥再試。"]); return end
  local index, name = MG.Macro.Write("target", MACRO, ICON, macroBody(), true)
  if name == "full" then MG.msg(L["帳號巨集已滿，請先刪掉一個再按「建立巨集」。"]); return end
  if index then
    PickupMacro(index)
    MG.msg(L["巨集「%s」已拿在滑鼠上，放到動作條即可。"]:format(name))
  end
end

-- 自動建立：設定開著、還沒有自己的巨集、帳號巨集還有空位 → 默默建立（不拿到滑鼠上），第一次在聊天框說一聲
function T.AutoMacro()
  if not GetMacroInfo then return end
  if InCombatLockdown() then pending = true; return end
  local had = MG.Macro.Find("target", MACRO)
  local index, name = MG.Macro.Write("target", MACRO, ICON, macroBody(), MG.UI.Get("autoMacro"))
  if index and not had and not MetroGuideDB.macroNoted then
    MetroGuideDB.macroNoted = true
    MG.msg(L["已建立巨集『%s』，可在巨集視窗（/macro）拖到快捷列"]:format(name))
  end
end

-- 把巨集文字寫到按鈕和動作條巨集（戰鬥外）
function T.Apply()
  if not btn then return end
  if InCombatLockdown() then pending = true; return end
  pending = false
  btn:SetAttribute("type", "macro")
  btn:SetAttribute("macrotext", macro())
  btn:SetShown(T.visible and MetroGuideFrame and MetroGuideFrame:IsShown() or false)
  MG.try("目標巨集", T.SyncMacro)
end

function T.Update(state)
  if not btn then return end
  local list = T.Targets(state)
  local step = state and state.cur and state.steps[state.cur]
  local pinned = MG.wpOverride and MG.wpOverride.step
  local sk = pinned and ("pin" .. tostring(pinned.q) .. pinned.t) or step and step.key or ""
  T.visible = MG.UI.Get("showTarget") and #list > 0
  local k = sk .. "|" .. table.concat(list, "|") .. "|" .. (T.objNote or "") .. tostring(T.visible) .. tostring(MetroGuideFrame and MetroGuideFrame:IsShown()) .. tostring(MG.UI.Get("markOn")) .. MG.UI.Get("markIcon")
  if k == key and not pending then return end
  if sk ~= stepKey or table.concat(list, "|") ~= table.concat(names, "|") then rot = 0 end
  stepKey = sk
  names, key = list, k
  T.Apply()
end

-- 巨集最後一行 /run MGTP()：記錄「按了一次」→ 輪換下次優先的名字
function MGTP()
  T.stats.presses = T.stats.presses + 1
  T.stats.lastPress = GetTime()
  -- 巨集前面幾行剛換過目標（同一瞬間）→ 算一次成功
  if GetTime() - T.stats.lastTarget < 0.5 then T.stats.targetChanged = T.stats.targetChanged + 1 end
  rot = rot + 1
  key = "" -- 下次 Update 一定重寫
  -- 不能當場改寫巨集：這時巨集還在執行，遊戲會從改寫後的內容接著讀，讀到半行字就當成聊天說出來
  if C_Timer and C_Timer.After then C_Timer.After(0.3, T.Apply) else T.Apply() end
end

function T.Diag()
  local out = {}
  local index, name = MG.Macro.Find("target", MACRO)
  local body = index and select(3, GetMacroInfo(index)) or nil
  out[#out + 1] = L["巨集「%s」格位 %d："]:format(name or MG.Macro.Name("target"), index or 0) .. (body and body:gsub("\n", " | ") or L["無"])
  out[#out + 1] = "ActionButtonUseKeyDown: " .. tostring(GetCVar and GetCVar("ActionButtonUseKeyDown")) .. " | issecretvalue: " .. tostring(issecretvalue ~= nil)
  if btn then
    out[#out + 1] = L["按鈕 顯示 %s 可見 %s｜type=%s"]:format(tostring((btn:IsShown())), tostring((btn:IsVisible())), tostring((btn:GetAttribute("type"))))
    out[#out + 1] = L["按鈕巨集文字："] .. tostring((btn:GetAttribute("macrotext"))):gsub("\n", " | ")
  else
    out[#out + 1] = L["按鈕：沒有建立"]
  end
  out[#out + 1] = L["按下次數 %d｜按下後 0.5 秒內換了目標 %d 次"]:format(T.stats.presses, T.stats.targetChanged)
  out[#out + 1] = L["被遊戲擋下："] .. tostring(T.blocked or L["無"]) .. L["｜最後錯誤："] .. tostring(MG.lastError or L["無"])
  out[#out + 1] = L["目前目標名單："] .. (#names > 0 and table.concat(names, L["、"]) or L["無"])
  return out
end

function T.Create(bar)
  btn = CreateFrame("Button", "MetroGuideTargetButton", bar, "SecureActionButtonTemplate") -- 掛在底座下：跟著步驟列縮放、透明度
  btn:SetSize(20, 20)
  btn:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -28, -9) -- 和齒輪同一行
  btn:SetFrameStrata(bar:GetFrameStrata())
  btn:SetFrameLevel((bar:GetFrameLevel() or 1) + 20)
  btn:RegisterForClicks("AnyUp", "AnyDown")
  local icon = btn:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("CENTER")
  icon:SetSize(16, 16)
  icon:SetTexture("Interface\\Cursor\\Crosshairs")
  icon:SetDesaturated(true)
  icon:SetVertexColor(0.851, 0.698, 0.373) -- 金色（步驟列的 GOLD）：每一步都會用，比齒輪醒目
  btn:SetAlpha(0.85)
  btn:HookScript("OnEnter", function(self)
    self:SetAlpha(1)
    MG.UI.TipOpen(self, L["選取任務目標"], "ANCHOR_TOP")
    if #names > 0 then MG.UI.TipLine(table.concat(names, L["、"]), nil, true) end
    GameTooltip:Show()
  end)
  btn:HookScript("OnLeave", function(self) self:SetAlpha(0.85); GameTooltip:Hide() end)
  btn:Hide()
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED", "PLAYER_TARGET_CHANGED" }) do
    pcall(f.RegisterEvent, f, e)
  end
  f:SetScript("OnEvent", function(_, event, name, ...)
    if event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
      if name == ADDON_NAME and not T.blocked then
        T.blocked = (...) or "?"
        MG.msg(L["遊戲擋下了插件的動作（%s），請用 /slv probe 回報。"]:format(tostring(T.blocked)))
      end
    elseif event == "PLAYER_TARGET_CHANGED" then
      T.stats.lastTarget = GetTime() -- 只記時間，不讀目標（目標的資料可能是秘密值）
    elseif event == "PLAYER_ENTERING_WORLD" then
      MG.try("目標巨集", T.AutoMacro)
    elseif pending then
      MG.try("目標按鈕", T.Apply)
      MG.try("目標巨集", T.AutoMacro)
    end
  end)
  C.impl.Target = "SecureActionButtonTemplate"
end
