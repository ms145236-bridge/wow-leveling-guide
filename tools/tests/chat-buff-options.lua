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
for _, lang in ipairs({"zhCN","enUS","esES","esMX","deDE","frFR","koKR","ruRU","ptBR"}) do load("Locales/"..lang) end
load("Compat")
load("UI")
local UI = MG.UI
MG.C.RegisterOptions, MG.C.Slider, MG.C.SliderSet = noop, widget, noop
UI.InitDefaults()
UI.CreateOptions()
UI.RefreshOptions()
assert(UI.Get("buffAlert") and editor.value:find("義父") and editor.value:find("龙头"))
local default = editor.value
for locale, strings in pairs(MG.Locales) do
  MG.SetLang(locale)
  UI.RefreshOptions()
  assert(strings[default] and editor.value == strings[default], locale)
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
for _, w in ipairs(widgets) do
  if w.kind == "Button" and w.parent == editor.parent then w.scripts.OnClick(w) end
end
assert(editor.value == default and MetroGuideDB.set.buffWords == nil)
print("chat-buff options: localized defaults, edit, cancel, hide, empty and reset passed")
