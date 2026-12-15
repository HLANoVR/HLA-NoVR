local file = assert(io.open(arg[1] or "game/hlvr/scripts/vscripts/novr.lua"))
local source = file:read("*a")
file:close()
local _, count = source:gsub('"lift_button_box_cable_target"', '')
assert(count == 1, "expected exactly one target cleanup")
local listener = assert(source:match("(changelevel_ev = ListenToGameEvent%('change_level_activated'.-\n    end, nil%))"))
local map, objects, calls, callback
function ListenToGameEvent(event, fn)
    assert(event == "change_level_activated")
    callback = fn
end
function GetMapName() return map end
function SendToConsole(cmd) assert(cmd == "r_drawvgui 0"); table.insert(calls, "gui") end
function IsValidEntity(obj) return obj and not obj.removed end
Entities = {}
function Entities:FindByName(start, name)
    assert(not start and map == "a4_c17_water_tower")
    return objects[name]
end
local function part(class, label)
    return {
        GetClassname = function() return class end,
        Kill = function(self)
            assert(not self.removed)
            self.removed = true
            table.insert(calls, label)
        end
    }
end
local function expect(result)
    calls = {}
    callback({})
    assert(table.concat(calls, ",") == result, table.concat(calls, ","))
end
assert(loadstring(listener))()
map = "a4_c17_parking_garage"
objects = {lift_button_box_cable=part("info_particle_system", "effect"),
           lift_button_box_cable_target=part("info_particle_target", "target")}
expect("gui")
map = "a4_c17_water_tower"
expect("effect,target,gui")
expect("gui")
objects = {lift_button_box_cable=part("prop_physics", "wrong"),
           lift_button_box_cable_target=part("info_particle_target", "target")}
expect("target,gui")
objects = {lift_button_box_cable=part("info_particle_system", "effect")}
expect("effect,gui")
print("Water Tower transition cleanup passed")
