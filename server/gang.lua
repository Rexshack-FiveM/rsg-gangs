-- Running a gang: starting and ending it, members and ranks, the bank, the hideout with the shared stash, and the page.
local core, inv, fail = G.core, G.inv, G.fail
local invites = {}   -- [citizenid] = { [gang] = time it ends }
local leftAt = {}    -- [citizenid] = when they left a gang
local starting = false

local function price() return math.floor(Economy.Price('service', Config.Price)) end
local function hideoutPrice() return math.floor(Economy.Price('service', Config.HideoutPrice)) end
local function stashId(g) return 'gang:' .. g.id end

-- One line of text without control characters or anything the game reads as formatting.
local function clean(text, min, max)
    if type(text) ~= 'string' or #text > 200 or not utf8.len(text) then return end
    text = text:gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
    local n = utf8.len(text)
    if n < min or n > max or #text > 60 or text:find("[^%w '&%.%-\128-\255]") or not text:find('[%w\128-\255]') then return end
    return text
end
local function waiting(cid)
    local left = leftAt[cid] and leftAt[cid] + Config.RejoinHours * 3600 - os.time() or 0
    return left > 0 and math.ceil(left / 3600) or nil
end
-- Whether somebody can join or start a gang now.
local function free(src)
    local cid, err = G.who(src)
    if not cid then return nil, fail(err) end
    if G.gangOf(cid) then return nil, fail('err_has_gang') end
    if G.blocked(src) then return nil, fail('err_job') end
    local wait = waiting(cid)
    if wait then return nil, fail('err_rejoin', wait) end
    return cid
end

---------------------------------------------------------------- the page
local function zoneList(g)
    local list, now = {}, os.time()
    for _, def in ipairs(Zones) do
        local z = G.zones[def.key]
        local holder, f = G.gangs[z.gang], G.fights[def.key]
        local rivals = {}
        for id, points in pairs(z.points) do
            if id ~= g.id and points >= 1 then rivals[#rivals + 1] = { name = G.gangs[id].name, points = math.floor(points) } end
        end
        table.sort(rivals, function(a, b) if a.points ~= b.points then return a.points > b.points end return a.name < b.name end)
        list[#list + 1] = { key = def.key, label = def.label, holder = G.holderName(z), npc = holder == nil, mine = holder == g, colour = holder and Config.Colours[holder.colour].hex or nil,
            points = math.floor(z.points[g.id] or 0), rivals = { table.unpack(rivals, 1, 3) }, fight = f ~= nil,
            protect = z.protect > now and math.ceil((z.protect - now) / 3600) or nil, awake = holder and holder ~= g and G.awake(holder) or nil }
    end
    return list
end
local function inviteList(cid)
    local list = {}
    for id, ends in pairs(invites[cid] or {}) do
        local g = G.gangs[id]
        if g and ends > os.time() then list[#list + 1] = { id = id, name = g.name, tag = g.tag, members = G.count(g.members) } else invites[cid][id] = nil end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end

local function page(src, point)
    local cid, err = G.who(src)
    if not cid then return fail(err) end
    local g, m = G.gangOf(cid)
    if not g then
        return { ok = true, start = { price = price(), blocked = G.blocked(src), wait = waiting(cid), full = G.count(G.gangs) >= Config.MaxGangs }, invites = inviteList(cid), colours = Config.Colours }
    end
    local out = { ok = true, gang = { name = g.name, tag = g.tag, colour = Config.Colours[g.colour].hex, bank = g.bank, hideout = g.hideout ~= nil }, grade = m.grade, rights = Config.Rights, members = {},
        maxMembers = Config.MaxMembers, zones = zoneList(g), held = G.holds(g), maxZones = Config.MaxZones, need = Config.Influence.need, cut = math.floor(Config.Cut * 100 + 0.5),
        cutToday = g.cut_day == os.date('%Y-%m-%d') and g.cut or 0, cutMax = Config.CutPerDay, hideoutPrice = hideoutPrice() }
    for id, x in pairs(g.members) do out.members[#out.members + 1] = { cid = id, name = x.name, grade = x.grade, online = G.srcOf[id] ~= nil, me = id == cid } end
    table.sort(out.members, function(a, b) if a.grade ~= b.grade then return a.grade > b.grade end return a.name < b.name end)
    out.log = MySQL.query.await('SELECT name, kind, text, amount, created FROM rsg_gangs_log WHERE gang = ? ORDER BY id DESC LIMIT ?', { g.id, Config.LogRows }) or {}
    -- Standing at a meeting point: what can be started here.
    local z = type(point) == 'string' and G.zones[point]
    if z and G.at(src, z.def.at, Config.Fight.distance + 2.0) then
        out.here = { key = point }
        for _, kind in ipairs({ 'hit', 'takeover' }) do
            local why, arg = G.fightError(src, g, m, z, kind)
            out.here[kind] = { err = why, args = arg and { arg } or nil }
        end
    end
    return out
end
G.on('page', page)

---------------------------------------------------------------- starting and ending
G.on('start', function(src, name, tag, colour, shown)
    local cid, bad = free(src)
    if not cid then return bad end
    name, tag, colour = clean(name, 3, 24), clean(tag, 2, 4), G.int(colour, 1, #Config.Colours)
    if not name then return fail('err_name') end
    if not tag or not tag:find('^%w+$') then return fail('err_tag') end
    if not colour then return fail('err_generic') end
    tag = tag:upper()
    if starting then return fail('err_wait') end
    if G.count(G.gangs) >= Config.MaxGangs then return fail('err_max_gangs') end
    for _, g in pairs(G.gangs) do if g.name:lower() == name:lower() or g.tag == tag then return fail('err_taken') end end
    local cost = price()
    if cost ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', cost, 'service:gang') then return fail('err_bank') end
    starting = true
    local now, who = os.time(), G.nameOf(src)
    local ok, id = pcall(MySQL.insert.await, 'INSERT INTO rsg_gangs (name, tag, colour, created) VALUES (?, ?, ?, ?)', { name, tag, colour, now })
    local made = ok and id and id ~= 0
    if made then
        ok = pcall(MySQL.insert.await, 'INSERT INTO rsg_gangs_members (citizenid, gang, grade, name, joined) VALUES (?, ?, 4, ?, ?)', { cid, id, who, now })
        if not ok then MySQL.update('DELETE FROM rsg_gangs WHERE id = ?', { id }) made = false end
    end
    starting = false
    if not made then
        if core:GetCitizenId(src) == cid then core:AddMoney(src, 'bank', cost, 'refund:gang') else core:OfflineMoney(cid, 'bank', cost, 'refund:gang') end
        return fail('err_taken')
    end
    local g = { id = id, name = name, tag = tag, colour = colour, bank = 0, cut_day = '', cut = 0, members = { [cid] = { grade = 4, name = who, joined = now } } }
    G.gangs[id], G.of[cid], invites[cid] = g, id, nil
    Economy.Collect(cost, 'sales tax: gang')
    G.note(g, who, 'started')
    G.log(Config.LogGang, 'started', src, 'Gang started', 'success', { { name = 'Gang', value = ('%s [%s]'):format(name, tag) }, { name = 'Price', value = '$' .. cost } })
    if G.srcOf[cid] then G.send(G.srcOf[cid]) end
    return { ok = true, msg = 'started', args = { name } }
end)

-- Takes a gang out of the game: its zones go back to the NPC gangs. What is in the stash is gone. Yields; returns what was in the bank, or nil.
function G.remove(g)
    if g.closing then return end
    g.closing = true
    local ok, n = pcall(MySQL.update.await, 'DELETE FROM rsg_gangs WHERE id = ?', { g.id })
    if not ok or n ~= 1 then g.closing = nil return end
    G.dropFights(g)
    local online = G.online(g)
    for cid in pairs(g.members) do G.of[cid] = nil end
    G.gangs[g.id] = nil
    for _, name in ipairs({ 'members', 'zones', 'influence', 'log' }) do MySQL.update('DELETE FROM rsg_gangs_' .. name .. ' WHERE gang = ?', { g.id }) end
    for _, z in pairs(G.zones) do
        z.points[g.id], z.hits[g.id] = nil, nil
        if z.gang == g.id then z.gang, z.since, z.protect = 0, os.time(), 0 end
    end
    for _, list in pairs(invites) do list[g.id] = nil end
    -- The number of a gang can be used again after a restart of the database, so nothing may stay in its stash.
    if g.hideout then G.guard(function() G.stash(g) inv:ClearInventory(stashId(g)) end) end
    for _, src in ipairs(online) do G.send(src) end -- they are in no gang now, so sendAll alone would not clear their map
    G.sendAll()
    return g.bank
end

G.on('disband', function(src)
    local g, m, cid = G.may(src, 'manage')
    if not g then return fail(m) end
    if G.fighting(g) then return fail('err_in_fight') end
    if g.hideout then
        G.stash(g)
        if next(inv:GetInventoryItems(stashId(g)) or {}) then return fail('err_stash_full') end
    end
    local bank = G.remove(g)
    if not bank then return fail('err_generic') end
    if bank > 0 then
        if core:GetCitizenId(src) ~= cid or not core:AddMoney(src, 'bank', bank, 'transfer:gang_bank') then core:OfflineMoney(cid, 'bank', bank, 'transfer:gang_bank') end
    end
    G.log(Config.LogGang, 'ended', src, 'Gang ended', 'warn', { { name = 'Gang', value = g.name }, { name = 'Bank', value = '$' .. bank } })
    return { ok = true, msg = 'disbanded', args = { g.name } }
end)

---------------------------------------------------------------- members
G.on('nearby', function(src)
    local g, m = G.may(src, 'invite')
    if not g then return fail(m) end
    local pos, list = G.posOf(src), {}
    for _, p in ipairs(GetPlayers()) do
        local id = tonumber(p)
        local at = id ~= src and GetPlayerRoutingBucket(id) == GetPlayerRoutingBucket(src) and G.posOf(id)
        local cid = at and pos and #(at - pos) <= Config.NearBy and core:GetCitizenId(id)
        if cid and not G.gangOf(cid) then list[#list + 1] = { id = id, name = G.nameOf(id) } end
    end
    return { ok = true, people = list }
end)

G.on('invite', function(src, target)
    local g, m = G.may(src, 'invite')
    if not g then return fail(m) end
    target = G.int(target, 1, 65535)
    local cid, pos, at = target and core:GetCitizenId(target), G.posOf(src), target and G.posOf(target)
    if not cid or target == src or not pos or not at or GetPlayerRoutingBucket(target) ~= GetPlayerRoutingBucket(src) or #(at - pos) > Config.NearBy + 3.0 then return fail('err_nobody') end
    if G.gangOf(cid) then return fail('err_other_gang') end
    if G.count(g.members) >= Config.MaxMembers then return fail('err_full') end
    invites[cid] = invites[cid] or {}
    if (invites[cid][g.id] or 0) <= os.time() then G.notify(target, 'invited', 'info', g.name, Config.Command) end
    invites[cid][g.id] = os.time() + Config.InviteMinutes * 60
    return { ok = true, msg = 'invite_sent' }
end)

G.on('answer', function(src, id, yes)
    local cid, bad = free(src)
    if not cid then return bad end
    local g, list = type(id) == 'number' and G.gangs[id], invites[cid]
    local valid = g and not g.closing and list and (list[id] or 0) > os.time()
    if list and g then list[id] = nil end
    if yes ~= true then return { ok = true } end
    if not valid then return fail('err_invite') end
    if G.count(g.members) >= Config.MaxMembers then return fail('err_full') end
    local name = G.nameOf(src)
    g.members[cid], G.of[cid], invites[cid] = { grade = 1, name = name, joined = os.time() }, g.id, nil
    MySQL.update('INSERT INTO rsg_gangs_members (citizenid, gang, grade, name, joined) VALUES (?, ?, 1, ?, ?) ON DUPLICATE KEY UPDATE gang = VALUES(gang), grade = 1, name = VALUES(name), joined = VALUES(joined)',
        { cid, g.id, name, os.time() })
    G.note(g, name, 'joined')
    G.tell(g, 'joined', 'success', name, g.name)
    G.log(Config.LogMembers, 'joined', src, 'Joined a gang', 'info', { { name = 'Gang', value = g.name } })
    G.send(src)
    return { ok = true }
end)

-- Somebody is out of the gang, for whatever reason but the end of it.
local function out(g, cid)
    g.members[cid], G.of[cid], leftAt[cid] = nil, nil, os.time()
    MySQL.update('DELETE FROM rsg_gangs_members WHERE citizenid = ?', { cid })
    local src = G.srcOf[cid]
    if src then
        if G.stashOpen[src] then inv:CloseInventory(src) G.stashOpen[src] = nil end
        G.send(src)
    end
end

G.on('leave', function(src)
    local g, m, cid = G.may(src)
    if not g then return fail(m) end
    if m.grade == 4 then return fail('err_leader') end
    if G.fighting(g) then return fail('err_in_fight') end
    out(g, cid)
    G.note(g, m.name, 'left')
    G.tell(g, 'left', 'info', m.name)
    G.log(Config.LogMembers, 'left', src, 'Left a gang', 'info', { { name = 'Gang', value = g.name } })
    return { ok = true, msg = 'you_left', args = { g.name } }
end)

G.on('kick', function(src, other)
    local g, m = G.may(src, 'kick')
    if not g then return fail(m) end
    local x = type(other) == 'string' and g.members[other]
    if not x then return fail('err_nobody') end
    if x.grade >= m.grade then return fail('err_rank') end
    out(g, other)
    G.note(g, x.name, 'kicked')
    G.notify(G.srcOf[other], 'kicked', 'warn', g.name)
    G.log(Config.LogMembers, 'kicked', src, 'Thrown out of a gang', 'info', { { name = 'Gang', value = g.name }, { name = 'Name', value = x.name } })
    return { ok = true, msg = 'saved' }
end)

local function setGrade(cid, x, grade)
    x.grade = grade
    MySQL.update('UPDATE rsg_gangs_members SET grade = ? WHERE citizenid = ?', { grade, cid })
    if G.srcOf[cid] then G.send(G.srcOf[cid]) end
end

-- grade 4 hands the gang over: the old leader becomes an officer.
G.on('rank', function(src, other, grade)
    local g, m, cid = G.may(src, 'manage')
    if not g then return fail(m) end
    local x = type(other) == 'string' and g.members[other]
    grade = G.int(grade, 1, 4)
    if not x or not grade or other == cid then return fail('err_nobody') end
    setGrade(other, x, grade)
    if grade == 4 then
        setGrade(cid, m, 3)
        G.note(g, x.name, 'leader')
        G.tell(g, 'new_leader', 'info', x.name, g.name)
        G.log(Config.LogGang, 'leader', src, 'Gang has a new leader', 'info', { { name = 'Gang', value = g.name }, { name = 'Name', value = x.name } })
    else G.notify(G.srcOf[other], 'new_rank', 'info', L('rank_' .. grade)) end
    return { ok = true, msg = 'saved' }
end)

AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    local g, m = G.gangOf(cid)
    if type(cid) == 'string' then invites[cid], leftAt[cid] = nil, nil end
    if not g then return end
    out(g, cid)
    leftAt[cid] = nil
    if m.grade < 4 then return end
    local best, id -- the highest rank takes over; between equals whoever is in it longest
    for other, x in pairs(g.members) do if not best or x.grade > best.grade or x.grade == best.grade and x.joined < best.joined then best, id = x, other end end
    if best then
        setGrade(id, best, 4)
        G.note(g, best.name, 'leader')
        G.tell(g, 'new_leader', 'info', best.name, g.name)
    else
        local bank = G.remove(g)
        if bank then G.ledger(-bank, 'crime:gang_lost') end
    end
end)

---------------------------------------------------------------- the bank
G.on('deposit', function(src, amount)
    local g, m = G.may(src)
    if not g then return fail(m) end
    amount = G.int(amount, 1, 100000000)
    if not amount or g.bank + amount > 2000000000 then return fail('err_amount') end
    if not core:RemoveMoney(src, 'bank', amount, 'transfer:gang_bank') then return fail('err_bank') end
    g.bank = g.bank + amount
    G.saveBank(g)
    G.note(g, m.name, 'deposit', '', amount)
    G.log(Config.LogMoney and amount >= Config.LogMoneyMin, 'deposit', src, 'Money put in a gang bank', 'info', { { name = 'Gang', value = g.name }, { name = 'Amount', value = '$' .. amount } })
    return { ok = true, msg = 'deposited', args = { amount } }
end)

G.on('withdraw', function(src, amount)
    local g, m = G.may(src, 'withdraw')
    if not g then return fail(m) end
    amount = G.int(amount, 1, g.bank)
    if not amount then return fail('err_amount') end
    g.bank = g.bank - amount
    if not core:AddMoney(src, 'bank', amount, 'transfer:gang_bank') then
        g.bank = g.bank + amount
        return fail('err_generic')
    end
    G.saveBank(g)
    G.note(g, m.name, 'withdraw', '', amount)
    G.log(Config.LogMoney and amount >= Config.LogMoneyMin, 'withdraw', src, 'Money taken out of a gang bank', 'success', { { name = 'Gang', value = g.name }, { name = 'Amount', value = '$' .. amount } })
    return { ok = true, msg = 'withdrawn', args = { amount } }
end)

---------------------------------------------------------------- the hideout
G.stashOpen = {} -- [src] = true, so somebody who is thrown out does not keep it open
function G.openStash(src, g) return inv:OpenStash(src, stashId(g)) end
function G.stash(g) inv:RegisterStash(stashId(g), L('stash_label', g.name), Config.Stash.slots, Config.Stash.weight) end

G.on('hideout', function(src, shown)
    local g, m = G.may(src, 'hideout')
    if not g then return fail(m) end
    local pos, ped = G.posOf(src)
    if not pos or GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return fail('err_place') end
    local cost = hideoutPrice()
    if cost ~= shown then return fail('err_price') end
    if not core:RemoveMoney(src, 'bank', cost, 'service:gang_hideout') then return fail('err_bank') end
    Economy.Collect(cost, 'sales tax: gang hideout')
    g.hideout = { x = math.floor(pos.x * 100) / 100, y = math.floor(pos.y * 100) / 100, z = math.floor((pos.z - 1.0) * 100) / 100 }
    MySQL.update('UPDATE rsg_gangs SET hideout = ? WHERE id = ?', { json.encode(g.hideout), g.id })
    G.note(g, m.name, 'hideout')
    G.tell(g, 'hideout_set', 'success')
    G.log(Config.LogGang, 'hideout', src, 'Gang hideout chosen', 'info', { { name = 'Gang', value = g.name }, { name = 'Place', value = ('%.1f, %.1f, %.1f'):format(g.hideout.x, g.hideout.y, g.hideout.z) } })
    G.sendGang(g)
    return { ok = true }
end)

G.on('stash', function(src)
    local g, m = G.may(src, 'stash')
    if not g then return fail(m) end
    if not g.hideout or not G.at(src, g.hideout, Config.Stash.distance + 1.5) then return fail('err_far') end
    G.stash(g)
    if not G.openStash(src, g) then return fail('err_generic') end
    G.stashOpen[src] = true
    return { ok = true }
end)
AddEventHandler('playerDropped', function() G.stashOpen[source] = nil end)

---------------------------------------------------------------- talking
-- A channel of rsg-chat, so mutes, the word list and the spam limits count here too. Only the gang receives it.
local function chat()
    if not Config.ChatCommand or GetResourceState('rsg-chat') ~= 'started' then return end
    G.guard(function()
        exports['rsg-chat']:registerMode({ name = 'gang', displayName = L('chat_gang'), color = '#fbbf24', cb = function(src, msg, ref)
            local g, m = G.gangOf(core:GetCitizenId(src))
            if not g then
                ref.cancel()
                return G.notify(src, 'err_no_gang', 'error')
            end
            ref.updateMessage({ args = { ('[%s] %s'):format(g.tag, m.name), msg.args[2] } })
            ref.setRouting(G.online(g))
        end })
    end)
end
CreateThread(chat)
AddEventHandler('onServerResourceStart', function(res) if res == 'rsg-chat' then SetTimeout(500, chat) end end)

---------------------------------------------------------------- the bank, for other resources
-- Takes money for something the gang buys. Only for a member who may take money out. reason: for the ledger; text: shown in the gang's log.
-- Returns true, or false and 'err_no_gang', 'err_rank', 'err_funds' or another error key.
exports('BankTake', function(src, amount, reason, text)
    local g, m = G.may(tonumber(src), 'withdraw')
    if not g then return false, m end
    amount = G.int(amount, 1, 100000000)
    if not amount or type(reason) ~= 'string' then return false, 'err_generic' end
    if g.bank < amount then return false, 'err_funds' end
    g.bank = g.bank - amount
    G.saveBank(g)
    G.ledger(-amount, reason)
    G.note(g, m.name, 'withdraw', type(text) == 'string' and text:sub(1, 60) or '', amount)
    return true
end)
-- Puts money in the bank of a gang (its id). Returns true, or false and 'wait' (rsg-gangs is still starting), 'gone' or 'full'.
exports('BankAdd', function(id, amount, reason, text)
    if not G.ready then return false, 'wait' end
    local g = G.gangs[tonumber(id) or 0]
    if not g or g.closing then return false, 'gone' end
    amount = G.int(amount, 1, 100000000)
    if not amount or type(reason) ~= 'string' then return false, 'err_generic' end
    if g.bank + amount > 2000000000 then return false, 'full' end
    g.bank = g.bank + amount
    G.saveBank(g)
    G.ledger(amount, reason)
    G.note(g, '', 'deposit', type(text) == 'string' and text:sub(1, 60) or '', amount)
    return true
end)
