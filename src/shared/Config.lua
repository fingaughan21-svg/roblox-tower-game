--!strict
-- Central game configuration. Tweak numbers here to balance the game.
-- Everything (server + client) reads from this module.

local Config = {}

----------------------------------------------------------------------
-- TOWER LAYOUT
----------------------------------------------------------------------
Config.TowerName = "Disaster Tower"
Config.FloorCount = 20 -- floors before the roof
Config.LobbyHalfSize = 110 -- lobby is 220 x 220 studs, centred on the origin
Config.LobbyHeight = 60
Config.FloorFirstY = 100 -- Y of floor 1's slab
Config.FloorSpacing = 50 -- vertical distance between floors
Config.FloorHalfX = 60 -- floor footprint is 120 x 120
Config.FloorHalfZ = 60
Config.ArenaHeight = 40 -- open height inside an arena
Config.AirlockDepth = 22 -- safe waiting room at the back (+Z side) of every floor

----------------------------------------------------------------------
-- ROUND TIMING
----------------------------------------------------------------------
Config.IntermissionTime = 10 -- seconds of countdown in the safe room before a disaster
Config.BaseDisasterTime = 30 -- seconds a disaster lasts on floor 1
Config.DisasterTimePerFloor = 1 -- extra seconds per floor

----------------------------------------------------------------------
-- REWARDS
----------------------------------------------------------------------
Config.CoinsPerFloorBase = 10
Config.CoinsPerFloorStep = 5 -- floor N gives base + N * step
Config.CoinsForEscape = 500
Config.VIPCoinMultiplier = 1.25
Config.DoubleCoinsMultiplier = 2

----------------------------------------------------------------------
-- DISASTERS (one per floor, in climbing order)
-- id must match a ModuleScript in ServerScriptService/Server/Disasters
----------------------------------------------------------------------
export type DisasterInfo = {
	id: string,
	name: string,
	emoji: string,
	tip: string,
	color: Color3,
	death: string, -- shown on the death screen
}

Config.Disasters = {
	{ id = "Flood", name = "RISING FLOOD", emoji = "🌊", tip = "Climb the platforms before the water gets you!", color = Color3.fromRGB(40, 150, 255), death = "You got washed away!" },
	{ id = "Earthquake", name = "EARTHQUAKE", emoji = "🌋", tip = "Watch for shadows - rocks are falling!", color = Color3.fromRGB(170, 120, 70), death = "Bonk! A rock fell on you!" },
	{ id = "BouncyBalls", name = "BOUNCY BALL MAYHEM", emoji = "🏐", tip = "Dodge the giant bouncing balls!", color = Color3.fromRGB(255, 90, 170), death = "BOING! You got bounced!" },
	{ id = "Sewage", name = "SEWAGE LEAK", emoji = "💩", tip = "The pipes burst! Dodge the flying poop!", color = Color3.fromRGB(130, 85, 40), death = "SPLAT! Covered in poop!" },
	{ id = "Blizzard", name = "BLIZZARD", emoji = "❄️", tip = "Stay near a campfire or you'll freeze!", color = Color3.fromRGB(170, 230, 255), death = "Brrr! You froze solid!" },
	{ id = "Tornado", name = "TORNADO", emoji = "🌪️", tip = "Run from the twister!", color = Color3.fromRGB(150, 160, 170), death = "Whoooosh! Sucked into the tornado!" },
	{ id = "RubberDucks", name = "EXPLODING RUBBER DUCKS", emoji = "🦆", tip = "Ducks blink red before they go BOOM!", color = Color3.fromRGB(255, 220, 40), death = "QUACK-BOOM! A duck exploded!" },
	{ id = "AcidRain", name = "ACID RAIN", emoji = "☔", tip = "Hide under the umbrellas - they move!", color = Color3.fromRGB(120, 255, 60), death = "Sizzle! Melted by acid rain!" },
	{ id = "Meteors", name = "METEOR SHOWER", emoji = "☄️", tip = "Get out of the red circles!", color = Color3.fromRGB(255, 110, 30), death = "KABOOM! Hit by a meteor!" },
	{ id = "RoboVacuum", name = "ROBO VACUUM RAMPAGE", emoji = "🤖", tip = "Jump on the platforms - don't get vacuumed!", color = Color3.fromRGB(90, 90, 110), death = "Slurrrp! Vacuumed up!" },
	{ id = "Lightning", name = "LIGHTNING STORM", emoji = "⚡", tip = "Keep moving - lightning follows you!", color = Color3.fromRGB(255, 255, 120), death = "ZAP! Struck by lightning!" },
	{ id = "LavaFloor", name = "THE FLOOR IS LAVA", emoji = "🔥", tip = "Flashing tiles turn into lava!", color = Color3.fromRGB(255, 60, 0), death = "Ouch! The floor WAS lava!" },
	{ id = "Bees", name = "ANGRY BEE SWARM", emoji = "🐝", tip = "Bees chase you - keep running!", color = Color3.fromRGB(255, 200, 0), death = "BZZZT! Stung by bees!" },
	{ id = "Sandstorm", name = "SANDSTORM", emoji = "🏜️", tip = "Fight the wind - don't touch the cactus wall!", color = Color3.fromRGB(230, 190, 120), death = "Ouch! Blown into a cactus!" },
	{ id = "Lasers", name = "LASER GRID", emoji = "🔴", tip = "Jump over the low lasers!", color = Color3.fromRGB(255, 30, 60), death = "Pew pew! Lasered!" },
	{ id = "CheeseTsunami", name = "CHEESE TSUNAMI", emoji = "🧀", tip = "Get up high or jump the cheese waves!", color = Color3.fromRGB(255, 210, 60), death = "Cheesed! Drowned in nacho cheese!" },
	{ id = "DiscoDrop", name = "DISCO COLOR DROP", emoji = "🪩", tip = "Stand on the colour that's called out!", color = Color3.fromRGB(200, 80, 255), death = "Wrong colour! Fell into the lava!" },
	{ id = "Aliens", name = "ALIEN INVASION", emoji = "👽", tip = "Stay out of the tractor beams!", color = Color3.fromRGB(80, 255, 120), death = "ABDUCTED by aliens!" },
	{ id = "BlackHole", name = "BLACK HOLE", emoji = "🕳️", tip = "Run AWAY from the middle!", color = Color3.fromRGB(110, 40, 200), death = "Spaghettified by the black hole!" },
	{ id = "MegaMeltdown", name = "MEGA MELTDOWN", emoji = "💀", tip = "EVERYTHING at once! Survive to reach the roof!", color = Color3.fromRGB(255, 0, 90), death = "The Mega Meltdown got you!" },
} :: { DisasterInfo }

function Config.GetDisaster(floor: number): DisasterInfo?
	return Config.Disasters[floor]
end

function Config.DisasterTime(floor: number): number
	return Config.BaseDisasterTime + floor * Config.DisasterTimePerFloor
end

function Config.FloorReward(floor: number): number
	return Config.CoinsPerFloorBase + floor * Config.CoinsPerFloorStep
end

-- Each floor gets its own bright theme colour (cycles through this list)
Config.FloorColors = { -- heraldic banner colours
	Color3.fromRGB(150, 28, 34), -- crimson
	Color3.fromRGB(40, 60, 150), -- royal blue
	Color3.fromRGB(30, 110, 60), -- emerald
	Color3.fromRGB(110, 40, 130), -- purple
	Color3.fromRGB(190, 120, 20), -- amber
	Color3.fromRGB(20, 110, 120), -- teal
	Color3.fromRGB(170, 70, 20), -- rust
	Color3.fromRGB(60, 60, 70), -- iron
}

----------------------------------------------------------------------
-- MONETISATION
-- 1. Create Game Passes / Developer Products in the Creator Dashboard.
-- 2. Paste their IDs below.
-- While an ID is 0, buying it inside Roblox Studio grants it for free so you
-- can test everything. In a live game an ID of 0 is simply "not for sale".
----------------------------------------------------------------------
export type PassInfo = { key: string, id: number, name: string, price: number, emoji: string, desc: string }
export type ProductInfo = { key: string, id: number, name: string, price: number, emoji: string, desc: string, coins: number? }

Config.GamePasses = {
	{ key = "VIP", id = 0, name = "VIP", price = 299, emoji = "👑", desc = "VIP lounge, golden name, [VIP] chat tag, +25% coins & free VIP chest!" },
	{ key = "DoubleCoins", id = 0, name = "2x Coins", price = 199, emoji = "💰", desc = "Earn DOUBLE coins forever!" },
	{ key = "SpeedCoil", id = 0, name = "Speed Coil", price = 149, emoji = "⚡", desc = "Run super fast - outrun any disaster!" },
	{ key = "GravityCoil", id = 0, name = "Gravity Coil", price = 149, emoji = "🪐", desc = "Jump to the moon with low gravity!" },
	{ key = "RainbowTrail", id = 0, name = "Rainbow Trail", price = 99, emoji = "🌈", desc = "Leave a sparkly rainbow behind you!" },
} :: { PassInfo }

Config.Products = {
	{ key = "SkipFloor", id = 0, name = "Skip Floor", price = 25, emoji = "⏭️", desc = "Too hard? Skip straight to the next floor!" },
	{ key = "Revive", id = 0, name = "Revive", price = 15, emoji = "💖", desc = "Come back to life right where you fell!" },
	{ key = "Shield", id = 0, name = "Bubble Shield", price = 35, emoji = "🛡️", desc = "Become immune to the next disaster!" },
	{ key = "Coins1", id = 0, name = "Pile of Coins", price = 49, emoji = "🪙", desc = "+1,000 coins", coins = 1000 },
	{ key = "Coins2", id = 0, name = "Bag of Coins", price = 199, emoji = "💰", desc = "+5,000 coins", coins = 5000 },
	{ key = "Coins3", id = 0, name = "Vault of Coins", price = 499, emoji = "🏦", desc = "+15,000 coins (BEST VALUE!)", coins = 15000 },
} :: { ProductInfo }

----------------------------------------------------------------------
-- COIN SHOP
----------------------------------------------------------------------
export type TrailInfo = { key: string, name: string, price: number, colors: { Color3 }, pass: string? }

Config.Trails = {
	{ key = "Sky", name = "Sky Blue", price = 100, colors = { Color3.fromRGB(80, 200, 255), Color3.fromRGB(255, 255, 255) } },
	{ key = "Slime", name = "Toxic Slime", price = 250, colors = { Color3.fromRGB(120, 255, 40), Color3.fromRGB(20, 120, 0) } },
	{ key = "Candy", name = "Candy Pop", price = 500, colors = { Color3.fromRGB(255, 120, 200), Color3.fromRGB(120, 220, 255) } },
	{ key = "Fire", name = "Blazing Fire", price = 900, colors = { Color3.fromRGB(255, 240, 0), Color3.fromRGB(255, 40, 0) } },
	{ key = "Gold", name = "Pure Gold", price = 2000, colors = { Color3.fromRGB(255, 220, 80), Color3.fromRGB(200, 140, 0) } },
	{ key = "Galaxy", name = "Galaxy", price = 5000, colors = { Color3.fromRGB(120, 0, 255), Color3.fromRGB(0, 200, 255) } },
	{ key = "Rainbow", name = "RAINBOW", price = 0, pass = "RainbowTrail", colors = {
		Color3.fromRGB(255, 0, 0), Color3.fromRGB(255, 160, 0), Color3.fromRGB(255, 255, 0),
		Color3.fromRGB(0, 255, 0), Color3.fromRGB(0, 160, 255), Color3.fromRGB(160, 0, 255),
	} },
} :: { TrailInfo }

export type UpgradeInfo = { key: string, name: string, emoji: string, desc: string, maxLevel: number, baseCost: number, costGrowth: number, perLevel: number }

Config.Upgrades = {
	{ key = "Speed", name = "Speedy Shoes", emoji = "👟", desc = "+1.5 walk speed per level", maxLevel = 5, baseCost = 150, costGrowth = 2, perLevel = 1.5 },
	{ key = "Health", name = "Tough Skin", emoji = "❤️", desc = "+15 max health per level", maxLevel = 5, baseCost = 200, costGrowth = 2, perLevel = 15 },
	{ key = "Jump", name = "Springy Legs", emoji = "🦘", desc = "+4 jump power per level", maxLevel = 5, baseCost = 120, costGrowth = 2, perLevel = 4 },
} :: { UpgradeInfo }

function Config.UpgradeCost(info: UpgradeInfo, currentLevel: number): number
	return math.floor(info.baseCost * info.costGrowth ^ currentLevel)
end

----------------------------------------------------------------------
-- DAILY REWARD, CODES, RANKS
----------------------------------------------------------------------
Config.DailyCooldown = 20 * 60 * 60 -- 20 hours
Config.DailyRewards = { 50, 75, 100, 150, 200, 300, 750 } -- day 1..7 of a streak (repeats day 7)
Config.VIPChestCoins = 250
Config.VIPChestCooldown = 12 * 60 * 60

-- Codes are case-insensitive. Add new ones for updates to bring players back!
Config.Codes = {
	RELEASE = 250,
	DISASTER = 150,
	POOP = 100,
	TOWER = 200,
}

Config.Ranks = { -- title over your head, by number of escapes (wins)
	{ wins = 0, title = "Newbie", color = Color3.fromRGB(200, 200, 200) },
	{ wins = 1, title = "Survivor", color = Color3.fromRGB(120, 255, 120) },
	{ wins = 3, title = "Daredevil", color = Color3.fromRGB(80, 200, 255) },
	{ wins = 10, title = "Disaster Master", color = Color3.fromRGB(200, 100, 255) },
	{ wins = 25, title = "Tower Legend", color = Color3.fromRGB(255, 200, 0) },
	{ wins = 100, title = "UNSTOPPABLE", color = Color3.fromRGB(255, 50, 80) },
}

function Config.GetRank(wins: number)
	local best = Config.Ranks[1]
	for _, r in Config.Ranks do
		if wins >= r.wins then
			best = r
		end
	end
	return best
end

-- Future towers shown as locked portals in the lobby
Config.FutureTowers = {
	{ name = "TOWER II", subtitle = "Volcano Spire", color = Color3.fromRGB(255, 80, 0) },
	{ name = "TOWER III", subtitle = "Sky Fortress", color = Color3.fromRGB(120, 80, 255) },
}

----------------------------------------------------------------------
-- GEOMETRY HELPERS (shared so client & server agree)
----------------------------------------------------------------------
function Config.FloorY(floor: number): number
	return Config.FloorFirstY + (floor - 1) * Config.FloorSpacing
end

-- The arena is the -Z part of the floor, the airlock is the +Z strip.
function Config.ArenaBounds(floor: number): (Vector3, Vector3)
	local y = Config.FloorY(floor)
	local zSplit = Config.FloorHalfZ - Config.AirlockDepth
	local center = Vector3.new(0, y + Config.ArenaHeight / 2, (-Config.FloorHalfZ + zSplit) / 2)
	local size = Vector3.new(Config.FloorHalfX * 2, Config.ArenaHeight, Config.FloorHalfZ + zSplit)
	return center, size
end

function Config.AirlockSpawn(floor: number): CFrame
	local y = Config.FloorY(floor)
	local z = Config.FloorHalfZ - Config.AirlockDepth / 2
	return CFrame.new(0, y + 4, z) * CFrame.Angles(0, 0, 0)
end

return Config
