-- Exercise the actual options page with WoW widgets stubbed out.
local function noop() end
local widgets, methods, editor = {}, {}
local function widget(kind, _, parent)
  local w = {kind=kind, parent=parent, scripts={}, value="", focus=false}
  widgets[#widgets+1] = w
  if kind == "EditBox" then editor = w end
  return setmetatable(w, {__index=function(_, k) return methods[k] or noop end})
end
methods.CreateTexture, methods.CreateFontString = widget, widget
function methods:SetScript(k, fn) self.scripts[k] = fn end
function methods:SetMaxLetters(n) self.maxLetters = n end
function methods:SetMaxBytes(n) self.maxBytes = n end
function methods:SetText(v) self.value = v end
function methods:GetText() return self.value end
function methods:HasFocus() return self.focus end
function methods:ClearFocus()
  if not self.focus then return end
  self.focus = false
  self.scripts.OnEditFocusLost(self)
end
function methods:GetWidth() return 600 end
function methods:GetHeight() return 400 end
function methods:SetPoint(...) self.point = {...} end
function methods:ClearAllPoints() self.point = nil end
function methods:SetFrameStrata(strata) self.strata = strata end
function methods:SetClampedToScreen(v) self.clamped = v end
function methods:SetMovable(v) self.movable = v end
function methods:RegisterForDrag(...) self.dragButtons = {...} end
function methods:StartMoving()
  assert(self.movable == true, "StartMoving requires a movable frame")
  self.isMoving = true
end
function methods:StopMovingOrSizing() self.isMoving = false end
function methods:GetStringWidth() return 80 end
function methods:GetStringHeight() return self.value:len() > 50 and 60 or 16 end
function methods:SetHeight(h) self.height = h end
function methods:Show() self.shown = true end
function methods:SetShown(v) self.shown = v end
function methods:IsShown() return self.shown end
function methods:Hide() self.shown = false end
function methods:RegisterForClicks(...) self.clicks = {...} end

local MG = {db={}, E={Starts=function() return {} end, StartKey=noop}, P={Available=noop}}
MetroGuideDB, UIParent, CreateFrame = {}, widget("UIParent"), widget
function GetLocale() return "zhTW" end
local function load(name)
  assert(loadfile("addon/ShengLeveling/"..name..".lua"))("ShengLeveling", MG)
end
local locales = {"zhTW","zhCN","enUS","esES","esMX","deDE","frFR","koKR","ruRU","ptBR"}
for _, lang in ipairs(locales) do
  if lang ~= "zhTW" then load("Locales/"..lang) end
end
load("Compat")
load("UI")
local UI = MG.UI
local onMinutes
MG.C.RegisterOptions, MG.C.SliderSet = noop, noop
function MG.C.Slider(parent, min, max, step, value, onChange)
  if min == 0 and max == 120 then
    assert(step == 1 and value == 60)
    onMinutes = onChange
  end
  return widget("Slider", nil, parent)
end
-- A pre-filter profile keeps its custom rules and the two new defaults.
MetroGuideDB = {settingsV=2, setFrom="legacy", set={buffAlert=false, buffWords="自訂", buffMinutes=37}}
UI.InitDefaults()
assert(UI.Get("buffMuteMax") and UI.Get("buffMuteInstance"))
UI.Set("buffMuteMax", false)
UI.InitDefaults()
assert(not UI.Get("buffMuteMax") and UI.Get("buffMuteInstance"))
assert(not UI.Get("buffAlert") and UI.Get("buffWords") == "自訂" and UI.Get("buffMinutes") == 37)
MetroGuideDB, MG.db = {}, {}
UI.InitDefaults()
UI.CreateOptions()
UI.RefreshOptions()
assert(UI.Get("buffAlert") and editor.value:find("義父") and editor.value:find("龙头"))
assert(onMinutes and UI.Get("buffMinutes") == 60)
local apply, refresh = UI.ApplySettings, MG.Refresh
UI.ApplySettings, MG.Refresh = noop, noop
-- The settings page builds each checkbox immediately before its row label.
local function checkbox(label)
  local button
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and rawget(w, "check") then button = w end
    if w.value == label and button then return button end
  end
  error("missing checkbox: "..label)
end
local filters = {buffMuteMax="滿等時不提醒", buffMuteInstance="副本內不提醒"}
for key, label in pairs(filters) do
  local button = checkbox(label)
  assert(UI.Get(key) == true and button.check:IsShown() == true, key.." default")
  button.scripts.OnClick(button, "LeftButton")
  assert(UI.Get(key) == false and MetroGuideDB.set[key] == false and button.check:IsShown() == false, key.." off")
  for other in pairs(filters) do
    if other ~= key then assert(UI.Get(other) == true, "toggling "..key.." changed "..other) end
  end
  button.scripts.OnClick(button, "LeftButton")
  assert(UI.Get(key) == true and button.check:IsShown() == true, key.." on")
  UI.Reset(key)
  assert(UI.Get(key) == true and MetroGuideDB.set[key] == nil, key.." reset")
end
for _, value in ipairs({0, 17, 60, 120}) do
  onMinutes(value)
  assert(UI.Get("buffMinutes") == value and MetroGuideDB.set.buffMinutes == value)
end
UI.ApplySettings, MG.Refresh = apply, refresh
UI.Reset("buffMinutes")
assert(UI.Get("buffMinutes") == 60 and MetroGuideDB.set.buffMinutes == nil)
local default = editor.value
local key = "龍頭、義父、掛頭、奈法頭、公主頭、屠龍者的咆哮"
local groups = {zhTW=key}
for locale, strings in pairs(MG.Locales) do
  assert(strings["龍頭剩餘時間（分鐘）"], locale)
  groups[locale] = assert(strings[key], "missing keyword group: "..locale)
end
assert(groups.esMX == groups.esES, "esMX should share the Spanish keywords")
assert(groups.zhCN:find("龙头、义父、挂头", 1, true) == 1, "expected simplified Chinese first")
for _, locale in ipairs(locales) do
  MG.SetLang(locale)
  UI.RefreshOptions()
  if locale ~= "zhTW" then
    for _, label in pairs(filters) do
      local translated = MG.Locales[locale][label]
      assert(type(translated) == "string" and translated:find("%S") and translated ~= label
             and MG.L[label] == translated, locale.." / "..label)
    end
  end
  local words = UI.Get("buffWords")
  assert(editor.value == words and #words < 1024, locale.." / "..#words.." bytes")
  local letters = #words:gsub("[\128-\191]", "") -- exclude UTF-8 continuation bytes
  local maxLetters, maxBytes = rawget(editor, "maxLetters") or 0, rawget(editor, "maxBytes") or 0
  assert(maxLetters == 0 or letters <= maxLetters, locale.." / editor clips "..letters.." letters")
  assert(maxBytes == 0 or #words <= maxBytes, locale.." / editor clips "..#words.." bytes")
  assert(words:find(groups[locale], 1, true) == 1, locale.." should come first")
  for lang, group in pairs(groups) do
    local _, last = words:find(group, 1, true)
    assert(last and not words:find(group, last + 1, true), locale.." should include "..lang.." once")
  end
  assert(MetroGuideDB.set.buffWords == nil, "switching languages saved the default")
end
local custom = "義父，head drop、용머리"
local function input(value, event)
  editor.focus = true
  editor:SetText(value)
  UI.RefreshOptions()
  assert(editor.value == value, "lost pending edit")
  editor.scripts[event](editor)
end
input(custom, "OnEnterPressed")
assert(MetroGuideDB.set.buffWords == custom)
MG.SetLang("zhTW")
UI.RefreshOptions()
assert(editor.value == custom)
input("cancel", "OnEscapePressed")
assert(UI.Get("buffWords") == custom and editor.value == custom)
input("", "OnHide")
assert(UI.Get("buffWords") == "")
MG.SetLang("zhCN")
UI.RefreshOptions()
assert(editor.value == "" and UI.Get("buffWords") == "")
for _, w in ipairs(widgets) do
  if w.kind == "Button" and w.parent == editor.parent then w.scripts.OnClick(w) end
end
assert(editor.value:find(groups.zhCN, 1, true) == 1 and MetroGuideDB.set.buffWords == nil)
MG.SetLang("zhTW")
UI.RefreshOptions()
assert(editor.value == default and MetroGuideDB.set.buffWords == nil)
-- Use real UI code. A new match refreshes the one card, even after a click.
local now = 0
function GetTime() return now end
local before = #widgets
MG.SetLang("enUS")
assert(not UI.IsLiveBuffAlertShown())
UI.ShowBuffAlert("Preview", "龍頭", true)
assert(not UI.IsLiveBuffAlertShown())
UI.ShowBuffAlert("Turn-in", "21:30 龍頭")
assert(UI.IsLiveBuffAlertShown())
local card = widgets[before+1]
assert(card.kind == "Button" and card.shown and card.parent == UIParent)
assert(card.body.value == "21:30 龍頭" and card.title.value == "Turn-in")
assert(card.clicks[1] == "LeftButtonUp" and card.clicks[2] == "RightButtonUp")
local count, height = #widgets, card.height
now = 14
local long = ("義父 "):rep(30) .. "21:45"
UI.ShowBuffAlert("Update", long)
now = 16
card.scripts.OnUpdate(card)
assert(#widgets == count and card.shown and card.title.value == "Update")
assert(card.body.value == long and card.height > height)
card.scripts.OnClick(card, "LeftButton")
assert(not UI.IsLiveBuffAlertShown())
assert(not card.shown and card.body.value == "")
UI.ShowBuffAlert("Again", "龍頭")
assert(card.shown and card.height == height)
now = 31
card.scripts.OnUpdate(card)
assert(not card.shown and card.body.value == "")
UI.ShowBuffAlert("Again", "Ony buff")
UI.Set("buffAlert", false)
assert(not card.shown and card.body.value == "")
-- Click the actual settings buttons, even when live alerts are disabled.
MG.SetLang("zhTW")
UI.ApplySettings, MG.Refresh = noop, noop
local previews = 0
function MG.TestBuffAlert()
  previews = previews + 1
  UI.ShowBuffAlert("test", "龍頭", true)
end
local function clickOption(label)
  for _, w in ipairs(widgets) do
    if w.kind == "Button" and rawget(w, "label") and w.label.value == label then
      return w.scripts.OnClick(w, "LeftButton")
    end
  end
  error("missing settings button: "..label)
end
local function checkPoint(anchor, x, y)
  local p = card.point
  assert(p[1] == "TOP" and p[2] == UIParent and p[3] == anchor, "wrong alert anchor")
  assert(math.abs(p[4]-x) < 0.001 and math.abs(p[5]-y) < 0.001, "wrong alert position")
end
UI.Set("buffMinutes", 17)
UI.Set("buffWords", custom)
clickOption("測試龍頭提醒")
assert(previews == 1 and card.shown and not UI.IsLiveBuffAlertShown() and not UI.Get("buffAlert"))
assert(card.clamped == true and card.dragButtons[1] == "LeftButton")
assert(card.strata == "FULLSCREEN_DIALOG" or card.strata == "TOOLTIP", "preview behind settings")
checkPoint("TOP", 0, -108)
function card:GetCenter() return 240, 220 end
function card:GetTop() return 300 end
card.scripts.OnDragStart(card, "LeftButton")
now = now + 16
card.scripts.OnUpdate(card)
assert(card.shown, "preview expired during drag")
assert(card.isMoving == true)
card.scripts.OnDragStop(card)
assert(card.isMoving == false)
local pos = assert(MetroGuideDB.set.buffPos)
assert(pos.x == 0.4 and pos.y == 0.75, "expected relative top-center position")
card.scripts.OnClick(card, "LeftButton")
assert(not card.shown)

-- A resolution change must preserve the relative position. Live cards are locked.
function UIParent:GetWidth() return 1200 end
function UIParent:GetHeight() return 800 end
UI.Set("buffAlert", true)
UI.ShowBuffAlert("Real", "義父")
assert(UI.IsLiveBuffAlertShown())
checkPoint("BOTTOMLEFT", 480, 600)
if card.scripts.OnDragStart then card.scripts.OnDragStart(card, "LeftButton") end
assert(card.isMoving == false, "live alert started moving")
if card.scripts.OnDragStop then card.scripts.OnDragStop(card) end
pos = assert(MetroGuideDB.set.buffPos)
assert(pos.x == 0.4 and pos.y == 0.75, "live drag changed saved position")
UI.Set("buffAlert", false)
clickOption("測試龍頭提醒")
assert(previews == 2 and card.shown and not UI.IsLiveBuffAlertShown())
checkPoint("BOTTOMLEFT", 480, 600)
clickOption("重設提醒位置")
assert(MetroGuideDB.set.buffPos == nil)
assert(not UI.Get("buffAlert") and UI.Get("buffMinutes") == 17 and UI.Get("buffWords") == custom)
checkPoint("TOP", 0, -108)
UI.ApplySettings, MG.Refresh = apply, refresh
print("chat-buff position: preview while disabled, drag, resize, live lock and reset passed")
print("chat-buff card: one card, original text, resize, click, refresh, expiry and disable passed")
print("chat-buff options: localized defaults, edit, cancel, hide, empty and reset passed")
print("chat-buff options: level and instance checkboxes, defaults and nine translations passed")
