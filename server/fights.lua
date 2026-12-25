-- Fights for a zone, at its meeting point. Against an NPC gang: beat the people who come, in one wave (a hit, for influence) or in several (a
-- takeover). Against a player gang: after a warning, have more people in the ring than the other side. One player's game makes the NPCs; the
-- server checks them, counts who is down and removes them.
local core, F, I, fail = G.core, Config.Fight, Config.Influence, G.fail
local fights = G.fights
local nextId = 0
local npcModels = {} -- [npc gang] = { [model hash] = true }
for key, n in pairs(NpcGangs) do
    npcModels[key] = {}
    for _, m in ipairs(n.models) do npcModels[key][joaat(m) & 0xFFFFFFFF] = true end
end

-- The fight a gang is in, on either side.
function G.fighting(g) for _, f in pairs(fights) do if f.attacker == g.id or f.defender == g.id then return f end end end

-- Why a member cannot start a fight here now, or nil. kind: 'hit' or 'takeover'.
function G.fightError(src, g, m, z, kind)
    local now, holder = os.time(), G.gangs[z.gang]
    if m.grade < Config.Rights[kind] then return 'err_rank' end
    if G.blocked(src) then return 'err_job' end
    if holder == g then return 'err_own' end
    if fights[z.def.key] then return 'err_fight_on' end
    if G.fighting(g) then return 'err_in_fight' end
    if kind == 'hit' then
        if holder then return 'err_hit_npc' end
        local wait = (z.hits[g.id] or 0) + F.hitMinutes * 60 - now
        if wait > 0 then return 'err_quiet', math.ceil(wait / 60) end
        return
    end
    if (z.points[g.id] or 0) < I.need then return 'err_influence', I.need end
    if G.holds(g) >= Config.MaxZones then return 'err_max_zones', Config.MaxZones end
    if z.protect > now then return 'err_protected', math.ceil((z.protect - now) / 3600) end
    if z.quiet > now then return 'err_quiet', math.ceil((z.quiet - now) / 60) end
    if holder and G.fighting(holder) then return 'err_holder_busy' end
    if holder and not G.awake(holder) then return 'err_asleep' end
end

---------------------------------------------------------------- telling people
local function sides(f)
    local list = G.online(G.gangs[f.attacker])
    if f.defender > 0 and G.gangs[f.defender] then for _, src in ipairs(G.online(G.gangs[f.defender])) do list[#list + 1] = src end end
    return list
end
local function picture(f, g)
    local now = os.time()
    return { zone = f.zone, kind = f.kind, npc = f.defender == 0, attacker = g.id == f.attacker, phase = f.phase, left = math.max(0, (f.phase == 'notice' and f.startAt or f.endsAt) - now),
        a = f.a, d = f.d, hold = F.holdSeconds, wave = f.wave, waves = f.waves and #f.waves, men = f.men, nets = f.nets, enemy = f.defender == 0 and NpcGangs[f.npc].name
            or G.gangs[g.id == f.attacker and f.defender or f.attacker].name }
end
function G.sendFight(src)
    local g = G.gangOf(core:GetCitizenId(src))
    local f = g and G.fighting(g)
    TriggerClientEvent('rsg-gangs:client:fight', src, f and picture(f, g) or nil)
end
local function sync(f) for _, src in ipairs(sides(f)) do G.sendFight(src) end end

-- Everybody of one side who is on their feet near the meeting point.
local function present(f, id, radius, height)
    local list, at = {}, G.zones[f.zone].def.at
    local g = G.gangs[id]
    for _, src in ipairs(g and G.online(g) or {}) do
        if core:IsDead(src) == false and not G.blocked(src) and G.at(src, at, radius, height) then list[#list + 1] = src end
    end
    return list
end

local function police(z)
    if not Config.PoliceAlert then return end
    core:NotifyJob(Config.PoliceJob, { description = L('police_alert', z.def.label), type = 'warn', icon = 'shield' })
end

---------------------------------------------------------------- the end
local function clear(f)
    for _, e in ipairs(f.ents or {}) do if DoesEntityExist(e) then DeleteEntity(e) end end
    f.ents, f.nets = nil, nil
end
local function finish(f, won)
    if fights[f.zone] ~= f then return end
    local z, a, d = G.zones[f.zone], G.gangs[f.attacker], G.gangs[f.defender]
    local list, near = sides(f), won and present(f, f.attacker, F.range, 40.0) or {}
    fights[f.zone] = nil
    if f.ents then -- the ones who are down stay a moment
        local old = { ents = f.ents }
        f.ents = nil
        SetTimeout(won and 20000 or 3000, function() clear(old) end)
    end
    for _, src in ipairs(list) do TriggerClientEvent('rsg-gangs:client:fight', src, nil) end
    local label = z.def.label
    if won and f.kind == 'hit' then
        G.gain(a, z, I.hit)
        G.tell(a, 'hit_won', 'success', label, I.hit)
        G.note(a, f.by, 'hit', label)
    elseif won then
        if d then
            G.add(z, d.id, -(z.points[d.id] or 0) / 2)
            G.tell(d, 'zone_lost', 'error', label, a.name)
            G.note(d, '', 'lost', label)
        end
        G.add(z, a.id, math.max(0, I.taken - (z.points[a.id] or 0)))
        G.setHolder(z, a.id, true)
        G.tell(a, 'zone_won', 'success', label)
        G.note(a, f.by, 'won', label)
    else
        if f.kind == 'takeover' then
            z.quiet = os.time() + F.quietMinutes * 60
            G.add(z, a.id, -I.lost)
        end
        G.tell(a, 'fight_lost', 'error', label)
        G.note(a, f.by, 'failed', label)
        if d then
            G.add(z, d.id, I.defended)
            G.tell(d, 'zone_kept', 'success', label)
            G.note(d, '', 'kept', label)
        end
    end
    if won and Config.Reputation then for _, src in ipairs(near) do G.reputation(src, Config.Reputation[f.kind]) end end
    G.log(Config.LogTurf, won and 'won' or 'lost', nil, won and (f.kind == 'hit' and 'Hit on an NPC gang' or 'Territory taken') or 'Fight for territory lost', won and 'success' or 'info',
        { { name = 'Zone', value = label }, { name = 'Attacker', value = a.name }, { name = 'Holder before', value = d and d.name or NpcGangs[f.npc].name } })
    G.sendAll()
end

-- A gang is being removed: its fights end without a winner.
function G.dropFights(g)
    for key, f in pairs(fights) do
        if f.attacker == g.id or f.defender == g.id then
            for _, src in ipairs(sides(f)) do TriggerClientEvent('rsg-gangs:client:fight', src, nil) end
            clear(f)
            fights[key] = nil
        end
    end
end
function G.endFight(key) -- staff
    local f = fights[key]
    if not f then return false end
    for _, src in ipairs(sides(f)) do TriggerClientEvent('rsg-gangs:client:fight', src, nil) end
    clear(f)
    fights[key] = nil
    G.sendAll()
    return true
end

---------------------------------------------------------------- the start
G.on('fight', function(src, key, kind)
    local g, m = G.may(src)
    if not g then return fail(m) end
    local z = type(key) == 'string' and G.zones[key]
    if not z or kind ~= 'hit' and kind ~= 'takeover' then return fail('err_generic') end
    if not G.at(src, z.def.at, F.distance + 2.0) then return fail('err_far') end
    local err, arg = G.fightError(src, g, m, z, kind)
    if err then return fail(err, arg) end
    local now, d = os.time(), G.gangs[z.gang]
    nextId = nextId + 1
    local f = { id = nextId, zone = key, kind = kind, attacker = g.id, defender = z.gang, npc = z.def.npc, by = m.name, a = 0, d = 0, seen = now }
    if d then
        f.phase, f.startAt = 'notice', now + F.noticeMinutes * 60
        f.endsAt = f.startAt + F.minutes * 60
        G.tell(d, 'under_attack', 'error', z.def.label, g.name, F.noticeMinutes)
        G.tell(g, 'attack_soon', 'warn', z.def.label, F.noticeMinutes)
    else
        f.phase, f.startAt, f.endsAt = 'on', now, now + F.npcMinutes * 60
        f.waves = kind == 'hit' and { F.hitWave } or F.waves
        f.wave, f.men, f.tried = 1, math.min(8, f.waves[1]), {}
        if kind == 'hit' then z.hits[g.id] = now end
        G.tell(g, kind == 'hit' and 'hit_started' or 'takeover_started', 'warn', z.def.label, NpcGangs[f.npc].name)
        police(z)
        if G.grounds then G.grounds(g) end
    end
    fights[key] = f
    G.log(Config.LogTurf, 'fight', src, 'Fight for territory started', 'warn', { { name = 'Zone', value = z.def.label }, { name = 'Attacker', value = g.name }, { name = 'Holder', value = G.holderName(z) } })
    G.sendAll()
    return { ok = true, close = true }
end)

---------------------------------------------------------------- the NPC gang
-- The attacker closest to the meeting point makes the people who are still missing. Somebody whose game did not manage it goes last next time.
local function askHost(f, now)
    if f.host and now - f.hostAt < 25 then return end
    if f.host then f.tried[f.host] = (f.tried[f.host] or 0) + 1 end
    local best, score
    for _, src in ipairs(present(f, f.attacker, 80.0, 30.0)) do
        local s = (f.tried[src] or 0) * 1000 + G.flat(G.posOf(src), G.zones[f.zone].def.at)
        if not score or s < score then best, score = src, s end
    end
    f.host, f.hostAt = best, now
    if best then TriggerClientEvent('rsg-gangs:client:host', best, { id = f.id, zone = f.zone, count = f.men }) end
end

-- Entities a client made: only ones it owns, of this gang, in the normal world and near the meeting point are taken.
local function take(src, f, nets)
    if type(nets) ~= 'table' or #nets ~= f.men then return end
    local at, ents, list, seen = G.zones[f.zone].def.at, {}, {}, {}
    for i = 1, #nets do
        local net, ent, tries = G.int(nets[i], 1, 65535), nil, 0
        if not net or seen[net] then return end
        seen[net] = true
        repeat
            ent = NetworkGetEntityFromNetworkId(net)
            if ent and ent ~= 0 and DoesEntityExist(ent) then break end
            tries = tries + 1
            Wait(100)
        until tries > 30
        if not ent or ent == 0 or not DoesEntityExist(ent) or NetworkGetEntityOwner(ent) ~= src then return end
        if GetEntityType(ent) ~= 1 or IsPedAPlayer(ent) or not npcModels[f.npc][GetEntityModel(ent) & 0xFFFFFFFF] then return end
        if GetEntityRoutingBucket(ent) ~= 0 or #(GetEntityCoords(ent) - at) > 110.0 then return end
        ents[i], list[i] = ent, net
    end
    return ents, list
end
Callback.register('men', function(src, id, nets)
    local f
    for _, x in pairs(fights) do if x.id == id then f = x end end
    if not f or f.host ~= src or f.nets then return false end
    local men = f.men
    local ents, list = take(src, f, nets)
    if not ents or fights[f.zone] ~= f or f.host ~= src or f.nets or f.men ~= men then return false end
    f.ents, f.nets, f.madeAt, f.down = ents, list, os.time(), {}
    sync(f)
    return true
end)

local function tickNpc(f, now)
    if #present(f, f.attacker, F.range, 40.0) > 0 then f.seen = now elseif now - f.seen > F.aloneSeconds then return finish(f, false) end
    if now >= f.endsAt then return finish(f, false) end
    if not f.nets then return askHost(f, now) end
    if now - f.madeAt < 5 then return end -- their health has to reach the server first
    local alive, down = 0, 0
    for i, e in ipairs(f.ents) do
        if f.down[i] then down = down + 1
        elseif DoesEntityExist(e) then
            if GetEntityHealth(e) <= 100 then f.down[i], down = true, down + 1 else alive = alive + 1 end
        end
    end
    local men = #f.ents - down
    if men ~= f.men then f.men = men sync(f) end
    if alive > 0 then return end
    -- Gone without being beaten (the game of whoever made them stopped): they come again.
    local old = { ents = f.ents }
    f.ents, f.nets, f.host = nil, nil, nil
    SetTimeout(20000, function() clear(old) end)
    if men > 0 then return end
    if f.wave >= #f.waves then
        f.ents = old.ents
        return finish(f, true)
    end
    f.wave = f.wave + 1
    f.men = math.min(8, f.waves[f.wave])
    G.tell(G.gangs[f.attacker], 'next_wave', 'warn', f.wave, #f.waves)
    sync(f)
end

---------------------------------------------------------------- the ring
local function tickRing(f, now)
    if f.phase == 'notice' then
        if now < f.startAt then return end
        f.phase = 'on'
        for _, id in ipairs({ f.attacker, f.defender }) do G.tell(G.gangs[id], 'attack_now', 'warn', G.zones[f.zone].def.label) end
        police(G.zones[f.zone])
        if G.grounds then G.grounds(G.gangs[f.attacker]) end
        return sync(f)
    end
    local a, d = #present(f, f.attacker, F.radius, 15.0), #present(f, f.defender, F.radius, 15.0)
    if a > d then f.a = f.a + 1 elseif d > a then f.d = f.d + 1 end
    if f.a >= F.holdSeconds then return finish(f, true) end
    if f.d >= F.holdSeconds or now >= f.endsAt then return finish(f, false) end
    if (a ~= d) or now % 5 == 0 then sync(f) end
end

CreateThread(function()
    while true do
        Wait(1000)
        local now, list = os.time(), {}
        for _, f in pairs(fights) do list[#list + 1] = f end
        for _, f in ipairs(list) do if fights[f.zone] == f then G.guard(f.defender == 0 and tickNpc or tickRing, f, now) end end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then for _, f in pairs(fights) do clear(f) end end
end)
