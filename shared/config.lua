Config = {}

Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-gangs.sql yourself)
Config.UseTarget = true      -- rsg-target; without it a marker and the E key are used
Config.Command = 'gang'      -- opens the gang page. Players can bind a key to it in the game's settings
Config.ChatCommand = 'g'     -- talk to your gang (needs rsg-chat; false for none)
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot start or join a gang, or fight for territory

-- The gang. Prices are in dollars, before rsg-economy's multipliers and tax, and are paid from the bank.
Config.Price = 25000         -- starting a gang
Config.HideoutPrice = 5000   -- choosing the place of the shared stash, and moving it
Config.MaxGangs = 12
Config.MaxMembers = 12
Config.NearBy = 10.0         -- metres: who can be invited
Config.InviteMinutes = 10
Config.RejoinHours = 12      -- after leaving a gang (or being thrown out) until somebody can join or start another. Forgotten at a restart
Config.Stash = { slots = 50, weight = 200000, distance = 2.5 } -- weight in grams

-- The lowest rank that may do it. Ranks: 1 prospect, 2 member, 3 officer, 4 leader.
Config.Rights = { stash = 2, hit = 2, invite = 3, kick = 3, withdraw = 3, takeover = 3, hideout = 4, manage = 4 }

-- Colours a gang can choose: number of the map colour, and the same colour on the page. No red or green, so everybody can tell them apart.
Config.Colours = {
    { blip = 3, hex = '#5db6e5' }, { blip = 47, hex = '#ff9a18' }, { blip = 27, hex = '#ab3ce6' }, { blip = 5, hex = '#eec64e' },
    { blip = 8, hex = '#fe7ac3' }, { blip = 0, hex = '#fefefe' }, { blip = 21, hex = '#a6755e' }, { blip = 38, hex = '#2c6db8' },
}

-- Influence: every gang has 0 to 100 points in every zone.
Config.Influence = {
    need = 40,               -- points needed to take a zone over
    perPoint = 100,          -- dollars of crime money for one point
    labRound = 10,           -- points for emptying every bed (or tank, or table) of a drug lab once
    kill = 5,                -- points for knocking out a member of another gang; the same person counts once every killMinutes
    killMinutes = 30,
    dailyMax = 20,           -- most points one member can earn in one zone in one real day with crime money and labs
    hit = 15,                -- for beating the crew of an NPC gang once
    lost = 15,               -- taken away after losing a fight for a zone
    defended = 10,           -- for the holder after winning one
    taken = 60,              -- what the new holder has at least
    rival = 0.5,             -- share of what rivals earn that the holder loses, only while enough of the holder's gang is online
    floor = 10,              -- rivals cannot push the holder below this
    decay = 10,              -- points every gang loses in a real day. A holder at 0 loses the zone to the NPC gang
}

-- Crimes that count, by their reason in the ledger. The big heists are left out: they would fill a day with one payment.
Config.Crimes = { ['crime:streetdealer'] = true, ['crime:storerobbery'] = true, ['crime:atmrobbery'] = true, ['crime:stashhouse'] = true, ['crime:cartheft'] = true, ['crime:getaway'] = true, ['crime:smuggling'] = true, ['crime:chopshop'] = true }

-- What holding a zone brings. It is new money on top of what the criminal gets, and goes into the gang's bank.
Config.Cut = 0.10            -- share of the crime money made in the zone, by anybody
Config.CutPerDay = 3000      -- most dollars one gang gets in a real day, all its zones together
Config.MaxZones = 3          -- zones one gang can hold

-- Fights. They start at the meeting point of the zone.
Config.Fight = {
    distance = 4.0,          -- metres from the meeting point to start one
    minDefenders = 2,        -- members of the holding gang who have to be online (all of them when the gang is smaller)
    protectHours = 12,       -- after a zone changed hands nobody can attack it for this long
    quietMinutes = 30,       -- after a failed takeover
    hitMinutes = 20,         -- between two hits of one gang in one zone
    -- against an NPC gang
    hitWave = 4, waves = { 4, 5, 6 }, -- how many come: for a hit, and one after the other for a takeover (at most 8 each)
    npcMinutes = 10,         -- time for all of it
    range = 120.0,           -- metres from the meeting point the attackers can be
    aloneSeconds = 60,       -- without an attacker standing in range the fight is lost
    -- against a player gang
    noticeMinutes = 5,       -- warning before it starts
    radius = 40.0,           -- the ring
    holdSeconds = 180,       -- seconds with more people in the ring than the other side
    minutes = 10,            -- when nobody has them by then, the holder keeps the zone
}
Config.Guards = { health = 200, accuracy = 25, weapons = { 'WEAPON_PISTOL', 'WEAPON_PISTOL', 'WEAPON_MICROSMG' } } -- the NPC gangs
Config.PoliceAlert = true    -- tells police when a fight starts
Config.PoliceJob = 'police'

-- Police searches of a hideout. An officer on duty asks for a warrant for a gang that fought for territory a short while ago; when police raid a
-- drug lab of a member (rsg-drugs) it comes by itself. Officers then see the hideout on the map, force it and can take things out of the stash.
Config.Raid = {
    enabled = true,
    command = 'gangwarrant', -- without a tag: the gangs there is a reason for
    grade = 1,               -- lowest police grade that can ask for a warrant. Every officer on duty can search
    groundsMinutes = 60,     -- how long after a fight (or a raided lab) a warrant is possible
    minutes = 30,            -- how long a warrant is good for
    seconds = 10,            -- forcing it open
    openMinutes = 10,        -- after that officers can look into the stash for this long
    againHours = 12,         -- until the same gang can be searched again. Forgotten at a restart
    blip = { sprite = 40, colour = 47, scale = 0.9 },
}

-- For every attacker who is there when a fight is won. Needs rsg-reputation. false for none
Config.Reputation = { hit = { street = 2, citizen = -2 }, takeover = { street = 5, citizen = -5 } }

Config.Blips = { everyone = false, alpha = 90, npc = 39, point = { sprite = 310, scale = 0.7 } } -- everyone: also players without a gang see who holds what. npc: map colour of zones held by NPC gangs

Config.LogRows = 30          -- lines of history on the page
Config.LogKeepDays = 30
Config.Ace = 'rsg.admin'
Config.StaffCommand = 'gangadmin' -- false for none

-- Discord (channel gangs of rsg-core)
Config.LogGang = true        -- started, ended, new leader, hideout
Config.LogMembers = true     -- joined, left, thrown out
Config.LogMoney = true       -- the gang's bank, from LogMoneyMin dollars
Config.LogMoneyMin = 1000
Config.LogTurf = true        -- fights, and zones that change hands
Config.LogRaids = true       -- warrants and searches by the police
Config.LogAdmin = true
