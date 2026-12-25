-- Zones: who holds them, the influence of every gang, and the share of the crime money. Nothing here asks a client: sales come from the
-- money events of rsg-core and lab work from rsg-drugs.
local core, I = G.core, Config.Influence
local earned = {}  -- [citizenid .. zone] = { day, points }
local killed = {}  -- [citizenid of the victim] = time
local changed = false

function G.zoneAt(pos)
    if not pos then return end
    for _, def in ipairs(Zones) do
        local a = def.area
        if pos.x >= a[1] and pos.x < a[3] and pos.y >= a[2] and pos.y < a[4] then return G.zones[def.key] end
    end
end
function G.holds(g)
    local n = 0
    for _, z in pairs(G.zones) do if z.gang == g.id then n = n + 1 end end
    return n
end
function G.holderName(z) local g = G.gangs[z.gang] return g and g.name or NpcGangs[z.def.npc].name end
-- Enough of the gang is online to defend. A gang that is smaller than the number needs everybody.
function G.awake(g) return #G.online(g) >= math.max(1, math.min(Config.Fight.minDefenders, G.count(g.members))) end

-- For the map of every client.
function G.map()
    local list = {}
    for _, def in ipairs(Zones) do
        local z = G.zones[def.key]
        local g = G.gangs[z.gang]
        list[#list + 1] = { key = def.key, gang = g and g.id or nil, name = G.holderName(z), colour = g and g.colour or nil, fight = G.fights[def.key] ~= nil }
    end
    return list
end

function G.add(z, id, points)
    if not G.gangs[id] then return end
    local now = math.max(0.0, math.min(100.0, (z.points[id] or 0.0) + points))
    z.points[id], changed = now > 0 and now or nil, true
end
-- Points that a member earned. The holder loses a part of what rivals earn, but not while its people are away.
function G.gain(g, z, points)
    if points <= 0 then return end
    G.add(z, g.id, points)
    local holder = G.gangs[z.gang]
    if not holder or holder == g or not G.awake(holder) then return end
    local has = z.points[holder.id] or 0.0
    if has > I.floor then G.add(z, holder.id, -math.min(points * I.rival, has - I.floor)) end
end
-- The same, with a limit for each member, zone and real day.
local function earn(g, z, cid, points)
    local key, day = cid .. ':' .. z.def.key, os.date('%Y-%m-%d')
    local e = earned[key]
    if not e or e.day ~= day then e = { day = day, points = 0.0 } earned[key] = e end
    points = math.min(points, I.dailyMax - e.points)
    if points <= 0 then return end
    e.points = e.points + points
    G.gain(g, z, points)
end

-- id: the gang, or 0 for the NPC gang.
function G.setHolder(z, id, protect)
    local key, now = z.def.key, os.time()
    z.gang, z.since, z.protect = id, now, protect and now + Config.Fight.protectHours * 3600 or 0
    if id == 0 then MySQL.update('DELETE FROM rsg_gangs_zones WHERE zone = ?', { key })
    else
        MySQL.update('INSERT INTO rsg_gangs_zones (zone, gang, since, protect) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE gang = VALUES(gang), since = VALUES(since), protect = VALUES(protect)',
            { key, id, now, z.protect })
    end
    G.sendAll()
end

---------------------------------------------------------------- crime money
local function cut(z, amount)
    local g, today = G.gangs[z.gang], os.date('%Y-%m-%d')
    if not g or g.closing then return end
    if g.cut_day ~= today then g.cut_day, g.cut = today, 0 end
    local n = math.min(math.floor(amount * Config.Cut), Config.CutPerDay - g.cut)
    if n < 1 then return end
    g.cut, g.bank = g.cut + n, g.bank + n
    G.saveBank(g)
    G.ledger(n, 'crime:gang_cut')
end

AddEventHandler('rsg-core:server:moneyChanged', function(src, _, _, amount, reason, _, cid)
    if not G.ready or amount <= 0 or not reason or not Config.Crimes[reason] or GetPlayerRoutingBucket(src) ~= 0 then return end
    local z = G.zoneAt((G.posOf(src)))
    if not z then return end
    G.guard(cut, z, amount)
    local g = G.gangOf(cid)
    if g then G.guard(earn, g, z, cid, amount / I.perPoint) end
end)

-- From rsg-drugs: somebody emptied a bed. share: this bed as a part of the lab, door: where the lab is.
AddEventHandler('rsg-drugs:server:harvested', function(src, door, share)
    if not G.ready or type(share) ~= 'number' then return end
    local cid = core:GetCitizenId(src)
    local g, z = G.gangOf(cid), G.zoneAt(door)
    if g and z then G.guard(earn, g, z, cid, I.labRound * math.min(1, share)) end
end)

---------------------------------------------------------------- fights between players
local function killer(src)
    local ped = GetPlayerPed(src)
    local by = ped and ped ~= 0 and GetPedSourceOfDeath(ped) or 0
    if not by or by == 0 or not DoesEntityExist(by) then return end
    if GetEntityType(by) == 2 then by = GetPedInVehicleSeat(by, -1) end
    if not by or by == 0 or by == ped then return end
    for _, id in ipairs(GetPlayers()) do if GetPlayerPed(id) == by then return tonumber(id) end end
end
AddEventHandler('rsg-core:server:playerDied', function(src)
    if not G.ready or GetPlayerRoutingBucket(src) ~= 0 then return end
    local cid, now = core:GetCitizenId(src), os.time()
    local victim, z = G.gangOf(cid), G.zoneAt((G.posOf(src)))
    if not victim or not z or killed[cid] and now - killed[cid] < I.killMinutes * 60 then return end
    G.guard(function()
        local by = killer(src)
        local g = by and G.gangOf(core:GetCitizenId(by))
        if not g or g == victim or G.blocked(by) then return end
        killed[cid] = now
        G.gain(g, z, I.kill)
        G.notify(by, 'kill_points', 'success', I.kill, z.def.label)
    end)
end)

---------------------------------------------------------------- time
-- Gangs that stop turning up lose their influence, and in the end the zone.
function G.decay(minutes)
    local off = I.decay / 1440 * minutes
    for key, z in pairs(G.zones) do
        if not G.fights[key] then
            for id in pairs(z.points) do G.add(z, id, -off) end
            local g = G.gangs[z.gang]
            if g and not z.points[g.id] then
                G.setHolder(z, 0)
                G.tell(g, 'zone_faded', 'warn', z.def.label, NpcGangs[z.def.npc].name)
                G.note(g, '', 'faded', z.def.label)
                G.log(Config.LogTurf, 'faded', nil, 'Territory lost without a fight', 'info', { { name = 'Zone', value = z.def.label }, { name = 'Gang', value = g.name } })
            end
        end
    end
end

function G.saveInfluence()
    if not changed then return end
    changed = false
    local marks, params = {}, {}
    for key, z in pairs(G.zones) do
        for id, points in pairs(z.points) do
            marks[#marks + 1] = '(?, ?, ?)'
            local n = #params
            params[n + 1] = key
            params[n + 2] = id
            params[n + 3] = points
        end
    end
    -- Both in one transaction, so a crash in between cannot leave the table empty.
    local steps = { { query = 'DELETE FROM rsg_gangs_influence' } }
    if #marks > 0 then steps[2] = { query = 'INSERT INTO rsg_gangs_influence (zone, gang, points) VALUES ' .. table.concat(marks, ', '), values = params } end
    MySQL.transaction(steps)
end
