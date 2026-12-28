-- Run the real chat listener in isolation, without loading the rest of Core or a client.
local file = assert(io.open("addon/ShengLeveling/Core.lua", "rb"))
local source = file:read("*a")
file:close()
local listener = assert(source:match("%-%- CHAT_BUFF_BEGIN(.-)%-%- CHAT_BUFF_END"),
                        "Cannot locate Core.lua chat buff listener")

local now, messages, alerts, sent = 100, {}, {}, 0
local settings = {buffAlert=true, buffWords=" 龍頭 , 龙头 ， OnY 、 Nef ; 屠龍 ； 交頭 \n Rallying Cry "}
local db = {}
local MG = {db=db}
local channels = {"CHAT_MSG_CHANNEL", "CHAT_MSG_GUILD", "CHAT_MSG_SAY", "CHAT_MSG_YELL"}
local registered, frame, handler = {}
local function outgoing() sent = sent + 1 end
local env = {
  DEFAULT_CHAT_FRAME={AddMessage=function(_, text) messages[#messages+1] = text end},
  MG=MG, UI={Get=function(key) return settings[key] end},
  L=setmetatable({}, {__index=function(_, key) return key end}),
  CreateFrame=function(kind)
    assert(kind == "Frame" and not frame, "expected one independent chat listener")
    frame = {
      RegisterEvent=function(_, event) registered[event] = true end,
      SetScript=function(_, script, fn) assert(script == "OnEvent"); handler = fn end,
    }
    return frame
  end,
  GetTime=function() return now end,
  UnitGUID=function(unit) assert(unit == "player"); return "Player-self" end,
  UIErrorsFrame={AddMessage=function(_, text, r, g, b)
    assert(#text > 0 and r >= 0.9 and g >= 0.6 and b < 0.5, "expected a gold alert")
    alerts[#alerts+1] = text
  end},
  SendChatMessage=outgoing, SendAddonMessage=outgoing,
  C_ChatInfo={SendChatMessage=outgoing, SendAddonMessage=outgoing},
}
env._G = env
setfenv(assert(loadstring(listener)), setmetatable(env, {__index=_G}))()
assert(handler, "missing OnEvent")
for _, event in ipairs(channels) do assert(registered[event], event) end
for event in pairs(registered) do
  assert(event == channels[1] or event == channels[2] or event == channels[3] or event == channels[4],
         "unexpected chat subscription: "..event)
end

local function chat(channel, text, expected, guid)
  local count = #messages + (expected and 1 or 0)
  -- The GUID is argument 12 including the message itself. Argument 11 is the line ID.
  handler(frame, channels[channel], text, "Speaker", "", "", "", "", 0, 1, "", 0, 123, guid or "Player-other")
  assert(#messages == count and #alerts == count, channels[channel].." / "..text)
  if expected then
    assert(messages[count]:lower():find("["..expected:lower().."]", 1, true), "missing keyword: "..expected)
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
env.issecretvalue = function(value) return value == "龍頭 secret" end
chat(3, "龍頭 secret")
env.issecretvalue = nil
env.canaccessvalue = function(value) return value ~= "龍頭 restricted" end
chat(4, "龍頭 restricted")
env.canaccessvalue = nil

chat(1, "準備交|cffff8000|Hitem:123|h[龍頭]|h|r！", "龍頭")
assert(not messages[1]:find("準備交") and not alerts[1]:find("準備交"), "chat copied across tabs")
assert(not messages[1]:find("item:123", 1, true), "link metadata leaked into local chat")
now = now + 59
for i=1,4 do chat(i, "ONY") end
for i, text in ipairs({"龙头", "oNY", "NEF", "屠龍", "交頭", "RALLYING cry"}) do
  now = now + (i == 1 and 1 or 60)
  chat(i % 4 + 1, text, text)
end

now = now + 60
settings.buffWords = "  , , a.b , [100%]  "
chat(2, "龍頭 龙头 ONY")
chat(1, "axb")
chat(1, "A.B!", "a.b")
now = now + 60
chat(4, "[100%] now", "[100%]")
settings.buffWords = "義父"
chat(1, "義父五分鐘後交")
now = now + 60
chat(2, "義父五分鐘後交", "義父")
assert(not messages[#messages]:find("五分鐘後交") and not alerts[#alerts]:find("五分鐘後交"))
now = now + 60
settings.buffWords = ""
chat(3, "A.B 龍頭")
settings.buffWords = "  , ；\n、 "
chat(3, "anything")
print("chat-buff: multilingual keywords, clean text, shared cooldown and privacy passed")
