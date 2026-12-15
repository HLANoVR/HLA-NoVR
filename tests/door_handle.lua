-- Run from the repository root with lua5.1 tests/door_handle.lua.
local file = assert(io.open("game/hlvr/scripts/vscripts/useextra.lua"))
local source = file:read("*a"):gsub("\r\n", "\n")
file:close()
local block = assert(source:match('if vlua.find%(model, "doorhandle"%) then.-\nend\n'))
local run = assert(loadstring(block))
local function door()
    return {GetClassname=function() return "prop_door_rotating_physics" end,
            GetAbsOrigin=function() return 0 end}
end
local bedroom, bathroom = door(), door()
local function check(parent, nearest, expected)
    local calls = 0
    setfenv(run, {
        vlua={find=string.find}, model="doorhandle",
        IsValidEntity=function(e) return e and not e.deleted end,
        thisEntity={GetMoveParent=function() return parent end, GetOrigin=function() return 1 end},
        Entities={FindByClassnameNearest=function(_, class, pos, radius)
            if class=="func_brush" then return nil end
            assert(pos==1 and radius==60)
            return nearest
        end},
        DoEntFireByInstanceHandle=function(target, action)
            assert(target==expected and action=="Use")
            calls=calls+1
        end,
    })
    run()
    assert(calls==(expected and 1 or 0))
end
check(bedroom, bathroom, bedroom)
check(bathroom, bedroom, bathroom)
check(nil, bathroom, bathroom)
check({deleted=true}, bedroom, bedroom)
check({GetClassname=function() return "prop_dynamic" end}, bedroom, bedroom)
check(nil, nil, nil)
print("Door handle routing passed")
