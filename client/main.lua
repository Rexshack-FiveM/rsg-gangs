-- The map, the meeting points and the hideout, and what the other client files share (table C). The server decides everything that matters.
C = {
    gang = nil,   -- { id, name, tag, grade, hideout }
    fight = nil,  -- the fight of the player's gang, see client/fights.lua
}
local spots, zones, blips = {}, {}, {}
local byKey = {}
for _, z in ipairs(Zones) do byKey[z.key] = z end
C.zones = byKey

function C.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'users' }) end
-- Asks the server and shows what went wrong. Returns the answer, or nil.
function C.request(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    C.notify(res and res.err or 'err_generic', 'error', table.unpack(res and res.args or {}))
end
function C.dead() return IsEntityDead(PlayerPedId()) end

---------------------------------------------------------------- spots: rsg-target, or a marker and the E key
-- A spot: pos (about waist height), radius, dist, label, icon, act.
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end
local function addZone(name)
    local s = spots[name]
    if not s or zones[name] or not useTarget() then return end
    zones[name] = exports['rsg-target']:addSphereZone({ coords = s.pos, radius = s.radius, name = 'rsg-gangs:' .. name,
        options = { { name = 'gang_' .. name, label = s.label, icon = s.icon, distance = s.dist, onSelect = function() CreateThread(s.act) end } } })
end
local function removeSpot(name)
    if zones[name] and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zones[name]) end
    zones[name], spots[name] = nil, nil
end
local function addSpot(name, spot) removeSpot(name) spots[name] = spot addZone(name) end
C.addSpot, C.removeSpot = addSpot, removeSpot
AddEventHandler('onClientResourceStart', function(res)
    if res ~= 'rsg-target' then return end
    zones = {}
    for name in pairs(spots) do addZone(name) end
end)

CreateThread(function()
    while true do
        local wait, ped = 800, PlayerPedId()
        if next(spots) and not IsPedInAnyVehicle(ped, false) then
            local pos, best, gap = GetEntityCoords(ped), nil, nil
            for _, s in pairs(spots) do
                local d = #(pos - s.pos)
                if d < 20.0 then
                    wait = 0
                    DrawMarker(1, s.pos.x, s.pos.y, s.pos.z - 1.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9, 0.9, 0.3, 251, 191, 36, 110, false, false, 2, false, nil, nil, false)
                end
                if d < s.dist and (not gap or d < gap) then best, gap = s, d end
            end
            if best and not useTarget() and not IsNuiFocused() and not C.dead() then
                BeginTextCommandDisplayHelp('STRING')
                AddTextComponentSubstringPlayerName(L('prompt', best.label))
                EndTextCommandDisplayHelp(0, false, true, -1)
                if IsControlJustPressed(0, 38) then CreateThread(best.act) Wait(500) end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the map
local function name(b, text)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(b)
end
local function clear()
    for i, b in ipairs(blips) do if DoesBlipExist(b) then RemoveBlip(b) end blips[i] = nil end
end
function C.blip(at, sprite, colour, scale, text)
    local b = AddBlipForCoord(at.x, at.y, at.z)
    SetBlipSprite(b, sprite)
    SetBlipColour(b, colour)
    SetBlipScale(b, scale)
    SetBlipAsShortRange(b, true)
    name(b, text)
    return b
end
local function point(...) blips[#blips + 1] = C.blip(...) end

RegisterNetEvent('rsg-gangs:client:mine', function(m)
    clear()
    C.gang = m.gang
    local B, up = Config.Blips, vector3(0.0, 0.0, 1.0)
    for _, z in ipairs(m.zones or {}) do
        local def = byKey[z.key]
        if def then
            local a, colour = def.area, z.colour and Config.Colours[z.colour].blip or B.npc
            local b = AddBlipForArea((a[1] + a[3]) / 2, (a[2] + a[4]) / 2, 0.0, a[3] - a[1] + 0.0, a[4] - a[2] + 0.0)
            SetBlipRotation(b, 0)
            SetBlipColour(b, colour)
            SetBlipAlpha(b, B.alpha)
            SetBlipAsShortRange(b, true)
            SetBlipDisplay(b, 3) -- only on the big map
            if z.fight then SetBlipFlashes(b, true) end
            blips[#blips + 1] = b
            point(def.at, B.point.sprite, colour, B.point.scale, ('%s: %s'):format(def.label, z.name))
        end
    end
    for _, def in ipairs(Zones) do
        if m.gang then
            addSpot(def.key, { pos = def.at + up, radius = 1.8, dist = Config.Fight.distance, label = L('target_zone', def.label), icon = 'fa-solid fa-flag', act = function() C.openPage(def.key) end })
        else removeSpot(def.key) end
    end
    local h = m.gang and m.gang.hideout
    if h then
        local at = vector3(h.x, h.y, h.z)
        addSpot('hideout', { pos = at + up, radius = 1.2, dist = Config.Stash.distance, label = L('target_stash'), icon = 'fa-solid fa-box-open', act = function() C.request('stash') end })
        point(at, 40, 5, 0.7, L('blip_hideout'))
    else removeSpot('hideout') end
end)

if Config.ChatCommand then
    -- rsg-chat checks the text and sends it only to the gang (see server/gang.lua).
    RegisterCommand(Config.ChatCommand, function(_, _, raw)
        local text = raw:match('^%S+%s+(.*)$')
        if not text then return C.notify('chat_usage', 'info', Config.ChatCommand) end
        if GetResourceState('rsg-chat') == 'started' then TriggerServerEvent('rsg-chat:server:send', 'gang', text) end
    end, false)
end

CreateThread(function()
    Wait(500)
    TriggerServerEvent('rsg-gangs:server:hello')
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    clear()
    for key in pairs(zones) do removeSpot(key) end
end)
