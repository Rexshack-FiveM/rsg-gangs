-- The police: a warrant for the hideout of a gang, and searching its stash. An officer can ask for one after the gang fought for territory; a
-- police raid on a drug lab of a member brings one by itself. Officers then see the hideout on their map until the time is up.
if not Config.Raid.enabled then return end
local core, inv, C, fail = G.core, G.inv, Config.Raid, G.fail
local grounds = {}  -- [gang] = when it last gave the police a reason
local searched = {} -- [gang] = when its stash was last opened by the police
local warrants = {} -- [gang] = { till, open }
local acting = {}   -- [src] = { gang, ms }
local shown = {}    -- [src] = what their map shows now, as text
local viewing = {}  -- [src] = gang whose stash they opened as an officer

-- The grade of somebody who is on duty with the police, or nil.
local function officer(src)
    local job = core:GetJob(src)
    if not job or job.name ~= Config.PoliceJob then return end
    if GetResourceState('rsg-police') == 'started' then
        local ok, on = pcall(function() return exports['rsg-police']:IsOnDuty(src) end)
        if not ok or on ~= true then return end
    end
    return tonumber(job.grade) or 0
end
-- Officers on duty. Members of the gang itself are left out, so nobody warns their own people.
local function officers(g)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if officer(src) and G.gangOf(core:GetCitizenId(src)) ~= g then list[#list + 1] = src end
    end
    return list
end
local function warrant(id)
    local w = warrants[id]
    if w and w.till > os.time() and G.gangs[id] and G.gangs[id].hideout then return w end
    warrants[id] = nil
end

-- Brings the maps of all officers up to date: also for those who come on or go off duty, and when a hideout moves.
local function refresh()
    local now = {}
    for id in pairs(warrants) do
        local g, w = G.gangs[id], warrant(id)
        if w then
            for _, src in ipairs(officers(g)) do
                now[src] = now[src] or { key = '' }
                now[src][#now[src] + 1] = { id = id, name = g.name, at = g.hideout }
                now[src].key = ('%s%d:%s:%s;'):format(now[src].key, id, g.hideout.x, g.hideout.y)
            end
        end
    end
    for src, id in pairs(viewing) do
        if not now[src] or not warrant(id) then
            inv:CloseInventory(src)
            viewing[src] = nil
        end
    end
    for src in pairs(shown) do if not now[src] then shown[src] = nil TriggerClientEvent('rsg-gangs:client:warrants', src, {}) end end
    for src, list in pairs(now) do
        if shown[src] ~= list.key then
            shown[src], list.key = list.key, nil
            TriggerClientEvent('rsg-gangs:client:warrants', src, list)
        end
    end
end
CreateThread(function()
    while true do
        Wait(5000)
        if next(warrants) or next(shown) or next(viewing) then G.guard(refresh) end
    end
end)
AddEventHandler('playerDropped', function() shown[source], acting[source], viewing[source] = nil, nil, nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) acting[src] = nil end)

---------------------------------------------------------------- the warrant
function G.grounds(g) if g then grounds[g.id] = os.time() end end
local function hasGrounds(id) return grounds[id] ~= nil and os.time() - grounds[id] < C.groundsMinutes * 60 end

-- Returns nil when the warrant is there now, or an error key.
local function issue(g, src)
    local wait = (searched[g.id] or 0) + C.againHours * 3600 - os.time()
    if warrant(g.id) then return 'err_warrant_open' end
    if not hasGrounds(g.id) then return 'err_grounds' end
    if wait > 0 then return 'err_searched', math.ceil(wait / 3600) end
    if not g.hideout then return 'err_no_hideout' end
    if not G.awake(g) then return 'err_asleep' end
    warrants[g.id], grounds[g.id] = { till = os.time() + C.minutes * 60, open = false }, nil
    for _, id in ipairs(officers(g)) do G.notify(id, 'warrant', 'warn', g.name, C.minutes) end
    G.log(Config.LogRaids, 'warrant', src, 'Warrant for a gang hideout', 'warn', { { name = 'Gang', value = g.name } })
    refresh()
end

-- From rsg-drugs: officers forced the door of a drug lab.
AddEventHandler('rsg-drugs:server:raided', function(_, owner)
    local g = G.ready and G.gangOf(owner)
    if not g then return end
    G.grounds(g)
    G.guard(issue, g)
end)

local askedAt = {}
RegisterCommand(C.command, function(src, args)
    if src == 0 or not G.ready or askedAt[src] and GetGameTimer() - askedAt[src] < 1000 then return end
    askedAt[src] = GetGameTimer()
    local cid, err = G.who(src)
    if not cid then return G.notify(src, err, 'error') end
    local grade = officer(src)
    if not grade or grade < C.grade then return G.notify(src, 'err_police', 'error') end
    local tag = args[1] and args[1]:upper()
    if not tag then
        local list = {}
        for id, g in pairs(G.gangs) do if hasGrounds(id) and not warrant(id) then list[#list + 1] = ('%s [%s]'):format(g.name, g.tag) end end
        table.sort(list)
        if #list == 0 then return G.notify(src, 'warrant_none', 'info') end
        return G.notify(src, 'warrant_list', 'info', table.concat(list, ', '), C.command)
    end
    for _, g in pairs(G.gangs) do
        if g.tag == tag then
            local arg
            err, arg = issue(g, src)
            if err then G.notify(src, err, 'error', arg) end
            return
        end
    end
    G.notify(src, 'err_no_such', 'error')
end, false)
AddEventHandler('playerDropped', function() askedAt[source] = nil end)

---------------------------------------------------------------- the search
-- The gang when this officer may search its hideout now, or nil and an error key.
local function may(src, id)
    local cid, err = G.who(src)
    if not cid then return nil, err end
    if not officer(src) then return nil, 'err_police' end
    local g = type(id) == 'number' and G.gangs[id]
    local w = g and not g.closing and warrant(id)
    if not w then return nil, 'err_warrant' end
    if not G.at(src, g.hideout, Config.Stash.distance + 1.5) then return nil, 'err_far' end
    return g, w
end
local function open(src, g)
    G.stash(g)
    if not G.openStash(src, g) then return fail('err_generic') end
    viewing[src] = g.id
    return { ok = true }
end

G.on('raid', function(src, id)
    local g, w = may(src, id)
    if not g then return fail(w) end
    if w.open then return open(src, g) end
    acting[src] = { gang = id, ms = GetGameTimer() }
    return { ok = true, seconds = C.seconds }
end)

G.on('raidDone', function(src)
    local a = acting[src]
    acting[src] = nil
    local took = a and GetGameTimer() - a.ms or 0
    if not a or took < C.seconds * 1000 - 400 or took > C.seconds * 1000 + 10000 then return fail('err_generic') end
    local g, w = may(src, a.gang)
    if not g then return fail(w) end
    if not w.open then
        w.open, w.till, searched[g.id] = true, os.time() + C.openMinutes * 60, os.time()
        G.tell(g, 'raided', 'error')
        G.note(g, '', 'raided')
        G.log(Config.LogRaids, 'raid', src, 'Gang stash searched by the police', 'warn', { { name = 'Gang', value = g.name } })
    end
    return open(src, g)
end)
