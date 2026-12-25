-- The gangs in memory, and what the other server files share (table G). Everything is loaded at the start and every change is saved at once,
-- so a decision never waits for the database. Influence is saved every few minutes.
G = {
    core = exports['rsg-core'], inv = exports['rsg-inventory'],
    ready = false,
    gangs = {},    -- [id] = { id, name, tag, colour, bank, hideout, cut_day, cut, members = { [citizenid] = { grade, name, joined } } }
    of = {},       -- [citizenid] = id of the gang
    srcOf = {},    -- [citizenid] = src; cleared on logout because server IDs are reused
    zones = {},    -- [key] = { def, gang (0: the NPC gang), since, protect, quiet, points = { [gang] = number } }
    fights = {},   -- [zone key] = fight, see server/fights.lua
}
local core, RES = G.core, GetCurrentResourceName()
local busy, blocked = {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
for _, def in ipairs(Zones) do G.zones[def.key] = { def = def, gang = 0, since = 0, protect = 0, quiet = 0, points = {}, hits = {} } end

function G.fail(err, ...) return { ok = false, err = err, args = select('#', ...) > 0 and { ... } or nil } end
local fail = G.fail
function G.notify(src, key, kind, ...)
    if src then core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'users' }) end
end
function G.log(on, event, src, title, level, fields)
    if on then core:Log('gangs', event, { src = src, title = title, level = level or 'info', fields = fields }) end
end
function G.guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-gangs] %s^0'):format(tostring(err))) end
    return ok
end
function G.int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
function G.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    return (('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end
function G.posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
function G.flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
-- On foot in the normal world, close to a place whose z is the ground.
function G.at(src, at, dist, height)
    local pos, ped = G.posOf(src)
    return pos ~= nil and GetPlayerRoutingBucket(src) == 0 and GetVehiclePedIsIn(ped, false) == 0 and G.flat(pos, at) <= dist and math.abs(pos.z - at.z) < (height or 4.0)
end
function G.blocked(src)
    local j = core:GetJob(src)
    return j ~= nil and blocked[j.name] == true
end
local function cuffed(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, held = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and held == true
end
-- The player's citizen id when they can do something now, or nil and an error key.
function G.who(src)
    if not G.ready then return nil, 'err_generic' end
    local cid = core:GetCitizenId(src)
    if not cid then return nil, 'err_generic' end
    if core:IsDead(src) ~= false then return nil, 'err_dead' end
    if cuffed(src) then return nil, 'err_cuffed' end
    return cid
end

function G.gangOf(cid)
    local g = cid and G.gangs[G.of[cid] or 0]
    if g then return g, g.members[cid] end
end
-- For requests: the gang of a player whose rank may do something. Returns gang, member, citizenid; or nil and an error key.
function G.may(src, right)
    local cid, err = G.who(src)
    if not cid then return nil, err end
    local g, m = G.gangOf(cid)
    if not g or g.closing then return nil, 'err_no_gang' end
    if right and m.grade < Config.Rights[right] then return nil, 'err_rank' end
    return g, m, cid
end
function G.online(g)
    local list = {}
    for cid in pairs(g.members) do if G.srcOf[cid] then list[#list + 1] = G.srcOf[cid] end end
    return list
end
function G.tell(g, key, kind, ...) if g then for _, src in ipairs(G.online(g)) do G.notify(src, key, kind, ...) end end end
function G.count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

function G.reputation(src, tracks)
    if type(tracks) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(tracks) do
            G.guard(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_gangs')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_gangs') end
            end)
        end
    end)
end

-- One request at a time for each player: some of them wait for the database.
function G.on(name, fn)
    Callback.register(name, function(src, ...)
        if busy[src] then return fail('err_wait') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if ok then return res end
        print(('^1[rsg-gangs] %s failed: %s^0'):format(name, tostring(res)))
        return fail('err_generic')
    end)
end

---------------------------------------------------------------- database
function G.saveBank(g) MySQL.update('UPDATE rsg_gangs SET bank = ?, cut_day = ?, cut = ? WHERE id = ?', { g.bank, g.cut_day, g.cut, g.id }) end
function G.note(g, name, kind, text, amount)
    MySQL.insert('INSERT INTO rsg_gangs_log (gang, name, kind, text, amount, created) VALUES (?, ?, ?, ?, ?, ?)', { g.id, name or '', kind, text or '', amount or 0, os.time() })
end
-- Money of a gang that did not come from or go to a player's own account, for rsg-economy's ledger.
function G.ledger(amount, reason) if amount ~= 0 then TriggerEvent('rsg-core:server:offlineMoneyChanged', '', 'bank', amount, reason, RES) end end

local function load()
    if Config.AutoDatabase then
        for statement in (LoadResourceFile(RES, 'sql/rsg-gangs.sql') or ''):gmatch('[^;]+') do
            if statement:find('CREATE') then MySQL.query.await(statement) end
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_gangs') or {}) do
        local ok, h = pcall(json.decode, r.hideout ~= '' and r.hideout or 'null')
        G.gangs[r.id] = { id = r.id, name = r.name, tag = r.tag, colour = Config.Colours[r.colour] and r.colour or 1, bank = r.bank, cut_day = r.cut_day, cut = r.cut, members = {},
            hideout = ok and type(h) == 'table' and h.x and h.y and h.z and { x = h.x + 0.0, y = h.y + 0.0, z = h.z + 0.0 } or nil }
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_gangs_members') or {}) do
        local g = G.gangs[r.gang]
        if g then
            g.members[r.citizenid] = { grade = math.max(1, math.min(4, r.grade)), name = r.name, joined = r.joined }
            G.of[r.citizenid] = r.gang
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_gangs_influence') or {}) do
        if G.zones[r.zone] and G.gangs[r.gang] then G.zones[r.zone].points[r.gang] = r.points + 0.0 end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_gangs_zones') or {}) do
        local z = G.zones[r.zone]
        if z and G.gangs[r.gang] then z.gang, z.since, z.protect = r.gang, r.since, r.protect end
    end
    MySQL.update('DELETE FROM rsg_gangs_log WHERE created < ?', { os.time() - Config.LogKeepDays * 86400 })
end

---------------------------------------------------------------- players
-- What the map and the places need: the player's own gang and who holds what.
function G.send(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    local g, m = G.gangOf(cid)
    TriggerClientEvent('rsg-gangs:client:mine', src, { gang = g and { id = g.id, name = g.name, tag = g.tag, grade = m.grade, hideout = g.hideout } or nil,
        zones = (g or Config.Blips.everyone) and G.map() or nil })
    G.sendFight(src)
end
function G.sendGang(g) for _, src in ipairs(G.online(g)) do G.send(src) end end
function G.sendAll() for _, src in pairs(G.srcOf) do G.send(src) end end

local function arrived(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    G.srcOf[cid] = src
    local _, m = G.gangOf(cid)
    if m then
        local name = G.nameOf(src)
        if name ~= '' and name ~= m.name then
            m.name = name
            MySQL.update('UPDATE rsg_gangs_members SET name = ? WHERE citizenid = ?', { name, cid })
        end
    end
    G.send(src)
end
local function gone(src) for cid, s in pairs(G.srcOf) do if s == src then G.srcOf[cid] = nil end end end
AddEventHandler('rsg-core:server:playerLoaded', function(src) if G.ready then arrived(src) end end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    gone(src)
    TriggerClientEvent('rsg-gangs:client:mine', src, {})
    TriggerClientEvent('rsg-gangs:client:fight', src, nil)
end)
AddEventHandler('playerDropped', function()
    gone(source)
    busy[source] = nil
end)
local helloAt = {}
RegisterNetEvent('rsg-gangs:server:hello', function() -- the client script started
    local src, now = source, GetGameTimer()
    if not G.ready or helloAt[src] and now - helloAt[src] < 2000 then return end
    helloAt[src] = now
    arrived(src)
end)
AddEventHandler('playerDropped', function() helloAt[source] = nil end)

---------------------------------------------------------------- the start
MySQL.ready(function()
    if not G.guard(load) then return end
    G.ready = true
    for _, id in ipairs(GetPlayers()) do arrived(tonumber(id)) end
    local n = 0
    while true do
        Wait(60000)
        n = n + 1
        G.guard(G.decay, 1)
        if n % 5 == 0 then G.guard(G.saveInfluence) end
    end
end)
AddEventHandler('onResourceStop', function(res) if res == RES and G.ready then G.guard(G.saveInfluence) end end)

exports('GetGang', function(src)
    local g, m = G.gangOf(core:GetCitizenId(tonumber(src)))
    return g and { id = g.id, name = g.name, tag = g.tag, grade = m.grade } or nil
end)
exports('GetZone', function(coords) -- the zone at a place, and who holds it (nil: an NPC gang)
    local z = G.zoneAt(coords)
    local g = z and G.gangs[z.gang]
    return z and { key = z.def.key, label = z.def.label, gang = g and { id = g.id, name = g.name, tag = g.tag } or nil } or nil
end)
