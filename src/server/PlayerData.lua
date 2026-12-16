-- Player profiles: loading, saving, coins, upgrades, trails and character stats.
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)

local PlayerData = {}

local STORE_NAME = "DisasterTower_v1"
local store: DataStore? = nil
local winsStore: OrderedDataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
	local ok2, result2 = pcall(function()
		return DataStoreService:GetOrderedDataStore("DisasterTower_Wins_v1")
	end)
	if ok2 then
		winsStore = result2
	end
end
PlayerData.WinsStore = winsStore

export type Profile = {
	Coins: number,
	TotalCoins: number,
	Wins: number,
	BestFloor: number,
	Checkpoint: number,
	Trails: { [string]: boolean },
	EquippedTrail: string,
	Upgrades: { [string]: number },
	LastDaily: number,
	DailyStreak: number,
	LastVIPChest: number,
	Codes: { [string]: boolean },
	Passes: { [string]: boolean }, -- only used for passes granted in Studio testing
	Shields: number,
}

local function defaultProfile(): Profile
	return {
		Coins = 0,
		TotalCoins = 0,
		Wins = 0,
		BestFloor = 0,
		Checkpoint = 1,
		Trails = {},
		EquippedTrail = "",
		Upgrades = { Speed = 0, Health = 0, Jump = 0 },
		LastDaily = 0,
		DailyStreak = 0,
		LastVIPChest = 0,
		Codes = {},
		Passes = {},
		Shields = 0,
	}
end

local profiles: { [Player]: Profile } = {}
local ownedPasses: { [Player]: { [string]: boolean } } = {}

local loadedEvent = Instance.new("BindableEvent")
PlayerData.Loaded = loadedEvent.Event -- (player)

function PlayerData.Get(player: Player): Profile?
	return profiles[player]
end

function PlayerData.WaitFor(player: Player): Profile?
	local t = 0
	while not profiles[player] and player.Parent and t < 30 do
		t += task.wait(0.1)
	end
	return profiles[player]
end

----------------------------------------------------------------------
-- Passes
----------------------------------------------------------------------
function PlayerData.HasPass(player: Player, key: string): boolean
	local owned = ownedPasses[player]
	if owned and owned[key] then
		return true
	end
	local p = profiles[player]
	return p ~= nil and p.Passes[key] == true
end

function PlayerData.GrantPass(player: Player, key: string)
	ownedPasses[player] = ownedPasses[player] or {}
	ownedPasses[player][key] = true
	local p = profiles[player]
	if p and RunService:IsStudio() then
		p.Passes[key] = true
	end
	if key == "RainbowTrail" and p then
		p.Trails.Rainbow = true
		p.EquippedTrail = "Rainbow"
	end
	player:SetAttribute("VIP", PlayerData.HasPass(player, "VIP"))
	PlayerData.Sync(player)
	PlayerData.ApplyCharacter(player)
end

local function loadPasses(player: Player)
	local owned = {}
	for _, pass in Config.GamePasses do
		if pass.id ~= 0 then
			local ok, has = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.id)
			end)
			if ok and has then
				owned[pass.key] = true
			end
		end
	end
	ownedPasses[player] = owned
end

----------------------------------------------------------------------
-- Coins
----------------------------------------------------------------------
function PlayerData.CoinMultiplier(player: Player): number
	local m = 1
	if PlayerData.HasPass(player, "DoubleCoins") then
		m *= Config.DoubleCoinsMultiplier
	end
	if PlayerData.HasPass(player, "VIP") then
		m *= Config.VIPCoinMultiplier
	end
	return m
end

-- Adds coins. If boosted, pass multipliers apply. Returns the amount actually added.
function PlayerData.AddCoins(player: Player, amount: number, boosted: boolean?): number
	local p = profiles[player]
	if not p then
		return 0
	end
	if boosted then
		amount = math.floor(amount * PlayerData.CoinMultiplier(player))
	end
	p.Coins += amount
	if amount > 0 then
		p.TotalCoins += amount
	end
	PlayerData.Sync(player)
	Remotes.Fire(player, "CoinsGained", amount)
	return amount
end

function PlayerData.Spend(player: Player, amount: number): boolean
	local p = profiles[player]
	if not p or p.Coins < amount then
		return false
	end
	p.Coins -= amount
	PlayerData.Sync(player)
	return true
end

----------------------------------------------------------------------
-- Sync to client (attributes for quick reads + full snapshot)
----------------------------------------------------------------------
function PlayerData.Snapshot(player: Player)
	local p = profiles[player]
	if not p then
		return nil
	end
	local passes = {}
	for _, pass in Config.GamePasses do
		passes[pass.key] = PlayerData.HasPass(player, pass.key)
	end
	return {
		Coins = p.Coins,
		Wins = p.Wins,
		BestFloor = p.BestFloor,
		Checkpoint = p.Checkpoint,
		Trails = p.Trails,
		EquippedTrail = p.EquippedTrail,
		Upgrades = p.Upgrades,
		LastDaily = p.LastDaily,
		DailyStreak = p.DailyStreak,
		LastVIPChest = p.LastVIPChest,
		Shields = p.Shields,
		Passes = passes,
		ServerTime = os.time(),
	}
end

function PlayerData.Sync(player: Player)
	local p = profiles[player]
	if not p then
		return
	end
	player:SetAttribute("Coins", p.Coins)
	player:SetAttribute("Wins", p.Wins)
	player:SetAttribute("BestFloor", p.BestFloor)
	player:SetAttribute("Checkpoint", p.Checkpoint)
	local ls = player:FindFirstChild("leaderstats")
	if ls then
		(ls:FindFirstChild("Coins") :: IntValue).Value = p.Coins;
		(ls:FindFirstChild("Wins") :: IntValue).Value = p.Wins;
		(ls:FindFirstChild("Best Floor") :: IntValue).Value = p.BestFloor
	end
	Remotes.Fire(player, "Data", PlayerData.Snapshot(player))
end

----------------------------------------------------------------------
-- Character stats, trail, overhead tag, coils
----------------------------------------------------------------------
local function upgradeValue(p: Profile, key: string): number
	for _, u in Config.Upgrades do
		if u.key == key then
			return (p.Upgrades[key] or 0) * u.perLevel
		end
	end
	return 0
end

function PlayerData.UpdateMovement(player: Player)
	local p = profiles[player]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not p or not hum or not char then
		return
	end
	local slow = player:GetAttribute("SlowMult")
	local coil = char:GetAttribute("CoilSpeed") or 0
	local speed = (16 + upgradeValue(p, "Speed") + coil) * (typeof(slow) == "number" and slow or 1)
	hum.WalkSpeed = speed
	hum.UseJumpPower = true
	hum.JumpPower = 50 + upgradeValue(p, "Jump")
end

local function findTrail(key: string)
	for _, t in Config.Trails do
		if t.key == key then
			return t
		end
	end
	return nil
end

local function applyTrail(player: Player, char: Model)
	local p = profiles[player]
	local root = char:FindFirstChild("HumanoidRootPart")
	if not p or not root then
		return
	end
	local old = root:FindFirstChild("ShopTrail")
	if old then
		old:Destroy()
	end
	local info = findTrail(p.EquippedTrail)
	if not info then
		return
	end
	local a0 = root:FindFirstChild("TrailA0") :: Attachment? or Instance.new("Attachment")
	a0.Name = "TrailA0"
	a0.Position = Vector3.new(0, 0.8, 0)
	a0.Parent = root
	local a1 = root:FindFirstChild("TrailA1") :: Attachment? or Instance.new("Attachment")
	a1.Name = "TrailA1"
	a1.Position = Vector3.new(0, -0.8, 0)
	a1.Parent = root
	local keypoints = {}
	local n = #info.colors
	for i, c in info.colors do
		table.insert(keypoints, ColorSequenceKeypoint.new(n == 1 and 0 or (i - 1) / (n - 1), c))
	end
	if n == 1 then
		table.insert(keypoints, ColorSequenceKeypoint.new(1, info.colors[1]))
	end
	local trail = Instance.new("Trail")
	trail.Name = "ShopTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(keypoints)
	trail.Lifetime = 0.7
	trail.LightEmission = 0.8
	trail.FaceCamera = true
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.Parent = root
end

local function applyTag(player: Player, char: Model)
	local p = profiles[player]
	local head = char:FindFirstChild("Head")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not p or not head or not hum then
		return
	end
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local old = head:FindFirstChild("OverheadTag")
	if old then
		old:Destroy()
	end
	local rank = Config.GetRank(p.Wins)
	local vip = PlayerData.HasPass(player, "VIP")
	local gui = Instance.new("BillboardGui")
	gui.Name = "OverheadTag"
	gui.Size = UDim2.fromOffset(220, 60)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 80
	gui.AlwaysOnTop = false
	local nameLabel = Instance.new("TextLabel")
	nameLabel.BackgroundTransparency = 1
	nameLabel.Size = UDim2.new(1, 0, 0.55, 0)
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextScaled = true
	nameLabel.Text = (vip and "👑 " or "") .. player.DisplayName
	nameLabel.TextColor3 = vip and Color3.fromRGB(255, 215, 0) or Color3.new(1, 1, 1)
	nameLabel.TextStrokeTransparency = 0
	nameLabel.Parent = gui
	local rankLabel = Instance.new("TextLabel")
	rankLabel.BackgroundTransparency = 1
	rankLabel.Position = UDim2.fromScale(0, 0.55)
	rankLabel.Size = UDim2.new(1, 0, 0.45, 0)
	rankLabel.Font = Enum.Font.FredokaOne
	rankLabel.TextScaled = true
	rankLabel.Text = rank.title .. "  🏆" .. p.Wins
	rankLabel.TextColor3 = rank.color
	rankLabel.TextStrokeTransparency = 0
	rankLabel.Parent = gui
	gui.Parent = head
end

local function makeCoil(name: string, color: Color3): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.6, 1.6, 0.6)
	handle.Color = color
	handle.Material = Enum.Material.Neon
	handle.CanCollide = false
	handle.Massless = true
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 6
	light.Parent = handle
	handle.Parent = tool
	return tool
end

local function giveCoils(player: Player, char: Model)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	if PlayerData.HasPass(player, "SpeedCoil") and not backpack:FindFirstChild("Speed Coil") then
		local tool = makeCoil("Speed Coil", Color3.fromRGB(255, 40, 40))
		tool.Equipped:Connect(function()
			char:SetAttribute("CoilSpeed", 12)
			PlayerData.UpdateMovement(player)
		end)
		tool.Unequipped:Connect(function()
			char:SetAttribute("CoilSpeed", 0)
			PlayerData.UpdateMovement(player)
		end)
		tool.Parent = backpack
	end
	if PlayerData.HasPass(player, "GravityCoil") and not backpack:FindFirstChild("Gravity Coil") then
		local tool = makeCoil("Gravity Coil", Color3.fromRGB(80, 120, 255))
		local force: VectorForce? = nil
		tool.Equipped:Connect(function()
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				return
			end
			local att = root:FindFirstChild("RootAttachment") :: Attachment?
			if not att then
				return
			end
			local mass = 0
			for _, part in char:GetDescendants() do
				if part:IsA("BasePart") then
					mass += part:GetMass()
				end
			end
			force = Instance.new("VectorForce")
			assert(force)
			force.Attachment0 = att
			force.RelativeTo = Enum.ActuatorRelativeTo.World
			force.Force = Vector3.new(0, mass * workspace.Gravity * 0.6, 0)
			force.Parent = root
		end)
		tool.Unequipped:Connect(function()
			if force then
				force:Destroy()
				force = nil
			end
		end)
		tool.Parent = backpack
	end
end

function PlayerData.ApplyCharacter(player: Player)
	local p = profiles[player]
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not p or not char or not hum then
		return
	end
	local maxHealth = 100 + upgradeValue(p, "Health")
	if hum.MaxHealth ~= maxHealth then
		hum.MaxHealth = maxHealth
		hum.Health = maxHealth
	end
	PlayerData.UpdateMovement(player)
	applyTrail(player, char)
	applyTag(player, char)
	giveCoils(player, char)
end

----------------------------------------------------------------------
-- Loading / saving
----------------------------------------------------------------------
local function reconcile(data: any): Profile
	local def = defaultProfile()
	if typeof(data) ~= "table" then
		return def
	end
	for k, v in def do
		if data[k] == nil then
			data[k] = v
		end
	end
	for k, v in def.Upgrades do
		if data.Upgrades[k] == nil then
			data.Upgrades[k] = v
		end
	end
	return data
end

function PlayerData.Save(player: Player)
	local p = profiles[player]
	if not p or not store then
		return
	end
	local ds = store :: DataStore
	local ok, err = pcall(function()
		ds:SetAsync("u_" .. player.UserId, p)
	end)
	if not ok then
		warn("[PlayerData] save failed for", player.Name, err)
	end
	if winsStore and p.Wins > 0 then
		local ws = winsStore :: OrderedDataStore
		pcall(function()
			ws:SetAsync(tostring(player.UserId), p.Wins)
		end)
	end
end

local function onPlayerAdded(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	for _, name in { "Coins", "Wins", "Best Floor" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = ls
	end
	ls.Parent = player

	local data = nil
	if store then
		local ds = store :: DataStore
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return ds:GetAsync("u_" .. player.UserId)
			end)
			if ok then
				data = result
				break
			end
			if RunService:IsStudio() then
				-- usually "API access disabled" in Studio: don't keep the player waiting
				warn("[PlayerData] couldn't load save (enable Studio API access to test saving):", result)
				break
			end
			task.wait(attempt)
		end
	end
	if not player.Parent then
		return
	end
	profiles[player] = reconcile(data)
	loadPasses(player)
	if PlayerData.HasPass(player, "RainbowTrail") then
		profiles[player].Trails.Rainbow = true
	end
	player:SetAttribute("VIP", PlayerData.HasPass(player, "VIP"))
	PlayerData.Sync(player)
	loadedEvent:Fire(player)

	local function onChar(char: Model)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
		char:WaitForChild("HumanoidRootPart", 10)
		if not hum then
			return
		end
		task.wait() -- let default scripts set up
		PlayerData.ApplyCharacter(player)
	end
	player.CharacterAdded:Connect(onChar)
	if player.Character then
		task.spawn(onChar, player.Character)
	end
	player:GetAttributeChangedSignal("SlowMult"):Connect(function()
		PlayerData.UpdateMovement(player)
	end)
end

function PlayerData.Init()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, plr in Players:GetPlayers() do
		task.spawn(onPlayerAdded, plr)
	end
	Players.PlayerRemoving:Connect(function(player)
		PlayerData.Save(player)
		profiles[player] = nil
		ownedPasses[player] = nil
	end)
	game:BindToClose(function()
		local threads = {}
		for _, plr in Players:GetPlayers() do
			table.insert(threads, task.spawn(PlayerData.Save, plr))
		end
		task.wait(RunService:IsStudio() and 1 or 5)
	end)
	task.spawn(function()
		while true do
			task.wait(120)
			for _, plr in Players:GetPlayers() do
				task.spawn(PlayerData.Save, plr)
			end
		end
	end)

	------------------------------------------------------------------
	-- Shop / reward requests
	------------------------------------------------------------------
	Remotes.Handle("GetData", function(player)
		PlayerData.WaitFor(player)
		return PlayerData.Snapshot(player)
	end)

	Remotes.Handle("BuyTrail", function(player, key)
		local p = profiles[player]
		local info = typeof(key) == "string" and findTrail(key)
		if not p or not info then
			return { ok = false, msg = "Unknown trail" }
		end
		if p.Trails[info.key] then
			return { ok = false, msg = "Already owned" }
		end
		if info.pass then
			return { ok = false, msg = "Get the game pass for this one!" }
		end
		if not PlayerData.Spend(player, info.price) then
			return { ok = false, msg = "Not enough coins!" }
		end
		p.Trails[info.key] = true
		p.EquippedTrail = info.key
		PlayerData.Sync(player)
		PlayerData.ApplyCharacter(player)
		return { ok = true, msg = "Bought " .. info.name .. " trail!" }
	end)

	Remotes.Handle("EquipTrail", function(player, key)
		local p = profiles[player]
		if not p or typeof(key) ~= "string" then
			return { ok = false }
		end
		if key ~= "" and not p.Trails[key] then
			return { ok = false, msg = "You don't own that" }
		end
		p.EquippedTrail = key
		PlayerData.Sync(player)
		PlayerData.ApplyCharacter(player)
		return { ok = true }
	end)

	Remotes.Handle("BuyUpgrade", function(player, key)
		local p = profiles[player]
		if not p then
			return { ok = false }
		end
		for _, u in Config.Upgrades do
			if u.key == key then
				local lvl = p.Upgrades[u.key] or 0
				if lvl >= u.maxLevel then
					return { ok = false, msg = "Maxed out!" }
				end
				if not PlayerData.Spend(player, Config.UpgradeCost(u, lvl)) then
					return { ok = false, msg = "Not enough coins!" }
				end
				p.Upgrades[u.key] = lvl + 1
				PlayerData.Sync(player)
				PlayerData.ApplyCharacter(player)
				return { ok = true, msg = u.name .. " is now level " .. (lvl + 1) .. "!" }
			end
		end
		return { ok = false, msg = "Unknown upgrade" }
	end)

	Remotes.Handle("ClaimDaily", function(player)
		local p = profiles[player]
		if not p then
			return { ok = false }
		end
		local now = os.time()
		if now - p.LastDaily < Config.DailyCooldown then
			return { ok = false, msg = "Come back later for your next reward!" }
		end
		-- streak continues if claimed within 48h
		if now - p.LastDaily > 48 * 3600 then
			p.DailyStreak = 0
		end
		p.DailyStreak += 1
		p.LastDaily = now
		local day = math.min(p.DailyStreak, #Config.DailyRewards)
		local amount = PlayerData.AddCoins(player, Config.DailyRewards[day], true)
		return { ok = true, msg = "Day " .. p.DailyStreak .. " reward: +" .. amount .. " coins!", amount = amount }
	end)

	Remotes.Handle("ClaimVIPChest", function(player)
		local p = profiles[player]
		if not p then
			return { ok = false }
		end
		if not PlayerData.HasPass(player, "VIP") then
			return { ok = false, msg = "VIP only! Get VIP to open this chest.", needPass = "VIP" }
		end
		local now = os.time()
		if now - p.LastVIPChest < Config.VIPChestCooldown then
			local left = Config.VIPChestCooldown - (now - p.LastVIPChest)
			return { ok = false, msg = string.format("VIP chest refills in %dh %dm", left // 3600, (left % 3600) // 60) }
		end
		p.LastVIPChest = now
		local amount = PlayerData.AddCoins(player, Config.VIPChestCoins, false)
		return { ok = true, msg = "VIP Chest: +" .. amount .. " coins!" }
	end)

	Remotes.Handle("RedeemCode", function(player, code)
		local p = profiles[player]
		if not p or typeof(code) ~= "string" then
			return { ok = false }
		end
		code = string.upper((string.gsub(code, "%s", "")))
		local reward = (Config.Codes :: any)[code]
		if not reward then
			return { ok = false, msg = "Invalid code!" }
		end
		if p.Codes[code] then
			return { ok = false, msg = "Already redeemed!" }
		end
		p.Codes[code] = true
		local amount = PlayerData.AddCoins(player, reward, false)
		return { ok = true, msg = "Code redeemed! +" .. amount .. " coins!" }
	end)
end

return PlayerData
