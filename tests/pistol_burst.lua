-- Run the real burst callbacks with a weapon change between scheduled shots.
local f = assert(io.open(arg[1] or "game/hlvr/scripts/vscripts/novr.lua"))
local source = f:read("*a")
f:close()
local block = assert(source:match('(Convars:RegisterCommand%("%+customattack3".-end, "", 0%))'))
local trigger, model, events, jobs, alive, upgraded
local player, vm = {}, {}
Convars = {RegisterCommand = function(_, _, callback) trigger = callback end}
Entities = {
    GetLocalPlayer = function() return player end,
    FindByClassname = function(_, _, class)
        assert(class == "viewmodel")
        if model then return vm end
    end
}
function vm:GetModelName() return model end
function player:GetHealth() return alive and 100 or 0 end
function player:Attribute_GetIntValue(key, default)
    if key == "pistol_upgrade_burstfire" and upgraded then return 1 end
    return default
end
function player:SetThink(fn, name, delay) jobs[delay] = fn end
function SendToConsole(cmd) events[#events+1] = cmd end
assert(loadstring(block))()
local function start()
    model, events, jobs, alive, upgraded = "v_pistol", {}, {}, true, true
    trigger()
    jobs[0.02]()
end
local function check(shots)
    local expected = {"sk_plr_dmg_pistol 9"}
    for i=1,shots do
        table.insert(expected, "+attack")
        table.insert(expected, "-attack")
    end
    table.insert(expected, "sk_plr_dmg_pistol 7")
    assert(table.concat(events, ",") == table.concat(expected, ","), table.concat(events, ","))
end
for _, nextModel in ipairs({"v_pistol", "v_shotgun", "v_smg", "v_multitool", false}) do
    start()
    model = nextModel
    jobs[0.14]()
    jobs[0.16]()
    model = "v_pistol"
    jobs[0.28]()
    jobs[0.3]()
    check(nextModel == "v_pistol" and 3 or 1)
end
start()
jobs[0.14]()
model = "v_shotgun"
jobs[0.16]()
jobs[0.28]()
jobs[0.3]()
check(2)
start()
alive = false
jobs[0.14]()
jobs[0.16]()
jobs[0.28]()
jobs[0.3]()
check(1)
events, jobs, alive, upgraded = {}, {}, true, false
trigger()
assert(#events == 0 and not next(jobs))
print("Pistol burst checks passed")
