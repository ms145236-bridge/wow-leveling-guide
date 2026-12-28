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
MG.C.RegisterOptions, MG.C.Slider, MG.C.SliderSet = noop, widget, noop
UI.InitDefaults()
UI.CreateOptions()
UI.RefreshOptions()
assert(UI.Get("buffAlert") and editor.value:find("義父") and editor.value:find("龙头"))
local default = editor.value
local key = "龍頭、義父、掛頭、奈法頭、公主頭、屠龍者的咆哮"
local groups = {zhTW=key}
for locale, strings in pairs(MG.Locales) do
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
print("chat-buff options: localized defaults, edit, cancel, hide, empty and reset passed")
