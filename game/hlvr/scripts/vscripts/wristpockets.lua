require "storage"
require "bindings" -- Moved to bindings file: USE_HEALTHPEN, DROP_ITEM
DoIncludeScript("novr_config.lua", nil)

-- Fake Wrist Pockets, by Hypercycle

-- starts from 1
local itemsClasses = { "item_healthvial", "item_hlvr_grenade_frag", "item_hlvr_prop_battery", "prop_physics", "item_hlvr_health_station_vial", "prop_reviver_heart", "item_hlvr_grenade_xen" }

--local itemsStrings = { "[z] He", "[x] Gr", "[c] Ba", "[c] It", "[c] Vi", "[c] Rv", "[c] Xe" } -- legacy
local itemsStrings = { "$", "^", "*", "<", "'", "|", "~" } -- font wristpockets
if STEAM_DECK then
    itemsStrings = { "HP", "GR", "BA", "OB", "HV", "RH", "XG" } -- steam deck/linux
end
--local itemsStrings = { "f", "l", "h", "j", "g", "i" } -- font alyxhl2
-- font:
-- $ - Health Pen
-- ^ - Grenade
-- * - Battery,
-- < - Item (prop_physics) (Is bottle icon correct?)
-- ' - Health Station Vial
-- | - Reviver's Heart
-- ~ - Xen Grenade

--local itemsUniqueStrings = { "[c] Vo", "[c] Ca"  } -- legacy
local itemsUniqueStrings = { "<", ">"  } -- font wristpockets
if STEAM_DECK then  
    itemsUniqueStrings = { "BO", "KC"  } -- steam deck/linux
end
--local itemsUniqueStrings = { "j", "k"  } -- font alyxhl2
-- < - Bottle
-- > - Keycard

-- pocketslots_slot1-2 values:
-- 0 - Empty, 1 - Health Pen, 2 - Grenade, 3 - Battery, 4 - Item (prop_physics), 5 - Health Station Vial, 6 - Reviver's Heart, 7 - Xen Grenade

function WristPockets_StartupPreparations()
    SendToConsole("ent_remove text_pocketslots")
    SendToConsole("ent_create game_text { targetname text_pocketslots effect 0 spawnflags 1 color \"236 193 39\" color2 \"0 0 0\" fadein 0 fadeout 0 channel 4 fxtime 0 holdtime 0.11 x 0.162 y -0.030 }")

    -- This is for old savegames and can be removed in future
    SendToConsole("ent_remove text_pocketslots_empty")

    --SendToConsole("sk_max_grenade 1") -- force only 1 grenade on hands
    SendToConsole("bind " .. USE_HEALTHPEN .. " wristpockets_healthpen") -- use health pen
    SendToConsole("bind " .. DROP_ITEM .. " wristpockets_dropitem") -- drop item from one of slots
end

-- set item message for each slot
local function SetSlotItemMsg(slotItemId, slotId)
    local pocketSlotMsg = " "
    if slotItemId == 4 then -- various icons for prop_physics objects
        local objModel = Storage:LoadString("pocketslots_slot" .. slotId .. "_objmodel")
        if objModel == "models/props/distillery/bottle_vodka.vmdl" then
            pocketSlotMsg = itemsUniqueStrings[1]
        elseif objModel == "models/props/misc/keycard_001.vmdl" then
            pocketSlotMsg = itemsUniqueStrings[2]
        end
    elseif slotItemId ~= 0 then
        pocketSlotMsg = itemsStrings[slotItemId]
    end
    return pocketSlotMsg
end

-- update wrist pockets slots on HUD
function WristPockets_UpdateHUD()
    local player = Entities:GetLocalPlayer()
    local textEntity = Entities:FindByName(nil, "text_pocketslots")
    local pocketSlot1Msg = SetSlotItemMsg(player:Attribute_GetIntValue("pocketslots_slot1", 0), 1)
    local pocketSlot2Msg = SetSlotItemMsg(player:Attribute_GetIntValue("pocketslots_slot2", 0), 2)

    DoEntFireByInstanceHandle(textEntity, "SetText", "" .. pocketSlot1Msg .. pocketSlot2Msg .. "", 0, nil, nil)
    DoEntFireByInstanceHandle(textEntity, "Display", "", 0.1, nil, nil)
end

function WristPockets_StartUpdateLoop()
    -- Update wristpockets hud
    local player = Entities:GetLocalPlayer()
    player:SetThink(function()
        WristPockets_UpdateHUD()
        return 0.1
    end, "WristPockets_UpdateLoop", 0)
    print("[WristPockets] Start wrist hud update loop")
end

function WristPockets_StopUpdateLoop()
    -- Stop wristpockets hud update
    local player = Entities:GetLocalPlayer()
    player:StopThink("WristPockets_UpdateLoop")
    print("[WristPockets] Stop wrist hud update loop")
end

Convars:RegisterCommand("wristpockets_startupdateloop" , function()
    WristPockets_StartUpdateLoop()
end, "Start wrist hud update loop", 0)

Convars:RegisterCommand("wristpockets_stopupdateloop" , function()
    WristPockets_StopUpdateLoop()
end, "Stop wrist hud update loop", 0)

local function GetFreePocketSlot(playerEnt)
    if playerEnt:Attribute_GetIntValue("pocketslots_slot1", 0) == 0 then
        return 1
    elseif playerEnt:Attribute_GetIntValue("pocketslots_slot2", 0) == 0 then
        return 2
    end
    return 0 -- no free slots
end

function WristPockets_PlayerHasFreePocketSlot(playerEnt)
    if GetFreePocketSlot(playerEnt) ~= 0 then
        return true
    else
        return false
    end
end

local function ErasePocketSlot(playerEnt, itemSlot)
    if not Storage:LoadBoolean("pocketslots_slot" .. itemSlot .. "_keepacrossmaps") then
        playerEnt:Attribute_SetIntValue("pocketslots_slot" .. itemSlot .. "", 0)
        Storage:SaveString("pocketslots_slot" .. itemSlot .. "_objname", "")
        Storage:SaveString("pocketslots_slot" .. itemSlot .. "_objmodel", "")
        Storage:SaveBoolean("pocketslots_slot" .. itemSlot .. "_keepacrossmaps", false)
        Storage:SaveBoolean("pocketslots_slot" .. itemSlot .. "_keepiteminstance", false)
        Storage:SaveString("pocketslots_slot" .. itemSlot .. "_materialgrouphash", "")
        print("[WristPockets] Item in slot #" .. itemSlot .. " cannot be carried across maps, removed.")
    end
end

function WristPockets_DisableKeepAcrossMaps()
    Storage:SaveBoolean("pocketslots_slot1_keepacrossmaps", false)
    Storage:SaveBoolean("pocketslots_slot2_keepacrossmaps", false)
end

local function PrecacheModels()
    local ent_table = { -- used solution by SoMNst & Epic
        targetname = "novr_precachemodels",
        vscripts = "wristpockets_precache.lua"
    }
    SpawnEntityFromTableAsynchronous("logic_script", ent_table, nil, nil);
end

function WristPockets_CheckPocketItemsOnLoading(playerEnt, saveLoading)
    if playerEnt:Attribute_GetIntValue("pocketslots_slot1", 0) ~= 0 or playerEnt:Attribute_GetIntValue("pocketslots_slot2", 0) ~= 0 then
        if not saveLoading then -- erase teleported items on level change
            ErasePocketSlot(playerEnt, 1)
            ErasePocketSlot(playerEnt, 2)
        end
    end
    PrecacheModels()
end

-- use slot 2 first, it comes as upper slot on HUD
local function GetPocketSlotToUse(slot1ItemId, slot2ItemId, targetItemId)
    if slot2ItemId == targetItemId then
        return 2
    elseif slot1ItemId == targetItemId then
        return 1
    end
    return 0
end

local function GetNonEmptyPocketSlotToUse(slot1ItemId, slot2ItemId)
    if slot2ItemId ~= 0 then
        return 2
    elseif slot1ItemId ~= 0 then
        return 1
    end
    return 0
end

local function GetValuableFirstPocketSlotToUse(slot1ItemId, slot2ItemId)
    if slot2ItemId == 3 or slot2ItemId == 4 or slot2ItemId == 5 or slot2ItemId == 6 then
        return 2
    elseif slot1ItemId == 3 or slot1ItemId == 4 or slot1ItemId == 5 or slot1ItemId == 6 then
        return 1
    elseif slot2ItemId ~= 0 then
        return 2
    elseif slot1ItemId ~= 0 then
        return 1
    end
    return 0
end

-- item actions
function WristPockets_PickUpHealthPen(playerEnt, itemEnt)
    local pocketSlotId = GetFreePocketSlot(playerEnt)
    if pocketSlotId ~= 0 then
        StartSoundEventFromPosition("Inventory.WristPocketGrabItem", playerEnt:EyePosition())
        itemEnt:Kill()
        playerEnt:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "", 1)
        Storage:SaveBoolean("pocketslots_slot" .. pocketSlotId .. "_keepacrossmaps", true)
        print("[WristPockets] Health pen acquired on slot #" .. pocketSlotId .. ".")
    end
end

-- player can store 2 grenades in pockets
function WristPockets_PickUpGrenade(playerEnt, itemEnt)
    local pocketSlotId = GetFreePocketSlot(playerEnt)
    if pocketSlotId ~= 0 then
        --StartSoundEventFromPosition("Inventory.WristPocketGrabItem", playerEnt:EyePosition())
        --itemEnt:Kill()
        playerEnt:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "", 2)
        Storage:SaveBoolean("pocketslots_slot" .. pocketSlotId .. "_keepacrossmaps", true)
        print("[WristPockets] Grenade acquired on slot #" .. pocketSlotId .. ".")
    end
end

function WristPockets_PickUpXenGrenade(playerEnt, itemEnt)
    local pocketSlotId = GetFreePocketSlot(playerEnt)
    if pocketSlotId ~= 0 then
        playerEnt:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "", 7)
        Storage:SaveBoolean("pocketslots_slot" .. pocketSlotId .. "_keepacrossmaps", true) -- keep xen grenades after map change!
        print("[WristPockets] XenGrenade acquired on slot #" .. pocketSlotId .. ".")
    end
end

function WristPockets_PickUpValuableItem(playerEnt, itemEnt)
    local itemClass = itemEnt:GetClassname()
    local itemModel = itemEnt:GetModelName()
    if itemClass == "item_hlvr_prop_battery" or itemModel == "models/props/misc/keycard_001.vmdl" or itemModel == "models/props/distillery/bottle_vodka.vmdl" or itemClass == "item_hlvr_health_station_vial" or itemClass == "prop_reviver_heart" then
        local itemId = 0
        if itemClass == "item_hlvr_prop_battery" then
            itemId = 3
        elseif itemClass == "prop_physics" then -- generic quest item
            itemId = 4
        elseif itemClass == "item_hlvr_health_station_vial" then
            itemId = 5 -- valuable item, but usually without ent name
        elseif itemClass == "prop_reviver_heart" then
            itemId = 6 -- valuable item, but usually without ent name
        end
        local pocketSlotId = GetFreePocketSlot(playerEnt)

        if pocketSlotId ~= 0 and itemId ~= 0 then
            local keepItemInstance = true
            local keepAcrossMaps = false -- save item for later maps, always new instance
            if itemEnt:GetName() == "" then
                keepItemInstance = false -- can't do much with no-name entities
            end
            -- set new instance for keycards in chapter 4
            if itemEnt:GetName() == "control_door_2_key_prop" or itemEnt:GetName() == "control_door_1_key_prop" then
                keepItemInstance = false
            end
            if itemModel == "models/props/distillery/bottle_vodka.vmdl" then
                keepItemInstance = false
                keepAcrossMaps = true
            end
            -- set new instance for health station vials, reviver hearts and batteries
            if itemId == 5 or itemId == 3 or itemId == 6 then
                keepItemInstance = false
                keepAcrossMaps = false
            end

            -- Wrist Pockets Tutorial
            if playerEnt:Attribute_GetIntValue("wristpockets_tutorial_shown", 0) < 3 and itemId ~= 1 then
                playerEnt:Attribute_SetIntValue("wristpockets_tutorial_shown", playerEnt:Attribute_GetIntValue("wristpockets_tutorial_shown", 0) + 1)
                SendToConsole("ent_fire text_wristpockets ShowMessage")
                SendToConsole("snd_sos_start_soundevent Instructor.StartLesson")
            end

            -- Debug
            -- print("-- Valuable item pickup --")
            -- print("Item id: " .. itemId)
            -- print("Item name: " .. itemEnt:GetName())
            -- print("Item model: " .. itemModel)
            -- print("Item class: " .. itemClass)
            -- print("Item material group hash: " .. itemEnt:GetMaterialGroupHash())

            playerEnt:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "", itemId)
            Storage:SaveString("pocketslots_slot" .. pocketSlotId .. "_objname", itemEnt:GetName())
            Storage:SaveString("pocketslots_slot" .. pocketSlotId .. "_objmodel", itemModel)

            -- Store material hash of keycards
            if itemEnt:GetName() == "control_door_2_key_prop" or itemEnt:GetName() == "control_door_1_key_prop" then
                local MaterialGroupHash = itemEnt:GetMaterialGroupHash()
                print(type(MaterialGroupHash))
                -- SaveString because SaveNumber function will not bring the same hash back!
                Storage:SaveString("pocketslots_slot" .. pocketSlotId .. "_materialgrouphash", tostring(MaterialGroupHash))
            else
                Storage:SaveNumber("pocketslots_slot" .. pocketSlotId .. "_materialgrouphash", 0)
            end

            if keepItemInstance then
                itemEnt:DisableMotion() -- put valuable original item very far away, solution by FrostEpex
                itemEnt:SetOrigin(Vector(-15000,-15000,-15000))
            else
                itemEnt:Kill() -- destroy original instance
            end
            Storage:SaveBoolean("pocketslots_slot" .. pocketSlotId .. "_keepiteminstance", keepItemInstance)
            Storage:SaveBoolean("pocketslots_slot" .. pocketSlotId .. "_keepacrossmaps", keepAcrossMaps)

            StartSoundEventFromPosition("Inventory.WristPocketGrabItem", playerEnt:EyePosition())
            print("[WristPockets] Item ID " .. itemId .. " acquired on slot #" .. pocketSlotId .. ".")

            return true
        end
    end
    return false
end

-- console commands for binds
Convars:RegisterCommand("wristpockets_healthpen", function()
    local player = Entities:GetLocalPlayer()
    local slot1ItemId = player:Attribute_GetIntValue("pocketslots_slot1", 0)
    local slot2ItemId = player:Attribute_GetIntValue("pocketslots_slot2", 0)
    if slot1ItemId == 0 and slot2ItemId == 0 then
        print("[WristPockets] Player don't have any health pens on inventory.")
    else
        local pocketSlotId = GetPocketSlotToUse(slot1ItemId, slot2ItemId, 1)
        if pocketSlotId ~= 0 then
            if player:GetHealth() ~= player:GetMaxHealth() then
                player:SetHealth(min(player:GetHealth() + cvar_getf("hlvr_health_vial_amount"), player:GetMaxHealth()))
                StartSoundEventFromPosition("HealthPen.Stab", player:EyePosition())
                StartSoundEventFromPosition("HealthPen.Success01", player:EyePosition())
                StartSoundEventFromPosition("HealthPen.Success02", player:EyePosition())
                player:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "" , 0)
                print("[WristPockets] Health pen has been used from slot #" .. pocketSlotId .. ".")
            else
                StartSoundEventFromPosition("HealthStation.Deny", player:EyePosition())
                print("[WristPockets] Player already is on full health.")
            end
        end
    end
end, "Toggles the inventory health pen, if exists", 0)

function WristPockets_PlayerHasGrenade()
    local player = Entities:GetLocalPlayer()
    local slot1ItemId = player:Attribute_GetIntValue("pocketslots_slot1", 0)
    local slot2ItemId = player:Attribute_GetIntValue("pocketslots_slot2", 0)
    if slot1ItemId == 0 and slot2ItemId == 0 then
        print("[WristPockets] Player don't have any grenades on inventory.")
        return false
    else
        local pocketSlotId = GetPocketSlotToUse(slot1ItemId, slot2ItemId, 2)
        if pocketSlotId ~= 0 then
            print("[WristPockets] Player has grenade in inventory slot #" .. pocketSlotId .. ".")
            return true
        else
            return false
        end
    end
end

function WristPockets_UseGrenade()
    local player = Entities:GetLocalPlayer()
    local slot1ItemId = player:Attribute_GetIntValue("pocketslots_slot1", 0)
    local slot2ItemId = player:Attribute_GetIntValue("pocketslots_slot2", 0)
    if slot1ItemId == 0 and slot2ItemId == 0 then
        print("[WristPockets] Player don't have any grenades on inventory.")
        return false
    else
        local pocketSlotId = GetPocketSlotToUse(slot1ItemId, slot2ItemId, 2)
        if pocketSlotId ~= 0 then
            player:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "" , 0)
            --local viewmodel = Entities:FindByClassname(nil, "viewmodel")
            --viewmodel:RemoveEffects(32)
            --StartSoundEventFromPosition("Inventory.DepositItem", player:EyePosition())
            print("[WristPockets] Grenade has been used from slot #" .. pocketSlotId .. ".")
            return true
        else
            return false
        end
    end
end

function WristPockets_PlayerHasXenGrenade()
    local player = Entities:GetLocalPlayer()
    local slot1ItemId = player:Attribute_GetIntValue("pocketslots_slot1", 0)
    local slot2ItemId = player:Attribute_GetIntValue("pocketslots_slot2", 0)
    if slot1ItemId == 0 and slot2ItemId == 0 then
        print("[WristPockets] Player don't have any xen grenades on inventory.")
        return false
    else
        local pocketSlotId = GetPocketSlotToUse(slot1ItemId, slot2ItemId, 7)
        if pocketSlotId ~= 0 then
            print("[WristPockets] Player has xen grenade in inventory slot #" .. pocketSlotId .. ".")
            return true
        else
            return false
        end
    end
end

function WristPockets_UseXenGrenade()
    local player = Entities:GetLocalPlayer()
    local slot1ItemId = player:Attribute_GetIntValue("pocketslots_slot1", 0)
    local slot2ItemId = player:Attribute_GetIntValue("pocketslots_slot2", 0)
    if slot1ItemId == 0 and slot2ItemId == 0 then
        print("[WristPockets] Player don't have any xen grenades on inventory.")
        return false
    else
        local pocketSlotId = GetPocketSlotToUse(slot1ItemId, slot2ItemId, 7)
        if pocketSlotId ~= 0 then
            player:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "" , 0)
            -- StartSoundEventFromPosition("Inventory.DepositItem", player:EyePosition())
            print("[WristPockets] Xen grenade has been used from slot #" .. pocketSlotId .. ".")
            return true
        else
            return false
        end
    end
end

-- Hotel basement heart socket
local pendingHotelHeart
local function tryHotelHeartSocket(player)
    if GetMapName() ~= "a3_hotel_lobby_basement" then return false end
    if IsValidEntity(pendingHotelHeart) then return true end
    local slot
    for index = 1, 2 do
        if player:Attribute_GetIntValue("pocketslots_slot" .. index, 0) == 6 then
            slot = "pocketslots_slot" .. index
            break
        end
    end
    if not slot then return false end

    local post = Entities:FindByName(nil, "12_3451_mesh_power_unit")
    local seat = Entities:FindByName(nil, "12_3451_powerunit_teleport_point_reviver")
    if not post or not seat then return false end
    local eye = player:EyePosition()
    local position = seat:GetOrigin()
    if VectorDistanceSq(eye, position) > 64 * 64 then return false end
    local trace = {
        startpos = eye,
        endpos = eye + RotatePosition(Vector(0, 0, 0), player:EyeAngles(), Vector(64, 0, 0)),
        ignore = player, mask = 33636363
    }
    TraceLine(trace)
    if trace.enthit ~= post then return false end

    if not post:GetGraphParameter("bPlayerNear") or post:GetGraphParameter("bGrabReviver") then
        StartSoundEventFromPosition("PlayerTeleport.Fail", eye)
        return true
    end

    -- Native Use would pick the heart up again. Let the proximity sensor
    -- deliver the actual heart as activator to the stock insertion relay.
    local angle = seat:GetAngles()
    local heart = SpawnEntityFromTableSynchronous("prop_reviver_heart", {
        targetname = Storage:LoadString(slot .. "_objname"),
        model = Storage:LoadString(slot .. "_objmodel"),
        origin = string.format("%f %f %f", position.x, position.y, position.z),
        angles = string.format("%f %f %f", angle.x, angle.y, angle.z)
    })
    if not IsValidEntity(heart) then return true end
    heart:Attribute_SetIntValue("no_pick_up", 1)
    pendingHotelHeart = heart
    local checks = 0
    player:SetThink(function()
        if IsValidEntity(heart) and IsValidEntity(post) and heart:GetMoveParent() == post then
            player:Attribute_SetIntValue(slot, 0)
            Storage:SaveString(slot .. "_objname", "")
            Storage:SaveString(slot .. "_objmodel", "")
            Storage:SaveString(slot .. "_materialgrouphash", "")
            Storage:SaveBoolean(slot .. "_keepacrossmaps", false)
            Storage:SaveBoolean(slot .. "_keepiteminstance", false)
            pendingHotelHeart = nil
            print("[WristPockets] Heart seated in the Hotel basement socket.")
            return
        end
        checks = checks + 1
        if checks < 10 then return 0.05 end
        if IsValidEntity(heart) then heart:Kill() end
        pendingHotelHeart = nil
        StartSoundEventFromPosition("PlayerTeleport.Fail", eye)
    end, "WatchHotelHeartInsertion", 0.05)
    return true
end

Convars:RegisterCommand("wristpockets_dropitem", function()
    local player = Entities:GetLocalPlayer()
    if tryHotelHeartSocket(player) then return end
    local slot1ItemId = player:Attribute_GetIntValue("pocketslots_slot1", 0)
    local slot2ItemId = player:Attribute_GetIntValue("pocketslots_slot2", 0)
    if slot1ItemId == 0 and slot2ItemId == 0 then
        print("[WristPockets] Player don't have any items to drop.")
    else
        local pocketSlotId = GetValuableFirstPocketSlotToUse(slot1ItemId, slot2ItemId) --GetNonEmptyPocketSlotToUse(slot1ItemId, slot2ItemId)
        if pocketSlotId ~= 0 then
            local itemTypeId = player:Attribute_GetIntValue("pocketslots_slot" .. pocketSlotId .. "", 0)
            local player_ang = player:EyeAngles()
            local startVector = player:EyePosition()
            local traceTable =
            {
                startpos = startVector;
                endpos = startVector + RotatePosition(Vector(0,0,0), player_ang, Vector(40, 0, 0));
                ignore = player;
                mask = 33636363
            }
            TraceLine(traceTable)

            if traceTable.hit then -- TODO: under certain angle you still can drop item into wall
                local model = traceTable.enthit:GetModelName()
                if model == "models/props_combine/combine_battery/combine_battery_post.vmdl" or model == "models/props_combine/health_charger/combine_health_charger_guage.vmdl" then
                    print("[WristPockets] Tried to insert item.")
                    traceTable.pos = traceTable.pos - (traceTable.pos - player:EyePosition()):Normalized() * 5
                else
                    SendToConsole("snd_sos_start_soundevent PlayerTeleport.Fail")
                    print("[WristPockets] Cannot drop item - too close to obstacle.")
                    return
                end
            end

            if itemTypeId == 3 or itemTypeId == 4 or itemTypeId == 5 or itemTypeId == 6 then
                local entName = Storage:LoadString("pocketslots_slot" .. pocketSlotId .. "_objname")
                local keepItemInstance = Storage:LoadBoolean("pocketslots_slot" .. pocketSlotId .. "_keepiteminstance")
                -- if entName ~= "" and not Storage:LoadBoolean("pocketslots_slot" .. pocketSlotId .. "_keepacrossmaps") then
                if entName ~= "" and keepItemInstance then
                    ent = Entities:FindByName(nil, entName)
                    ent:EnableMotion() -- put item back from void, solution by FrostEpex
                    ent:SetOrigin(traceTable.pos)
                    ent:SetAngles(0,player_ang.y,0)
                    ent:ApplyAbsVelocityImpulse(-GetPhysVelocity(ent))
                else
                    ent = SpawnEntityFromTableSynchronous(itemsClasses[itemTypeId], { ["origin"]= traceTable.pos.x .. " " .. traceTable.pos.y .. " " .. traceTable.pos.z, ["angles"]= player_ang, ["targetname"]= Storage:LoadString("pocketslots_slot" .. pocketSlotId .. "_objname"), ["model"]= Storage:LoadString("pocketslots_slot" .. pocketSlotId .. "_objmodel") })
                    -- special treatment for the materials of keycards in chapter 4
                    if entName == "control_door_2_key_prop" or entName == "control_door_1_key_prop" then
                        local MaterialGroupHash = Storage:LoadString("pocketslots_slot" .. pocketSlotId .. "_materialgrouphash")
                        ent:SetMaterialGroupHash(tonumber(MaterialGroupHash))
                    end
                end
                -- Debug
                -- local debug_objname = Storage:LoadString("pocketslots_slot" .. pocketSlotId .. "_objname")
                -- local debug_objmodel = Storage:LoadString("pocketslots_slot" .. pocketSlotId .. "_objmodel")
                -- print("Drop item name: " .. debug_objname )
                -- print("Drop item model: " .. debug_objmodel )
                -- local debug_entname = ent:GetName()
                -- print("Drop ent name: " .. debug_entname )

                StartSoundEventFromPosition("Inventory.DepositItem", player:EyePosition())

                Storage:SaveString("pocketslots_slot" .. pocketSlotId .. "_objname", "")
                Storage:SaveString("pocketslots_slot" .. pocketSlotId .. "_objmodel", "")
                Storage:SaveBoolean("pocketslots_slot" .. pocketSlotId .. "_keepacrossmaps", false)
                Storage:SaveBoolean("pocketslots_slot" .. pocketSlotId .. "_keepiteminstance", false)
                Storage:SaveString("pocketslots_slot" .. pocketSlotId .. "_materialgrouphash", "")
                --Storage:SaveVector("pocketslots_slot" .. pocketSlotId .. "_objrendercolor", Vector(0,0,0))
                ent:Attribute_SetIntValue("no_pick_up", 1)
                DoEntFireByInstanceHandle(ent, "Use", "", 0, player, player) -- pickup quest item
            else -- generic object
                ent = SpawnEntityFromTableSynchronous(itemsClasses[itemTypeId], {["origin"]= traceTable.pos.x .. " " .. traceTable.pos.y .. " " .. traceTable.pos.z, ["angles"]= player_ang })
            end

            player:Attribute_SetIntValue("pocketslots_slot" .. pocketSlotId .. "" , 0)
            print("[WristPockets] Player has dropped item (Type " .. itemTypeId .. ") from slot #" .. pocketSlotId .. ".")
        end
    end
end, "Drop one item from pockets, if any exists", 0)

Convars:RegisterCommand("wristpockets_recreate" , function()
    WristPockets_StartupPreparations()
end, "Recreate wristpocket icons", 0)

Convars:RegisterCommand("wristpockets_development_addxengrenade" , function()
    local player = Entities:GetLocalPlayer()
    local textEntity = Entities:FindByName(nil, "text_pocketslots")
    WristPockets_PickUpXenGrenade(player, textEntity)
end, "Add a xen grenade to the wristpockets", 0)