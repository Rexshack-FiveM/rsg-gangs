-- For officers on duty: the hideouts they have a warrant for, and forcing the stash open.
local blips, names, busy = {}, {}, false
local DICT, ANIM = 'missheistfbi3b_ig7', 'lift_fibagent_loop'

local function clear()
    for i, b in ipairs(blips) do if DoesBlipExist(b) then RemoveBlip(b) end blips[i] = nil end
    for i, name in ipairs(names) do C.removeSpot(name) names[i] = nil end
end

-- False when the officer walked off, stopped, was hit or died.
local function force(seconds)
    local ped = PlayerPedId()
    local at, limit = GetEntityCoords(ped), GetGameTimer() + 3000
    if DoesAnimDictExist(DICT) then
        RequestAnimDict(DICT)
        while not HasAnimDictLoaded(DICT) and GetGameTimer() < limit do Wait(10) end
    end
    local loaded, ok, till, playAt = HasAnimDictLoaded(DICT), true, GetGameTimer() + seconds * 1000, 0
    while GetGameTimer() < till do
        Wait(0)
        DisableControlAction(0, 24, true) -- attack
        DisableControlAction(0, 25, true) -- aim
        BeginTextCommandDisplayHelp('STRING')
        AddTextComponentSubstringPlayerName(L('forcing', math.ceil((till - GetGameTimer()) / 1000)))
        EndTextCommandDisplayHelp(0, false, false, -1)
        if loaded and GetGameTimer() > playAt and not IsEntityPlayingAnim(ped, DICT, ANIM, 3) then
            TaskPlayAnim(ped, DICT, ANIM, 4.0, -4.0, -1, 1, 0.0, false, false, false)
            playAt = GetGameTimer() + 1000
        end
        if IsControlJustPressed(0, 73) or C.dead() or IsPedRagdoll(ped) or #(GetEntityCoords(ped) - at) > 1.5 then ok = false break end -- 73: X
    end
    StopAnimTask(ped, DICT, ANIM, 3.0)
    if loaded then RemoveAnimDict(DICT) end
    return ok
end

local function search(id)
    if busy or C.dead() then return end
    busy = true
    local ok, err = pcall(function()
        local res = C.request('raid', id)
        if not res or not res.seconds then return end -- open already
        if not force(res.seconds) then return C.notify('stopped', 'warn') end
        C.request('raidDone')
    end)
    busy = false
    if not ok then print(('^1[rsg-gangs] %s^0'):format(tostring(err))) end
end

RegisterNetEvent('rsg-gangs:client:warrants', function(list)
    clear()
    for i, w in ipairs(list) do
        local at, cfg = vector3(w.at.x, w.at.y, w.at.z), Config.Raid.blip
        blips[i], names[i] = C.blip(at, cfg.sprite, cfg.colour, cfg.scale, L('blip_warrant', w.name)), 'raid' .. w.id
        C.addSpot(names[i], { pos = at + vector3(0.0, 0.0, 1.0), radius = 1.2, dist = Config.Stash.distance, label = L('target_raid', w.name), icon = 'fa-solid fa-shield', act = function() search(w.id) end })
    end
end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then clear() end end)
