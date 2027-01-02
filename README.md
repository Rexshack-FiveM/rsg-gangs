# rsg-gangs

Player gangs with territory, for the RSG framework (FiveM for GTA V Enhanced). Version 1.1.0. Not tested in game yet: see "To check in game" in DOCS.md.

- **Start a gang** for $25,000: name, tag, colour, four ranks (prospect, member, officer, leader), a gang bank and a hideout with a shared stash.
- **16 zones**, from Davis to Paleto Bay. NPC gangs such as the Ballas, the Vagos and The Lost MC hold all of them at first.
- **Influence**: gangs earn it in a zone by selling to street dealers, robbing stores and stash houses, stealing cars, running drug labs, beating the NPC gang there and winning fights against other gangs. It drops every day, so a gang that stops turning up loses the zone.
- **Takeovers**: with 40 influence a gang can take a zone at its meeting point. Against an NPC gang it is three waves. Against a player gang there is a warning of 5 minutes, then the side with more people in the ring for 3 minutes wins.
- **Fair**: a player gang can only be attacked while enough of its members are online, and not in the first 12 hours after it took the zone.
- **Reward**: 10% of the crime money made in the zone, at most $3,000 a day for each gang. The seller loses nothing.
- **Police searches**: officers on duty can get a warrant after a gang fight or a raid on a member's drug lab, and search the gang's stash.

## Commands
| Command | What it does |
|---|---|
| `/gang` | The gang page. Players can bind a key to it in the game's settings |
| `/g <message>` | Talk to your gang (needs rsg-chat) |
| `/gangwarrant [tag]` | Police on duty, grade 1 and up: ask for a warrant. Without a tag it lists the gangs there is a reason for |
| `/gangadmin` | Staff (`rsg.admin`): list, end, zone, influence, stop. See DOCS.md |

## Install
1. Put `rsg-gangs` in your resources. It needs rsg-core 2.19.3, rsg-inventory and oxmysql. rsg-target, rsg-chat, rsg-economy, rsg-reputation, rsg-police and rsg-drugs 1.1.3 are used when they run.
2. Add `ensure rsg-gangs` to server.cfg after them (after rsg-drugs is fine).
3. The tables are made on the first start. To do it by hand, import `sql/rsg-gangs.sql`.

## Discord log
Uses the shared webhook system of rsg-core, channel `gangs`. Set `set rsg_webhook_gangs "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: gangs started and ended, new leaders and hideouts (`Config.LogGang`), members (`Config.LogMembers`), the gang bank from `Config.LogMoneyMin` dollars (`Config.LogMoney`), fights and zones (`Config.LogTurf`), warrants and searches (`Config.LogRaids`) and staff commands (`Config.LogAdmin`).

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
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## 1.2.2: ATM robberies
Money from a cash machine (rsg-atmrobbery, `crime:atmrobbery`) counts for the zone the robber gets away in.

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
