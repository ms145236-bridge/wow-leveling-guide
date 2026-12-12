function CreateFrame() return {RegisterEvent=function() end,SetScript=function() end} end
local ns={}
assert(loadfile("addon/ShengLeveling/Compat.lua"))("ShengLeveling", ns)
local cd=ns.C
local combat=false
function InCombatLockdown() return combat end
function UnitClass() return "Shaman","SHAMAN" end
function GetTime() return 100 end
C_Item={GetItemCount=function() return 1 end}
C_Container={GetItemCooldown=function() assert(not combat);return 50,60 end}
C_SpellBook={IsSpellKnown=function(id) assert(not combat);return id==556 end}
C_Spell={GetSpellCooldown=function() return {startTime=0,duration=0} end}
assert(cd.HearthLeft()==10 and cd.RecallReady())
combat=true
assert(cd.HearthLeft()==10 and not cd.RecallReady())
combat=false
C_Item.GetItemCount=function() return 0 end
assert(cd.HearthLeft()==nil)
print("Cooldown adapters ok")
