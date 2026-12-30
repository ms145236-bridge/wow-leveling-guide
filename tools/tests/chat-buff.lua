-- Run the real chat listener in isolation, without loading the rest of Core or a client.
local file = assert(io.open("addon/ShengLeveling/Core.lua", "rb"))
local source = file:read("*a")
file:close()
local listener = assert(source:match("%-%- CHAT_BUFF_BEGIN(.-)%-%- CHAT_BUFF_END"),
                        "Cannot locate Core.lua chat buff listener")

local alerts, sent = {}, 0
local settings = {buffAlert=true, buffMinutes=60, buffWords=" 龍頭 , 龙头 ， OnY 、 Nef ; 屠龍 ； 交頭 \n Rallying Cry "}
local db = {}
local MG = {db=db}
local channels = {"CHAT_MSG_CHANNEL", "CHAT_MSG_GUILD", "CHAT_MSG_SAY", "CHAT_MSG_YELL"}
local zoneEvents = {"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA"}
local level, instance, grouped = 59, "none", false
local registered, frame, handler, auraUnit = {}
local shown
local function outgoing() sent = sent + 1 end
local function card(notice, plain, preview)
  assert(type(notice) == "string" and notice ~= "", "missing alert title")
  assert(type(plain) == "string" and not plain:find("[|%c]"), "unsafe quoted text")
  shown = {notice=notice, plain=plain, preview=preview}
  alerts[#alerts+1] = shown
end
local function live() return shown and not shown.preview end
local function dismiss() shown = nil end
local env = {
  DEFAULT_CHAT_FRAME={AddMessage=function() error("chat copied across tabs") end},
  UIErrorsFrame={AddMessage=function() error("duplicate alert outside the card") end},
  MG=MG, UI={Get=function(key) return settings[key] end, ShowBuffAlert=card,
             IsLiveBuffAlertShown=live, HideBuffAlert=dismiss},
  L=setmetatable({}, {__index=function(_, key) return key end}),
  CreateFrame=function(kind)
    assert(kind == "Frame" and not frame, "expected one independent chat listener")
    frame = {
      RegisterEvent=function(_, event) registered[event] = true end,
      RegisterUnitEvent=function(_, event, unit)
        assert(event == "UNIT_AURA" and unit == "player")
        auraUnit = unit
      end,
      SetScript=function(_, script, fn) assert(script == "OnEvent"); handler = fn end,
    }
    return frame
  end,
  GetTime=function() return 100 end, -- all messages arrive in the same second
  UnitLevel=function(unit) assert(unit == "player"); return level end,
  IsInInstance=function() return instance ~= "none", instance end,
  IsInGroup=function() return grouped end,
  UnitGUID=function(unit) assert(unit == "player"); return "Player-self" end,
  SendChatMessage=outgoing, SendAddonMessage=outgoing,
  C_ChatInfo={SendChatMessage=outgoing, SendAddonMessage=outgoing},
}
env._G = env
setfenv(assert(loadstring(listener)), setmetatable(env, {__index=_G}))()
assert(handler, "missing OnEvent")
assert(auraUnit == "player", "missing player aura listener")
local expectedEvents = {PLAYER_LEVEL_UP=true}
for _, event in ipairs(channels) do expectedEvents[event] = true end
for _, event in ipairs(zoneEvents) do expectedEvents[event] = true end
for event in pairs(expectedEvents) do assert(registered[event], "missing listener: "..event) end
for event in pairs(registered) do
  assert(expectedEvents[event], "unexpected chat subscription: "..event)
end

local function chat(channel, text, expected, guid)
  local count = #alerts + (expected and 1 or 0)
  -- The GUID is argument 12 including the message itself. Argument 11 is the line ID.
  handler(frame, channels[channel], text, "Speaker", "", "", "", "", 0, 1, "", 0, 123, guid or "Player-other")
  assert(#alerts == count, (MG.uiLoc or "custom").." / "..channels[channel].." / "..text)
  if expected then
    assert(live(), "expected a live card")
    assert(alerts[count].notice == env.L["可能有人要放龍頭，留意時間回主城吃 Buff！"])
    assert(alerts[count].plain == expected, "expected quote: "..expected..", got: "..alerts[count].plain)
  end
  assert(not next(db) and sent == 0, "chat must not be saved or forwarded")
end

MG.db = nil
chat(1, "龍頭")
MG.db, settings.buffAlert = db, false
chat(1, "龍頭")
settings.buffAlert = true
chat(1, "龍頭", nil, "Player-self")
chat(2, "商人 |Hplayer:Ony:1|h[玩家]|h")
env.issecretvalue = function(value) return value == "龍頭 secret" or value == "secret-guid" end
chat(3, "龍頭 secret")
chat(1, "龍頭", nil, "secret-guid")
env.issecretvalue = nil
env.canaccessvalue = function(value) return value ~= "龍頭 restricted" end
chat(4, "龍頭 restricted")
env.canaccessvalue = nil

chat(1, "21:30 準備交|cffff8000|Hitem:123|h[龍頭]|h|r！", "21:30 準備交[龍頭]！")
chat(2, "|Tsecret:0|t|Ahidden:10:10|a|Kname|k改成 21:45 交龍頭", "改成 21:45 交龍頭")
for i=1,4 do chat(i, "ONY", "ONY") end
for i, text in ipairs({"龙头", "oNY", "NEF", "屠龍", "交頭", "RALLYING cry"}) do
  chat(i % 4 + 1, text, text)
end

settings.buffWords = "  , , a.b , [100%]  "
chat(2, "龍頭 龙头 ONY")
chat(1, "axb")
chat(1, "A.B!", "A.B!")
chat(4, "[100%] now", "[100%] now")
settings.buffWords = "義父"
chat(1, "義父五分鐘後交", "義父五分鐘後交")
chat(2, "義父五分鐘後交", "義父五分鐘後交")

-- At GetTime() == 100, expiry 3700 is exactly 60 minutes away.
local auras = {[16609]={spellId=16609, expirationTime=7300}}
local function auraChanged() handler(frame, "UNIT_AURA", "player", {}) end
local function byID(id) return auras[id] end
env.C_UnitAuras = {GetPlayerAuraBySpellID=byID}
for _, id in ipairs({22888, 1304452, 355363}) do
  chat(1, "義父要交了", "義父要交了")
  auraChanged()
  assert(live(), "unrelated buff hid the alert")
  auras[id] = {spellId=id, expirationTime=7300, duration=7200}
  auraChanged()
  assert(not shown, "new dragon buff must dismiss the live alert: "..id)
  for channel=1,4 do chat(channel, "謝謝義父") end
  auras[id].expirationTime = 3701
  chat(1, "謝謝義父")
  for _, expiry in ipairs({3700, 3699, 100, 99}) do
    auras[id].expirationTime = expiry
    chat(2, "義父", "義父")
  end
  settings.buffMinutes = 30
  auras[id].expirationTime = 1901
  chat(1, "謝謝義父")
  auras[id].expirationTime = 1900
  chat(1, "義父", "義父")
  settings.buffMinutes = 0
  auras[id].expirationTime = 101
  chat(1, "謝謝義父")
  auras[id].expirationTime = 100
  chat(1, "義父", "義父")
  settings.buffMinutes = 120
  auras[id].expirationTime = 7300
  chat(1, "義父", "義父")
  auraChanged()
  assert(live(), "a full two-hour buff should be allowed at 120 minutes")
  settings.buffMinutes = 60
  chat(1, "謝謝義父")
  auras[id] = nil
  auraChanged()
  chat(1, "義父", "義父")
end
-- Unreadable aura data cannot establish a long remaining duration.
auras[22888] = {spellId=22888, duration=7200}
chat(1, "義父", "義父")
auras[22888].expirationTime = 7300
env.issecretvalue = function(value) return value == 7300 end
chat(1, "義父", "義父")
env.issecretvalue = nil
env.canaccessvalue = function(value) return value ~= auras[22888] end
chat(1, "義父", "義父")
env.canaccessvalue = nil
env.C_UnitAuras.GetPlayerAuraBySpellID = function() error("restricted aura API") end
chat(1, "義父", "義父")
env.C_UnitAuras = nil
chat(1, "義父", "義父")
settings.buffWords = ""
chat(3, "A.B 龍頭")
settings.buffWords = "  , ；\n、 "
chat(3, "anything")

-- Feed the listener the real defaults, including after switching the UI language.
MetroGuideDB = {}
local function noop() end
function CreateFrame() return {RegisterEvent=noop, SetScript=noop} end
local function loadAddon(name)
  assert(loadfile("addon/ShengLeveling/"..name..".lua"))("ShengLeveling", MG)
end
local locales = {"zhTW","zhCN","enUS","esES","esMX","deDE","frFR","koKR","ruRU","ptBR"}
for _, locale in ipairs(locales) do
  if locale ~= "zhTW" then loadAddon("Locales/"..locale) end
end
loadAddon("Compat")
loadAddon("UI")
env.UI, env.L = MG.UI, MG.L
env.UI.ShowBuffAlert = card
env.UI.IsLiveBuffAlertShown, env.UI.HideBuffAlert = live, dismiss
for _, locale in ipairs(locales) do
  MG.SetLang(locale)
  chat(1, "Ony LFM")
  chat(2, "Nef 20/40")
  chat(3, "黑龍徵補")
  for _, word in ipairs({"龍頭","義父","掛頭","龙头","义父","挂头","Dropping Ony","Onybuff",
                        "tête Ony","cabeza de Onyxia","cabeça da Onyxia","cabeça de Onyxia","Rallying Cry","오닉버프","голову Они"}) do
    chat(1, word, word)
  end
  chat(4, "ГОЛОВУ ОНИ", "ГОЛОВУ ОНИ")
  chat(2, "TÊTE ONY", "TÊTE ONY")
end
MG.SetLang("zhTW")
-- Use real defaults and no aura. Group membership alone must not mute outdoor chat.
assert(MG.UI.Get("buffMuteMax") == true and MG.UI.Get("buffMuteInstance") == true)
grouped = true
chat(1, "野外龍頭", "野外龍頭")
handler(frame, "PLAYER_LEVEL_UP", 59)
assert(live(), "a level below 60 dismissed the alert")
for i, event in ipairs(zoneEvents) do
  handler(frame, event)
  assert(live(), event.." muted an outdoor group")
  instance = i == 1 and "party" or "raid"
  handler(frame, event)
  assert(not shown, event.." did not dismiss an alert in "..instance)
  chat(2, "副本龍頭")
  MG.UI.Set("buffMuteInstance", false)
  chat(2, "副本龍頭", "副本龍頭")
  handler(frame, event)
  assert(live(), event.." ignored the instance opt-out")
  MG.UI.Reset("buffMuteInstance")
  assert(not shown, "restoring the instance filter left the live alert open")
  instance = "none"
  handler(frame, event)
  chat(1, "野外龍頭", "野外龍頭")
end
grouped, level = false, 60
env.GetMaxPlayerLevel = function() return 70 end
chat(1, "未滿等龍頭", "未滿等龍頭")
env.GetMaxPlayerLevel = function() return 0 end
dismiss()
chat(1, "等級上限暫缺龍頭")
env.GetMaxPlayerLevel = function() return 60 end
chat(3, "滿等龍頭")
MG.UI.Set("buffMuteMax", false)
chat(3, "滿等龍頭", "滿等龍頭")
instance = "party"
chat(3, "仍在副本龍頭")
MG.UI.Set("buffMuteInstance", false)
chat(3, "兩項取消龍頭", "兩項取消龍頭")
MG.UI.Reset("buffMuteMax")
assert(not shown, "restoring the level filter left the live alert open")
chat(3, "仍然滿等龍頭")
MG.UI.Reset("buffMuteInstance")
instance, level = "none", 59

-- Run the registered /slv entry point with the same UI settings and matcher.
env.SlashCmdList = {}
setfenv(assert(loadstring(source:match("(SlashCmdList%.METROGUIDE = function.*)") or error("missing slash command"))), env)()
local slash = env.SlashCmdList.METROGUIDE
local miss
MG.msg = function(text) miss = text end
local count = #alerts
slash("bufftest")
assert(#alerts == count+1 and alerts[#alerts].notice:find("[測試]", 1, true) and alerts[#alerts].plain == "龍頭")
slash("bufftest 義父五分鐘後交頭")
assert(#alerts == count+2 and alerts[#alerts].plain == "義父五分鐘後交頭")
slash("bufftest Ony LFM")
assert(#alerts == count+2 and miss == "沒有符合的龍頭關鍵字。")
miss = nil
slash("  BUFFTEST   |Hplayer:龍頭:1|h[玩家]|h   ")
assert(#alerts == count+2 and miss == "沒有符合的龍頭關鍵字。", "hidden link matched")
slash("bufftest |Hitem:123|h[龍頭]|h")
assert(#alerts == count+3 and alerts[#alerts].plain == "[龍頭]")
chat(2, "龍頭", "龍頭")
slash("BUFFTEST DROPPING ONY in 5")
assert(alerts[#alerts].plain == "DROPPING ONY in 5")
chat(1, "義父", "義父")
env.C_UnitAuras = {GetPlayerAuraBySpellID=byID}
chat(1, "謝謝義父")
slash("bufftest 謝謝義父")
assert(shown and shown.preview == true and shown.plain == "謝謝義父")
auraChanged()
assert(shown and shown.preview, "player aura updates must not dismiss previews")
chat(2, "謝謝義父")
assert(shown and shown.preview, "a suppressed chat match dismissed a preview")
env.C_UnitAuras = nil
chat(1, "升級前龍頭", "升級前龍頭")
-- UnitLevel still reports 59 when the level-up event arrives.
handler(frame, "PLAYER_LEVEL_UP", 60)
assert(not shown, "level-up event did not dismiss the live alert before UnitLevel updated")
chat(1, "剛升滿等龍頭")
level, instance = 60, "raid"
slash("bufftest 滿等副本龍頭")
assert(shown and shown.preview and shown.plain == "滿等副本龍頭")
local preview = shown
handler(frame, "PLAYER_LEVEL_UP", 60)
for _, event in ipairs(zoneEvents) do handler(frame, event) end
chat(1, "滿等副本龍頭")
assert(shown == preview, "level or instance filtering dismissed a manual preview")
MG.UI.Set("buffWords", "")
MG.UI.Set("buffAlert", false)
slash("bufftest")
assert(alerts[#alerts].notice:find("[測試]", 1, true) and alerts[#alerts].plain == "")
assert(not next(db) and sent == 0)
assert(not MG.UI.Get("buffAlert") and MG.UI.Get("buffWords") == "")
print("chat-buff: cross-language defaults, recruitment exclusions, clean quotes, no cooldown and privacy passed")
print("chat-buff: level, instance, independent opt-outs, live dismissal and preview passed")
