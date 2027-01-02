-- 地圖標點：世界地圖畫目前步驟＋之後 mapSteps 步的編號標點，小地圖畫目前步驟起 miniSteps 步。
-- 用 HereBeDragons-Pins（Questie 已載入）；沒有就不畫。不動 Questie 的東西。
-- 靠得很近的點合成一個，標最小的號碼，滑過列出全部步驟。
local _, MG = ...
local E = MG.E
local P = {}
MG.P = P
local REF = "MetroGuide"
-- 標點 v2（PIN-SPEC.md）：外形＝動詞（色盲輔助），色面用 SetVertexColor 染色，金框疊在上面，目前步驟加光暈
local MEDIA = "Interface\\AddOns\\ShengLeveling\\Media\\"
local SHAPE = { accept = "circle", ["do"] = "square", turnin = "diamond" }
local COLOR = { accept = { 0.95, 0.73, 0.06 }, ["do"] = { 0.91, 0.39, 0.10 }, turnin = { 0.18, 0.68, 0.31 } }
local GREY = { 0.55, 0.59, 0.66 }
local pool, used = {}, 0
local sig, state
P.count = { world = 0, minimap = 0 }
P.diag = {}

local function hbd()
  return LibStub and LibStub("HereBeDragons-Pins-2.0", true)
end
function P.Available() return hbd() ~= nil end

local function layer(b, draw, sub)
  local t = b:CreateTexture(nil, draw, nil, sub)
  t:SetPoint("CENTER")
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
  return t
end

local function getPin()
  used = used + 1
  local b = pool[used]
  if not b then
    b = CreateFrame("Button", nil, UIParent)
    b.glow = layer(b, "BACKGROUND", 0)
    b.glow:SetTexture(MEDIA .. "pin_glow")
    b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(1, 0.85, 0.4, 0.9)
    b.base = layer(b, "ARTWORK", 0)
    b.rim = layer(b, "ARTWORK", 1)
    b.num = b:CreateFontString(nil, "OVERLAY")
    b.num:SetPoint("CENTER", 0, 0)
    b.num:SetWordWrap(false)
    b.num:SetJustifyH("CENTER")
    b.num:SetShadowOffset(0, 0)
    b:SetScript("OnEnter", function(self)
      local first = self.group[1]
      local nums = {}
      for _, g in ipairs(self.group) do nums[#nums + 1] = g.n end
      MG.UI.StepTooltip(self, first.step.s, MG.L["第 %s 步｜"]:format(table.concat(nums, MG.L["、"])))
      for k = 2, #self.group do
        local s = self.group[k].step.s
        MG.UI.TipLine(self.group[k].n .. "  " .. E.VerbTitle(s))
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      if state and not state.guide and self.world then E.PinIndex(state, self.group[1].i); MG.Refresh(true) end
    end)
    pool[used] = b
  end
  return b
end

-- group：{ {step, i, n, cur}... }（依號碼排序，淡色收集分項置末）；S＝標點尺寸（點擊範圍），貼圖 S×4/3
local function style(b, group, S)
  local lead, cur = group[1], false
  for _, g in ipairs(group) do if g.cur then lead, cur = g, true end end
  local t = lead.step.s.t
  local c = COLOR[t] or GREY
  local shape = SHAPE[t] or "circle"
  local size = S * 4 / 3
  b.group = group
  b:SetSize(S, S)
  for _, tex in ipairs({ b.glow, b.base, b.rim }) do tex:SetSize(size, size) end
  b.glow:SetShown(cur)
  b.base:SetTexture(MEDIA .. "pin_" .. shape .. "_base")
  b.base:SetVertexColor(c[1], c[2], c[3])
  b.rim:SetTexture(MEDIA .. "pin_" .. shape .. "_rim")
  if cur then b.rim:SetVertexColor(1, 1, 1) else b.rim:SetVertexColor(0.90, 0.86, 0.80) end
  local faint = true
  for _, g in ipairs(group) do if not g.faint then faint = false end end
  local label = faint and "" or group[1].n .. (#group > 1 and "+" or "") -- 淡點（其他怪群、順路任務）不寫號碼
  local short = S >= 30 and 15 or S >= 24 and 12 or S >= 20 and 11 or S >= 18 and 10 or 9
  local long = S >= 30 and 12 or S >= 24 and 10 or S >= 18 and 9 or 8
  local font = NumberFontNormal and NumberFontNormal:GetFont() or STANDARD_TEXT_FONT
  b.num:SetFont(font, #label >= 3 and long or short, "OUTLINE")
  b.num:SetSize(S + 12, S)
  b.num:SetText(label)
  b.num:SetTextColor(1, 0.97, 0.90)
end

-- 一步的所有座標（「做」可能有多個怪點）
local function points(s)
  local out = {}
  if s.x then out[1] = { s.map, s.x, s.y } end
  for _, p in ipairs(s.more or {}) do out[#out + 1] = p end
  return out
end

function P.Clear()
  local pins = hbd()
  if pins then pins:RemoveAllWorldMapIcons(REF); pins:RemoveAllMinimapIcons(REF) end
  for k = 1, used do pool[k]:Hide() end
  used, sig = 0, nil
  P.count.world, P.count.minimap = 0, 0
end

-- ── 畫面比例 ──
-- HereBeDragons 的地圖標點用 SetScalingLimits(1, 1.0, 1.2)：標點相對畫布放大 1/畫布縮放，夾在 1.0–1.2 之間。
-- 回傳：地圖 1% 的螢幕像素、標點 1 單位的螢幕像素、畫布有效縮放、畫布縮放
local function scales()
  local canvas = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
  local cw = canvas and canvas:GetWidth() or 0
  local ce = canvas and canvas:GetEffectiveScale() or 1
  if cw < 100 then cw, ce = 1002, UIParent:GetEffectiveScale() or 1 end
  local cs = WorldMapFrame and WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
  local pinScale = math.min(1.2, math.max(1.0, 1 / (cs > 0 and cs or 1)))
  return cw * ce / 100, ce * pinScale, ce, cs
end

-- ── 層級：比地圖上其他標點高，但在玩家箭頭／隊友（GroupMembersPinTemplate）之下，走到目的地時不蓋住自己 ──
-- 地圖上找不到玩家箭頭那一層（舊版地圖）才用比地圖高一階的 strata 保底
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG" }
local function maxOtherLevel()
  local top, mine, arrow = 0, {}, nil
  for k = 1, used do if pool[k].world and pool[k]:GetParent() then mine[pool[k]:GetParent()] = true end end
  if WorldMapFrame and WorldMapFrame.EnumerateAllPins then
    for pin in WorldMapFrame:EnumerateAllPins() do
      if pin.pinTemplate == "GroupMembersPinTemplate" then arrow = pin
      elseif not mine[pin] and pin:IsShown() then top = math.max(top, pin:GetFrameLevel()) end
    end
  end
  return top, arrow
end
function P.Raise()
  if not WorldMapFrame then return end
  local top, arrow = maxOtherLevel()
  local strata = WorldMapFrame:GetFrameStrata()
  local level = math.min(top + 10, 9000)
  if arrow then
    strata, level = arrow:GetFrameStrata(), math.max(1, math.min(level, arrow:GetFrameLevel() - 1))
  else
    for k, name in ipairs(STRATA) do if name == strata then strata = STRATA[math.min(k + 1, #STRATA)]; break end end
  end
  for k = 1, used do
    local b = pool[k]
    if b.world then
      b:SetFrameStrata(strata)
      b:SetFrameLevel(level)
    end
  end
end

local function raiseMini(b)
  local parent = b:GetParent()
  if parent then b:SetFrameLevel(parent:GetFrameLevel() + 50) end
end

-- 世界地圖最上層的層級名稱；這版客戶端沒有就用預設
local function levelManager()
  if not WorldMapFrame then return nil end
  if WorldMapFrame.GetPinFrameLevelsManager then return WorldMapFrame:GetPinFrameLevelsManager() end
  return WorldMapFrame.pinFrameLevelsManager
end
function P.TopLevel()
  local mgr = levelManager()
  local defs = mgr and mgr.definitions
  if type(defs) == "table" and defs.PIN_FRAME_LEVEL_TOPMOST then return "PIN_FRAME_LEVEL_TOPMOST" end
  return nil
end

function P.Update(st, force)
  state = st
  local pins = hbd()
  if not pins or not st or not MG.UI.Get("arrow") then
    if sig then P.Clear() end
    return
  end
  local UI = MG.UI
  -- 合併距離：畫面像素（標點大小 × 倍數），換成地圖百分比；不分步驟、不分動詞
  local pxPerPct, pe = scales()
  local size = UI.Get("pinSize")
  local shown = size * 4 / 3 -- 貼圖實際大小（含金框）
  local near = UI.Get("pinMergeX") * shown * pe / pxPerPct
  P.diag.thresholdPx, P.diag.pxPerPct, P.diag.pinScale = UI.Get("pinMergeX") * shown * pe, pxPerPct, pe
  local steps = UI.Get("mapSteps")
  local pmap, px, py = MG.C.Position()
  local nav = MG.navPick and MG.navPick.p
  local function d2(a, b) return (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2 end
  -- 順路任務只畫玩家所在地圖、10 格內最近的一群
  local function roamPt(s)
    local best, bd
    for _, p in ipairs(px and py and points(s) or {}) do
      if p[1] == pmap and d2(p, { pmap, px, py }) <= 100 and (not bd or d2(p, { pmap, px, py }) < bd) then best, bd = p, d2(p, { pmap, px, py }) end
    end
    return best
  end
  local parts = { st.st.id, tostring(st.cur), size, UI.Get("miniPinSize"), UI.Get("miniSteps"), UI.Get("pinAlpha"), math.floor(near * 100), steps, tostring(pmap) }
  if st.guide then parts[#parts + 1] = st.steps[st.cur].key end
  for i, step in ipairs(st.steps) do
    if not st.done[i] and not st.na[i] then
      parts[#parts + 1] = i
      if step.s.riftPhase then parts[#parts + 1] = step.s.riftPhase end
      if step.s.missingWeapon or step.s.farmDone then parts[#parts + 1] = "noLocation" end
      if step.s.surveyState then parts[#parts + 1] = step.s.surveyState end
      if step.s.pickupState then parts[#parts + 1] = "items:" .. step.s.pickupState end
      if step.s.mobState then parts[#parts + 1] = "mobs:" .. step.s.mobState end
      if step.s.pickupItem then parts[#parts + 1] = step.s.x and "pickup" or "bag" end
      if step.s.roam and i ~= st.cur then local p = roamPt(step.s); parts[#parts + 1] = p and (p[2] .. ":" .. p[3]) or "-" end -- 走進／走出順路點範圍：重畫
    end
  end
  if nav then parts[#parts + 1] = nav[1] .. ":" .. nav[2] .. ":" .. nav[3] end -- 箭頭換了一群怪：重畫
  local cs = st.cur and st.steps[st.cur]
  local via = cs and cs.s.via and E.ViaTarget(cs) -- 好幾個座標的交通：和箭頭一樣指下一個還沒走到的點
  if via then parts[#parts + 1] = via[1] .. ":" .. via[2] .. ":" .. via[3] end
  local key = table.concat(parts, ",")
  if key == sig and not force then return end
  P.Clear()
  sig = key

  -- 收集各點：世界地圖畫目前步驟＋之後 mapSteps 步（相對編號），近的合併
  -- 箭頭那群畫亮點；分項收集保留全部未完成位置，普通怪群最多另補最近的兩個淡點。
  -- 之後每步只畫離前一步最近的一點；順路任務只畫玩家所在地圖、10 格內最近的一群。
  local groups, mini, deferred = {}, {}, {}
  local prev
  local function groupAt(p)
    for _, g in ipairs(groups) do
      if g.map == p[1] and (g.x - p[2]) ^ 2 + (g.y - p[3]) ^ 2 < near * near then return g end
    end
  end
  local function newGroup(p)
    local g = { map = p[1], x = p[2], y = p[3] }
    groups[#groups + 1] = g
    return g
  end
  for i, step in ipairs(st.steps) do
    local n = st.num[i]
    if n and n > steps + 1 and #mini >= UI.Get("miniSteps") then break end
    if n then
      local cur = i == st.cur
      local entry = { step = step, i = i, n = n, cur = cur, faint = step.s.roam and not cur or nil }
      local pts = cur and via and { via } or points(step.s)
      local multi = #pts > 1
      local other
      if cur and multi then
        local p0 = pts[1]
        for _, p in ipairs(nav and MG.navPick.s == step.s and pts or {}) do
          if p[1] == nav[1] and p[2] == nav[2] and p[3] == nav[3] then p0 = p end
        end
        local rest = {}
        for _, p in ipairs(pts) do
          if p ~= p0 and (step.s.pickups or p[1] == p0[1]) then rest[#rest + 1] = p end
        end
        if not step.s.pickups then table.sort(rest, function(a, b) return d2(a, p0) < d2(b, p0) end) end
        other = { step = step, i = i, n = n, at = step.s.pickups and rest or { rest[1], rest[2] }, faint = true }
        pts = { p0 }
      elseif not cur and step.s.roam then
        pts = { roamPt(step.s) }
      elseif not cur and multi then
        local best, bd
        for _, p in ipairs(pts) do
          local d = prev and p[1] == prev[1] and d2(p, prev) or math.huge
          if not bd or d < bd then best, bd = p, d end
        end
        pts = { best }
      end
      if pts[1] and not step.s.roam then prev = pts[1] end
      -- 小地圖：目前步驟用箭頭指的那群（好幾群的步驟不在玩家這張地圖就不畫），之後的步驟用上面挑的那點
      entry.pt = pts[1]
      if cur and multi and pts[1][1] ~= pmap then entry.pt = nil end
      if (cur or (st.cur and i > st.cur)) and #mini < UI.Get("miniSteps") and entry.pt then mini[#mini + 1] = entry end
      if n <= steps + 1 and pts[1] then
        if entry.faint then
          deferred[#deferred + 1] = { point = pts[1], entry = entry }
        else
          local g = groupAt(pts[1]) or newGroup(pts[1])
          g[#g + 1] = entry
          if cur then g.x, g.y = pts[1][2], pts[1][3] end
        end
        for _, p in ipairs(other and other.at or {}) do
          if step.s.pickups then
            -- 先為各分項保留位置，最後才放入提示，讓重疊的正常步驟決定編號和點擊目標。
            if not groupAt(p) then newGroup(p).pickup = other end
          else
            deferred[#deferred + 1] = { point = p, entry = other }
          end
        end
      end
    end
  end
  for _, g in ipairs(groups) do
    if g.pickup then g[#g + 1] = g.pickup end
  end
  -- 替代怪群與順路淡點只補空位，不移動一般標點或搶走其編號。
  for _, f in ipairs(deferred) do
    if not groupAt(f.point) then newGroup(f.point)[1] = f.entry end
  end

  local showFlag = HBD_PINS_WORLDMAP_SHOW_PARENT or 1
  for _, g in ipairs(groups) do
    local b = getPin()
    b.world = true
    if b.SetMouseClickEnabled then b:SetMouseClickEnabled(true) end
    local cur, faint = false, true
    for _, e in ipairs(g) do if e.cur then cur = true end; if not e.faint then faint = false end end
    local travel = not cur and not SHAPE[g[1].step.s.t]
    style(b, g, size + (cur and 6 or (travel or faint) and -4 or 0)); b:SetAlpha(UI.Get("pinAlpha") / 100 * (faint and 0.5 or 1))
    pins:AddWorldMapIconMap(REF, b, g.map, g.x / 100, g.y / 100, showFlag, P.TopLevel())
    P.count.world = P.count.world + 1
  end
  P.Raise()
  -- 小地圖：目前步驟起 miniSteps 步（各一點）
  for _, e in ipairs(mini) do
    local b = getPin()
    b.world = false
    if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end -- 小地圖標點只給滑鼠提示：點擊留給小地圖（不會誤觸換步驟）
    style(b, { e }, UI.Get("miniPinSize") + (e.cur and 3 or 0)); b:SetAlpha(UI.Get("pinAlpha") / 100)
    pins:AddMinimapIconMap(REF, b, e.pt[1], e.pt[2] / 100, e.pt[3] / 100, false, e.cur)
    raiseMini(b)
    P.count.minimap = P.count.minimap + 1
  end
end

-- 地圖換區、縮放、重整後：依新的畫面比例重新合併，再把層級拉到最上面（等這一幀其他提供者畫完）
local pending = false
local function reflow()
  if pending then return end
  pending = true
  local run = function()
    pending = false
    MG.try("地圖標點", function() if state then P.Update(state) end; P.Raise() end)
  end
  if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end
if WorldMapFrame then
  for _, m in ipairs({ "OnMapChanged", "OnCanvasScaleChanged", "RefreshAllDataProviders" }) do
    if type(WorldMapFrame[m]) == "function" then hooksecurefunc(WorldMapFrame, m, reflow) end
  end
  WorldMapFrame:HookScript("OnShow", reflow)
end

-- /slv probe 用
function P.Diag()
  local L, out = MG.L, {}
  local mgr = levelManager()
  local names = {}
  if mgr and type(mgr.definitions) == "table" then for k in pairs(mgr.definitions) do names[#names + 1] = k end end
  table.sort(names)
  out[#out + 1] = L["地圖層級種類（%d）："]:format(#names) .. (#names > 0 and table.concat(names, " ") or L["讀不到"])
  out[#out + 1] = "PIN_FRAME_LEVEL_TOPMOST: " .. tostring(P.TopLevel() ~= nil) .. L["｜地圖 strata："] .. tostring(WorldMapFrame and WorldMapFrame:GetFrameStrata())
  local first
  for k = 1, used do if pool[k].world then first = pool[k]; break end end
  if first then
    local parent = first:GetParent()
    out[#out + 1] = L["我們的標點 strata/level：%s / %s｜父框架 level：%s｜其他標點最高 level：%s"]:format(
      tostring((first:GetFrameStrata())), tostring((first:GetFrameLevel())), tostring(parent and (parent:GetFrameLevel())), tostring((maxOtherLevel())))
  else
    out[#out + 1] = L["我們的標點：目前沒有"]
  end
  local _, _, ce, cs = scales()
  out[#out + 1] = L["合併門檻 %.1f px｜地圖 1%% = %.1f px｜畫布有效 scale %.2f｜畫布縮放 %.2f｜標點 scale %.2f"]:format(P.diag.thresholdPx or 0, P.diag.pxPerPct or 0, ce or 0, cs or 0, P.diag.pinScale or 0)
  -- 我們的標點之間最近的距離（地圖開著時才量得到）
  local best, pair
  for k = 1, used do
    local a = pool[k]
    local ax, ay
    if a.world and a:IsVisible() then ax, ay = a:GetCenter() end
    if ax then
      for j = k + 1, used do
        local b = pool[j]
        local bx, by
        if b.world and b:IsVisible() then bx, by = b:GetCenter() end
        if bx then
          local e = a:GetEffectiveScale()
          local d = math.sqrt(((ax - bx) * e) ^ 2 + ((ay - by) * e) ^ 2)
          if not best or d < best then best, pair = d, tostring(a.num:GetText()) .. L[" 和 "] .. tostring(b.num:GetText()) end
        end
      end
    end
  end
  out[#out + 1] = best and L["最近的兩個標點：%s，相距 %.1f px"]:format(pair, best) or L["最近的兩個標點：地圖沒開，量不到"]
  return out
end
