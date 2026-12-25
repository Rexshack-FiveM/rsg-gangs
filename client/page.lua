-- The gang page and the small panel for a fight. The page only asks; the server decides.
local isOpen, opening, point = false, false, nil
local GENERIC = { ok = false, err = 'err_generic' }

function C.closePage()
    if not isOpen then return end
    isOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

-- at: key of the zone whose meeting point the player stands at, or nil.
function C.openPage(at)
    if isOpen or opening or IsPauseMenuActive() or IsNuiFocused() or C.dead() then return end
    opening = true
    local data = C.request('page', at)
    opening = false
    if not data or isOpen or IsNuiFocused() then return end
    isOpen, point = true, at
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = data })
    CreateThread(function()
        while isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if C.dead() then C.closePage() end
            Wait(0)
        end
    end)
end

function C.hud(data) SendNUIMessage({ action = 'hud', data = data }) end

RegisterNUICallback('close', function(_, cb) C.closePage() cb({ ok = true }) end)
RegisterNUICallback('page', function(_, cb) cb(isOpen and Callback.await('page', point) or GENERIC) end)
RegisterNUICallback('show', function(data, cb)
    local z = type(data) == 'table' and C.zones[data.key]
    if z then SetNewWaypoint(z.at.x, z.at.y) end
    cb(z and { ok = true, msg = 'waypoint', args = { z.label } } or GENERIC)
end)

local ASKS = { start = { 'name', 'tag', 'colour', 'price' }, disband = {}, nearby = {}, invite = { 'target' }, answer = { 'id', 'yes' }, leave = {}, kick = { 'cid' }, rank = { 'cid', 'grade' },
    deposit = { 'amount' }, withdraw = { 'amount' }, hideout = { 'price' }, fight = { 'zone', 'kind' } }
for name, fields in pairs(ASKS) do
    RegisterNUICallback(name, function(data, cb)
        if not isOpen or type(data) ~= 'table' then return cb(GENERIC) end
        local res = Callback.await(name, data[fields[1] or ''], data[fields[2] or ''], data[fields[3] or ''], data[fields[4] or '']) or GENERIC
        cb(res)
        if res.ok and res.close then C.closePage() end
    end)
end

RegisterCommand(Config.Command, function() if not IsNuiFocused() then C.openPage() end end, false)
RegisterKeyMapping(Config.Command, L('key_gang'), 'keyboard', '')

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and isOpen then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
