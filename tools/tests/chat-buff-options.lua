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
function methods:GetStringWidth() return 80 end
function methods:GetStringHeight() return self.value:len() > 50 and 60 or 16 end
function methods:SetHeight(h) self.height = h end
function methods:Show() self.shown = true end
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
UI.InitDefaults()
UI.CreateOptions()
UI.RefreshOptions()
assert(UI.Get("buffAlert") and editor.value:find("義父") and editor.value:find("龙头"))
assert(onMinutes and UI.Get("buffMinutes") == 60)
local apply, refresh = UI.ApplySettings, MG.Refresh
UI.ApplySettings, MG.Refresh = noop, noop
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
print("chat-buff card: one card, original text, resize, click, refresh, expiry and disable passed")
print("chat-buff options: localized defaults, edit, cancel, hide, empty and reset passed")
