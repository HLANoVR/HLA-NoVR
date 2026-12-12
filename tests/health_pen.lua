-- Run the real pickup branch and pocket helpers against a small player fixture.
local function read(name)
    local f = assert(io.open((arg[1] or "game/hlvr/scripts/vscripts") .. "/" .. name))
    local data = f:read("*a")
    f:close()
    return data
end
local pockets = read("wristpockets.lua")
local slots = assert(pockets:match("(local function GetFreePocketSlot.-)local function ErasePocketSlot"))
local store = assert(pockets:match("(function WristPockets_PickUpHealthPen.-)function WristPockets_PickUpGrenade"))
assert(loadstring(slots .. store))()
local branch = assert(read("useextra.lua"):match('elseif class == "item_healthvial" then(.-)elseif class == "item_hlvr_prop_battery"'))
local pickup = assert(loadstring(branch))
min = math.min
Storage = {SaveBoolean = function() end}
function cvar_getf() return 20 end
function StartSoundEventFromPosition() end
local events, removed, hints
function FireGameEvent(name) assert(name == "item_pickup"); events = events + 1 end
function SendToConsole(cmd)
    if cmd == "ent_fire text_syringe ShowMessage" then hints = hints + 1 end
end
thisEntity = {Kill = function() removed = removed + 1 end}
player = {
    GetHealth = function(self) return self.hp end,
    GetMaxHealth = function() return 100 end,
    SetHealth = function(self, value) self.hp = value end,
    Attribute_GetIntValue = function(self, key, fallback) return self[key] or fallback end,
    Attribute_SetIntValue = function(self, key, value) self[key] = value end,
    SetContextNum = function() end,
    EyePosition = function() end
}
for _, hp in ipairs({100, 95, 85, 60}) do
    for _, first in ipairs({0, 3}) do
        for _, second in ipairs({0, 4}) do
            for shown = 0, 1 do
                player.hp, player.syringe_tutorial_shown = hp, shown
                player.pocketslots_slot1, player.pocketslots_slot2 = first, second
                events, removed, hints = 0, 0, 0
                pickup()
                local full = first ~= 0 and second ~= 0
                local heal = hp < 85 or (full and hp < 100)
                local stash = not full and not heal
                assert(player.hp == (heal and math.min(hp + 20, 100) or hp))
                assert(player.pocketslots_slot1 == (stash and first == 0 and 1 or first))
                assert(player.pocketslots_slot2 == (stash and first ~= 0 and 1 or second))
                assert(events == ((heal or stash) and 1 or 0) and events == removed)
                assert(hints == (stash and shown == 0 and 1 or 0))
            end
        end
    end
end
print("Health pen checks passed for 32 combinations")
