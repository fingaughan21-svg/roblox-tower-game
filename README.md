# 🌪️ SURVIVE DISASTER TOWER! 🚁

You're trapped on the ground floor of a tower. The exit is boarded up and the only way out is to **radio for help from the roof**. Climb 20 floors, survive a different disaster on each one, and get rescued by helicopter.

## Quick start

**Option A: just open it.** Open `build/SurviveDisasterTower.rbxlx` in Roblox Studio and press **Play**.
The whole map (lobby, 20 floors, roof) is built by script when the server starts, so the Workspace looks empty in Edit mode. That's expected.

**Option B: live-sync with [Rojo](https://rojo.space)** (recommended while developing):
```bash
rojo serve
```
Then connect from the Rojo plugin in Studio. To rebuild the place file:
```bash
rojo build default.project.json -o build/SurviveDisasterTower.rbxlx
```

**Saving data in Studio:** turn on *Game Settings → Security → Enable Studio Access to API Services*. Without it the game still runs, but progress isn't saved.

## How it plays

1. **Lobby (ground floor):** a torch-lit great hall: flagstone floor, a roaring fire pit, chandeliers, barred moonlit windows and old prison cells. It holds the magic **TOWER I** archway (or the big ▶ PLAY button), and sealed **TOWER II / III** archways behind iron portcullises. There's also the **Royal Vault** (VIP area: its golden portcullis rises only for VIPs), the merchant's stall, a daily treasure chest, a secret-codes stone tablet, crystal game pass pedestals, the **Hall of Escapers** leaderboard and the chained-up exit.
2. **Each floor:** you wait in a glass-walled safe room while a 10-second countdown runs. Then everyone is dropped into the arena and the disaster starts. Survive the timer and you're lifted to the next floor with coins and confetti. If you die, you respawn in that floor's safe room and try again. Your checkpoint is saved.
3. **Roof:** use the radio, the rescue helicopter flies in, you get a big coin reward and a Win, and you're sent back to the lobby to climb again.

### The 20 disasters (`src/server/Disasters/`)
| # | Disaster | # | Disaster |
|---|---|---|---|
| 1 | 🌊 Rising Flood | 11 | ⚡ Lightning Storm |
| 2 | 🌋 Earthquake (falling rocks) | 12 | 🔥 The Floor Is Lava |
| 3 | 🏐 Bouncy Ball Mayhem | 13 | 🐝 Angry Bee Swarm |
| 4 | 💩 Sewage Leak (flying poop + sludge) | 14 | 🏜️ Sandstorm (wind + cactus walls) |
| 5 | ❄️ Blizzard (find campfires, rolling snowballs) | 15 | 🔴 Laser Grid |
| 6 | 🌪️ Tornado | 16 | 🧀 Cheese Tsunami |
| 7 | 🦆 Exploding Rubber Ducks | 17 | 🪩 Disco Colour Drop |
| 8 | ☔ Acid Rain (moving umbrellas) | 18 | 👽 Alien Invasion |
| 9 | ☄️ Meteor Shower | 19 | 🕳️ Black Hole |
| 10 | 🤖 Robo Vacuum Rampage | 20 | 💀 Mega Meltdown (several at once) |

To add or swap a disaster, create a module in `src/server/Disasters/` that returns `function(ctx)`, then point a floor at it in `Config.Disasters`. `DisasterKit.lua` gives you helpers such as `ctx:Drop`, `ctx:AddHazard`, `ctx:Warn`, `ctx:Explode`, `ctx:Every`, `ctx:Fx` and `ctx:HideProps`, and it cleans up automatically when the disaster ends.

## Monetisation (what's in, and how to switch it on)

| Type | Item | Suggested R$ |
|---|---|---|
| Game Pass | 👑 VIP: lounge access, gold name, [VIP] chat tag, +25% coins, VIP chest | 299 |
| Game Pass | 💰 2x Coins | 199 |
| Game Pass | ⚡ Speed Coil / 🪐 Gravity Coil | 149 each |
| Game Pass | 🌈 Rainbow Trail | 99 |
| Dev Product | ⏭️ Skip Floor (also offered on the death screen) | 25 |
| Dev Product | 💖 Revive where you fell (death screen) | 15 |
| Dev Product | 🛡️ Bubble Shield: immune for one disaster | 35 |
| Dev Product | 🪙 Coin packs: 1k / 5k / 15k | 49 / 199 / 499 |

**Setup:** create the passes and products in the Creator Dashboard, then paste their IDs into `Config.GamePasses` / `Config.Products` in `src/shared/Config.lua`.
While an ID is `0`, "buying" it **in Studio grants it for free**, so you can test everything. In a live server, an ID of `0` shows "Coming soon".

**Free things that bring players back:** daily reward with a 7-day streak (the window pops up when a reward is waiting), codes (`RELEASE`, `DISASTER`, `POOP`, `TOWER`), coins to collect inside arenas, rank titles over your head (Newbie → UNSTOPPABLE), and a coin shop with 6 trails plus Speed, Health and Jump upgrades.

## Project layout
```
src/shared/Config.lua          all tunable numbers: floors, timings, rewards, prices, codes, ranks
src/server/Main.server.lua     boots everything
src/server/WorldBuilder.lua    builds the lobby, floors, roof and lighting
src/server/TowerManager.lua    round loop per floor, checkpoints, deaths, revive/skip, roof escape
src/server/DisasterKit.lua     shared helpers for disasters (hazards, drops, explosions, cleanup)
src/server/Disasters/*.lua     one module per disaster
src/server/PlayerData.lua      DataStore saves, coins, upgrades, trails, overhead tags, coils
src/server/Monetization.lua    game passes + developer products (ProcessReceipt)
src/server/Leaderboard.lua     global Top Escapers board (OrderedDataStore)
src/client/*.lua               HUD, shop/store/daily/codes windows, weather + screen effects
```

## Visual theme
Dungeon tower: stone, wood, iron and gold, lit by flickering torches, braziers and chandeliers. Each floor is a stone chamber with its own coloured heraldic banners (`Config.FloorColors`), and players wait in a barred holding cell. The roof is a castle battlement with turrets and a signal fire. Disaster hazards stay bright on purpose so kids can always see what to dodge. Palette and props live at the top of `WorldBuilder.lua`; UI colours are in `src/client/UI.lua`.

## Tuning tips
- Difficulty: `Config.BaseDisasterTime` / `DisasterTimePerFloor`, plus the damage numbers inside each disaster module.
- Wind, tornado and black-hole pull strength is the `strength` value sent with `ctx:Fx("Force", ...)`.
- Rewards: `CoinsPerFloorBase`, `CoinsPerFloorStep`, `CoinsForEscape`.
- Sound: only a built-in UI ping is used. Add your own music and SFX asset IDs where you want them.
