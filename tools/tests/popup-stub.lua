-- Common WoW frame mocks for the confirmation dialog tests.
local stub
local function makeStub()
  local t = {}
  return setmetatable(t, {
    __index = function() return stub end,
    __call = function() return stub end,
    __add = function() return 0 end, __sub = function() return 0 end, __mul = function() return 0 end,
    __div = function() return 0 end, __unm = function() return 0 end, __concat = function() return "" end,
    __lt = function() return false end, __le = function() return false end,
  })
end
stub = makeStub()
-- Frames: every method call works and returns the stub; scripts and fields set on a frame are kept.
local frames = {}
local frameMeta = {}
frameMeta.__index = function(f, k)
  if k == "Show" then return function(self) rawset(self, "_shown", true) end end
  if k == "Hide" then return function(self) rawset(self, "_shown", false) end end
  if k == "IsShown" then return function(self) return rawget(self, "_shown") == true end end
  if k == "SetText" then return function(self, value) self.value = value end end
  if k == "SetScript" then return function(self, ev, fn) rawset(self, "_on" .. ev, fn) end end
  if k == "GetStringHeight" or k == "GetStringWidth" or k == "GetWidth" or k == "GetHeight" then return function() return 10 end end
  return function() return CreateFrame() end
end
function CreateFrame(_, name)
  local f = setmetatable({}, frameMeta)
  if name then frames[name] = f; _G[name] = f end
  return f
end
UIParent, UISpecialFrames = CreateFrame(), {}
STANDARD_TEXT_FONT = "font"
function InCombatLockdown() return false end
function UnitFactionGroup() return "Alliance" end
function UnitRace() return "NightElf", "NightElf", 4 end
function UnitClass() return "Hunter", "HUNTER" end
function UnitLevel() return 11 end
function wipe(t) for k in pairs(t) do t[k] = nil end end
function hooksecurefunc() end
GetLocale = function() return "zhTW" end
return frames
