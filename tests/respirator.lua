-- Exercise the delayed activation block with the mask present and absent.
local file = assert(io.open(arg[1] or "game/hlvr/scripts/vscripts/novr.lua"))
local source = file:read("*a")
file:close()
local block = assert(source:match('SendToConsole%("sv_gravity 500"%)%s*(.-)%s*end, "SetGameUIState"'))
local activate = assert(loadstring(block))
function GetMapName() return "a3_distillery" end
local mask, commands
Entities = {FindByName = function(_, _, name)
    if name == "respirator_viewmodel" then return mask end
end}
function SendToConsole(command) commands[#commands+1] = command end
for _, equipped in ipairs({true, true, false, false, true}) do
    mask = equipped and {} or nil
    commands = {}
    activate()
    local aliases, cough, covered = {}, nil, nil
    for _, command in ipairs(commands) do
        local key, body = command:match('^alias ([+-]covermouth) "(.*)"$')
        if key then aliases[key] = body end
        local action = aliases[command] or command
        if not key then
            cough = action:match("suppresscough (%d)") or cough
            if action:find("OnPlayerCoverMouth") then covered = true end
            if action:find("OnPlayerUncoverMouth") then covered = false end
        end
    end
    assert(cough == (equipped and "1" or "0"), "incorrect cough state")
    assert(covered == equipped, "incorrect proxy state")
    for _, key in ipairs({"+covermouth", "-covermouth"}) do
        assert(aliases[key] and (aliases[key] == "") == equipped)
    end
end
print("Respirator activation checks passed")
