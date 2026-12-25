-- Staff: /gangadmin list | end <gang> | zone <zone> <gang, 0 for the NPC gang> | influence <zone> <gang> <points> | stop <zone>
if not Config.StaffCommand then return end
local function say(src, text) if src == 0 then print(text) else TriggerClientEvent('chat:addMessage', src, { args = { L('chat_gang'), text } }) end end

RegisterCommand(Config.StaffCommand, function(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return G.notify(src, 'err_access', 'error') end
    if not G.ready then return end
    local what, z = args[1], G.zones[args[2] or '']
    local function gang(v) return G.gangs[math.tointeger(tonumber(v)) or 0] end
    local done
    if what == 'list' then
        for id, g in pairs(G.gangs) do say(src, ('%d: %s [%s], %d members, %d zones, $%d'):format(id, g.name, g.tag, G.count(g.members), G.holds(g), g.bank)) end
        for _, def in ipairs(Zones) do say(src, ('%s: %s'):format(def.key, G.holderName(G.zones[def.key]))) end
        return
    elseif what == 'end' and gang(args[2]) then
        local g = gang(args[2])
        G.tell(g, 'ended_by_staff', 'warn', g.name)
        local bank = G.remove(g)
        if bank then G.ledger(-bank, 'admin') done = true end
    elseif what == 'zone' and z and (args[3] == '0' or gang(args[3])) then
        local g = gang(args[3])
        G.endFight(z.def.key)
        if g then G.add(z, g.id, math.max(0, Config.Influence.taken - (z.points[g.id] or 0))) end
        G.setHolder(z, g and g.id or 0)
        done = true
    elseif what == 'influence' and z and gang(args[3]) and tonumber(args[4]) then
        local id = gang(args[3]).id
        G.add(z, id, tonumber(args[4]) - (z.points[id] or 0))
        z.hits[id] = nil
        done = true
    elseif what == 'stop' and z then done = G.endFight(z.def.key)
    else return src == 0 and print('gangadmin list | end [gang] | zone [zone] [gang or 0] | influence [zone] [gang] [points] | stop [zone]') or G.notify(src, 'err_usage', 'info') end
    if not done then return src == 0 and print('Nothing to do.') or G.notify(src, 'err_generic', 'error') end
    G.log(Config.LogAdmin, 'admin', src ~= 0 and src or nil, 'Staff command', 'admin', { { name = 'Command', value = table.concat(args, ' ') } })
    if src == 0 then print('Done.') else G.notify(src, 'saved', 'success') end
end, false)
