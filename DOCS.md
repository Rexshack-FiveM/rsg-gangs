# rsg-gangs documentation

The server decides everything. The game of a player only shows the map, the page and the fight, and makes the NPCs, which the server checks.

## Gangs
- Starting one costs `Config.Price` (bank, with rsg-economy's multipliers and tax). Name 3 to 24 letters, tag 2 to 4, one of 8 colours; all three stay. At most `Config.MaxGangs` gangs of `Config.MaxMembers` people.
- Officers and the leader invite people who stand within 10 metres; the invitation is on their `/gang` page for 10 minutes.
- After leaving or being thrown out it takes 12 hours to join or start another gang. This is kept in memory only, so a restart forgets it.
- `Config.Rights` says which rank may do what. The leader can hand the gang over, or end it: the stash has to be empty and the bank is paid to the leader. When the leader's character is deleted the highest rank takes over; when nobody is left the gang ends.
- People working a job in `Config.BlockedJobs` (police, ambulance) cannot start or join a gang, or count in a fight.
- **Hideout**: the leader stands outside on foot and chooses the place on the page. The shared stash (`gang:<id>`, 50 slots, 200 kg) is there. Moving it costs the same and keeps what is inside.

## Zones and influence
Zones are in `shared/zones.lua`: `area` is west, south, east, north; `at` is the meeting point; `npc` is the gang that holds it at first. Areas may not overlap. Keep the `key` of a zone, it is saved by it.

Every gang has 0 to 100 influence in each zone (`Config.Influence`):

| What | Points |
|---|---|
| $100 of crime money made there (`Config.Crimes`) | 1 |
| Emptying every bed, tank or table of a drug lab once (the zone of its door counts) | 10 |
| Knocking out a member of another gang (the same person once in 30 minutes) | 5 |
| Beating the crew of an NPC gang ("hit") | 15 |
| Losing a takeover / defending a zone | -15 / +10 |
| Every real day, for every gang | -10 |

One member can earn at most 20 points in a zone in a day with crimes and labs. The holder loses half of what rivals earn, down to 10 points, but only while enough of its people are online. A holder at 0 loses the zone to the NPC gang. The big heists do not count: one payment would fill a day.

## Reward
`Config.Cut` (10%) of the crime money made in a zone, by anybody, goes to the bank of the holder. It is new money on top of what the criminal gets, at most `Config.CutPerDay` ($3,000) for each gang in a day. One gang can hold `Config.MaxZones` (3) zones.

## Fights
All start at the meeting point, on foot, and one gang can be in one fight at a time.
- **Hit** (members and up, NPC zones): one wave of 4, every 20 minutes.
- **Takeover from an NPC gang** (officers and up, 40 influence): waves of 4, 5 and 6 in 10 minutes. Somebody has to stay within 120 metres.
- **Takeover from a player gang**: needs 2 of its members online (all of them when it is smaller). After a warning of 5 minutes, the side with more people in the 40 metre ring gets a point every second. The first with 180 wins; after 10 minutes the holder keeps the zone.
- A zone that changed hands is protected for 12 hours. A failed takeover makes it quiet for 30 minutes. Police are told when shots start (`Config.PoliceAlert`).

## Police searches
rsg-police has no warrants of its own, so they are part of this resource (`Config.Raid`).
1. **A reason.** A gang gives one when it starts shooting for territory: a hit or takeover, or the start of the fight after the warning. It counts for 60 minutes. A gang that is only attacked gives none.
2. **The warrant.** An officer on duty of grade 1 or higher types `/gangwarrant` for a list of the gangs there is a reason for, and `/gangwarrant <tag>` for the warrant. When police force the door of a drug lab whose owner is in a gang (rsg-drugs 1.1.3), the warrant comes by itself. Either way the gang needs a hideout and enough members online, the same number as for a takeover.
3. **The search.** Every officer on duty sees the hideout on the map for 30 minutes, except officers who are in that gang. At the hideout it takes 10 seconds to force. After that officers can look into the stash for 10 minutes and take things out.

The gang is not told about the warrant, only when the stash is opened. It is also in the gang's history. The gang bank is safe. The same gang can be searched once in 12 hours. Warrants and waiting times are kept in memory, so a restart forgets them. What officers take is in the Discord log of rsg-inventory.

## Money reasons
`service:gang`, `service:gang_hideout`, `refund:gang`, `transfer:gang_bank` (in and out of the gang bank), `crime:gang_cut` (the reward) and `crime:gang_lost` (the bank of a gang whose last member was deleted). The reward has no line in rsg-economy's automatic balance, because it follows crimes that are already in it.

## Staff
`/gangadmin list` · `end <gang>` · `zone <zone> <gang, 0 for the NPC gang>` · `influence <zone> <gang> <points>` (also ends the wait for the next hit) · `stop <zone>`. Gangs by their number and zones by their key, as in `list`. Also works in the server console. `end` deletes the gang with its bank and stash.

## Exports and events (server)
- `exports['rsg-gangs']:GetGang(src)`: `{ id, name, tag, grade }` or nil.
- `exports['rsg-gangs']:GetZone(coords)`: `{ key, label, gang }` or nil; `gang` is nil when an NPC gang holds it.
- Listens to `rsg-core:server:moneyChanged`, `rsg-core:server:playerDied`, `rsg-drugs:server:harvested (src, door, share)` and `rsg-drugs:server:raided (src, owner)`.

To let another crime count, add its ledger reason to `Config.Crimes`.

## Tables
`rsg_gangs`, `rsg_gangs_members`, `rsg_gangs_zones`, `rsg_gangs_influence` (saved every 5 minutes and on stop), `rsg_gangs_log` (30 days).

## Not included
- Hired hit squads.
- Players without a gang do not see the zones on the map (`Config.Blips.everyone = true` shows them).

## To check in game
- The coloured areas on the big map, and that they line up with the neighbourhoods.
- The 16 meeting points: on the ground, reachable, not inside something.
- NPC gangs: they appear on pavements around the point, attack, and are counted when they are down. Is it too easy or too hard for one or two players? (`Config.Guards`, `Config.Fight.waves`)
- Knocking out a member of another gang gives 5 points (this uses the server native `GetPedSourceOfDeath`).
- The ring and the panel during a fight between two player gangs; this needs at least 3 players.
- `/g` reaches the gang only.
- A police search: the mark on the map, the animation at the hideout, and the stash opening after it.

## Discord log
Uses the shared webhook system of rsg-core, channel `gangs`. Set `set rsg_webhook_gangs "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `started`, `ended`, `leader`, `hideout` (`Config.LogGang`), `joined`, `left`, `kicked` (`LogMembers`), `deposit`, `withdraw` (`LogMoney`, `LogMoneyMin`), `fight`, `won`, `lost`, `faded` (`LogTurf`), `warrant`, `raid` (`LogRaids`), `admin` (`LogAdmin`). Use `/webhooktest gangs` to check it.

## 1.1.1
Pay for getaway driving (rsg-getaway, `crime:getaway`) counts for the zone the safehouse is in.

## 1.2.0: weapon smuggling
Weapon smuggling (rsg-smuggling) can be paid from the gang bank, by members who may take money out. The order shows in the gang's log. Selling the weapons (`crime:smuggling`) counts for the zone the buyer stands in.

Two new server exports for other resources:
- `BankTake(src, amount, reason, text)`: takes money for something the gang buys, for a member with the `withdraw` right. Returns true, or false and `err_no_gang`, `err_rank`, `err_funds` or another error key.
- `BankAdd(gangId, amount, reason, text)`: puts money in. Returns true, or false and `wait` (still starting), `gone` or `full`.

`reason` is for the money ledger, `text` is shown in the gang's log.

## 1.2.1: fixes
The bank of a gang that is ended is no longer lost when the leader leaves the server at that moment. Needs rsg-core 2.24.0.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store

## 1.2.2: ATM robberies
Money from a cash machine (rsg-atmrobbery, `crime:atmrobbery`) counts for the zone the robber gets away in.
