-- A fight for a zone: the panel, the ring, and the people of the NPC gang, whom one player's game makes for the server.
local group = select(2, AddRelationshipGroup('RSG_GANG_TURF'))
SetRelationshipBetweenGroups(1, group, group) -- they do not shoot each other
SetRelationshipBetweenGroups(5, group, `PLAYER`)
SetRelationshipBetweenGroups(5, `PLAYER`, group)
local endsAt, marks, ring = 0, {}, nil

---------------------------------------------------------------- the panel and the ring
local function clock(s) return ('%d:%02d'):format(s // 60, s % 60) end
local function panel()
    local f = C.fight
    if not f or IsPauseMenuActive() then return C.hud(nil) end
    local left = math.max(0, (endsAt - GetGameTimer()) // 1000)
    local d = { title = C.zones[f.zone].label, rows = { { L(f.phase == 'notice' and 'hud_starts' or 'hud_left'), clock(left) } } }
    if f.npc then
        d.text = L('hud_npc', f.enemy)
        d.rows[2] = { L('hud_wave', f.wave, f.waves), L('hud_men', f.men) }
    elseif f.phase == 'notice' then d.text = L(f.attacker and 'hud_attack_soon' or 'hud_defend_soon', f.enemy)
    else
        d.text = L(f.attacker and 'hud_attack' or 'hud_defend', f.enemy)
        d.bars = { { L('hud_us'), f.attacker and f.a or f.d, f.hold }, { f.enemy, f.attacker and f.d or f.a, f.hold } }
    end
    C.hud(d)
end

local function clearMarks()
    for net, b in pairs(marks) do if DoesBlipExist(b) then RemoveBlip(b) end marks[net] = nil end
end
local function dropRing()
    if ring and DoesBlipExist(ring) then RemoveBlip(ring) end
    ring = nil
end
local function entity(net)
    if net and NetworkDoesNetworkIdExist(net) then
        local ent = NetworkGetEntityFromNetworkId(net)
        if ent ~= 0 and DoesEntityExist(ent) then return ent end
    end
end

RegisterNetEvent('rsg-gangs:client:fight', function(f)
    local before = C.fight
    C.fight = f
    if not f then
        clearMarks()
        dropRing()
        return C.hud(nil)
    end
    endsAt = GetGameTimer() + f.left * 1000
    if not ring then
        local at = C.zones[f.zone].at
        ring = AddBlipForRadius(at.x, at.y, at.z, f.npc and Config.Fight.range or Config.Fight.radius)
        SetBlipColour(ring, 47)
        SetBlipAlpha(ring, 110)
    end
    panel()
    if before then return end
    CreateThread(function() -- one loop for as long as there is a fight
        while C.fight do
            panel()
            Wait(500)
        end
    end)
    CreateThread(function()
        while C.fight do
            local at, r, wait = C.zones[C.fight.zone].at, Config.Fight.radius, 500
            if not C.fight.npc and #(GetEntityCoords(PlayerPedId()) - at) < r + 60.0 then
                wait = 0
                DrawMarker(1, at.x, at.y, at.z - 3.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, r * 2, r * 2, 5.0, 251, 146, 60, 60, false, false, 2, false, nil, nil, false)
            end
            Wait(wait)
        end
    end)
end)

---------------------------------------------------------------- the people of the NPC gang
local function model(name)
    local hash, limit = joaat(name), GetGameTimer() + 6000
    if not IsModelInCdimage(hash) then return end
    RequestModel(hash)
    while not HasModelLoaded(hash) and GetGameTimer() < limit do Wait(10) end
    return HasModelLoaded(hash) and hash or nil
end
local function arm(ped)
    local cfg = Config.Guards
    SetEntityAsMissionEntity(ped, true, true)
    SetPedRelationshipGroupHash(ped, group)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedMoney(ped, 0)
    SetPedMaxHealth(ped, cfg.health)
    SetEntityHealth(ped, cfg.health)
    GiveWeaponToPed(ped, joaat(cfg.weapons[math.random(#cfg.weapons)]), 250, false, true)
    SetPedAccuracy(ped, cfg.accuracy)
    SetPedCombatAttributes(ped, 5, true)  -- fights armed people
    SetPedCombatAttributes(ped, 46, true) -- never gives up
    SetPedFleeAttributes(ped, 0, false)
end
-- On a pavement around the meeting point, out of sight when that is possible.
local function place(at, i, count)
    local spare
    for try = 0, 11 do
        local turn = math.rad(360 / count * i + try * 25)
        local far = 28.0 + try * 2
        local ok, pos = GetSafeCoordForPed(at.x + math.cos(turn) * far, at.y + math.sin(turn) * far, at.z, true, 16)
        if ok and #(pos - at) > 10.0 and #(pos - at) < 80.0 and math.abs(pos.z - at.z) < 12.0 then
            if not IsSphereVisible(pos.x, pos.y, pos.z, 1.5) then return pos end
            spare = spare or pos
        end
    end
    if spare then return spare end
    local turn = math.rad(360 / count * i)
    local x, y = at.x + math.cos(turn) * 12.0, at.y + math.sin(turn) * 12.0
    local ok, z = GetGroundZFor_3dCoord(x, y, at.z + 3.0, false)
    return vector3(x, y, ok and z or at.z)
end

RegisterNetEvent('rsg-gangs:client:host', function(d)
    local def = C.zones[d.zone]
    local models, ents, nets = NpcGangs[def.npc].models, {}, {}
    for i = 1, d.count do
        local hash = model(models[(i - 1) % #models + 1])
        local at = hash and C.fight and place(def.at, i, d.count)
        local ped = at and CreatePed(26, hash, at.x, at.y, at.z, math.random(0, 359) + 0.0, true, true) or 0
        if ped ~= 0 then
            ents[#ents + 1] = ped
            arm(ped)
        end
        if hash then SetModelAsNoLongerNeeded(hash) end
    end
    for i, e in ipairs(ents) do
        local tries = 0
        while not NetworkGetEntityIsNetworked(e) and tries < 40 do NetworkRegisterEntityAsNetworked(e) Wait(25) tries = tries + 1 end
        nets[i] = NetworkGetNetworkIdFromEntity(e)
    end
    Wait(300)
    if #ents == d.count and Callback.await('men', d.id, nets) then return end
    for _, e in ipairs(ents) do if DoesEntityExist(e) then DeleteEntity(e) end end -- nothing stays behind when the server does not take them
end)

-- The nearest player on their feet, as seen from one of them.
local function target(ped)
    local pos, best, gap = GetEntityCoords(ped), nil, nil
    for _, id in ipairs(GetActivePlayers()) do
        local p = GetPlayerPed(id)
        local d = p ~= 0 and not IsPedDeadOrDying(p, true) and #(GetEntityCoords(p) - pos)
        if d and d < Config.Fight.range and (not gap or d < gap) then best, gap = p, d end
    end
    return best
end
CreateThread(function()
    while true do
        Wait(1000)
        local f = C.fight
        if f and f.nets then
            local alive = {}
            for _, net in ipairs(f.nets) do
                local ped = entity(net)
                if ped and not IsPedDeadOrDying(ped, true) then
                    alive[net] = true
                    if not marks[net] then
                        local b = AddBlipForEntity(ped)
                        SetBlipColour(b, 47)
                        SetBlipScale(b, 0.7)
                        marks[net] = b
                    end
                    if NetworkHasControlOfEntity(ped) and not IsPedInCombat(ped, 0) then
                        SetPedRelationshipGroupHash(ped, group)
                        local t = target(ped)
                        if t then TaskCombatPed(ped, t, 0, 16) end
                    end
                end
            end
            for net, b in pairs(marks) do if not alive[net] then if DoesBlipExist(b) then RemoveBlip(b) end marks[net] = nil end end
        elseif next(marks) then clearMarks() end
    end
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clearMarks()
    dropRing()
end)
