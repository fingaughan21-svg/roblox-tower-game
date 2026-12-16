-- Runs the tower: per-floor rounds (countdown -> disaster -> survivors go up),
-- checkpoints, deaths, revives, skips, lobby travel and the roof escape.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)
local Monetization = require(script.Parent.Monetization)
local WorldBuilder = require(script.Parent.WorldBuilder)
local Kit = require(script.Parent.DisasterKit)

local TowerManager = {}

local ROOF = Config.FloorCount + 1
local activeCtx: { [number]: any } = {} -- floor -> running disaster ctx
local lastDeath: { [Player]: { floor: number, time: number, cf: CFrame } } = {}

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
local function alive(plr: Player): boolean
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function playersOnFloor(f: number): { Player }
	local list = {}
	for _, plr in Players:GetPlayers() do
		if plr:GetAttribute("CurrentFloor") == f then
			table.insert(list, plr)
		end
	end
	return list
end

local function fireFloor(f: number, name: string, payload: any)
	for _, plr in playersOnFloor(f) do
		Remotes.Fire(plr, name, payload)
	end
end

local function teleport(plr: Player, cf: CFrame)
	local char = plr.Character
	if char then
		char:PivotTo(cf)
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
end

local function roofSpawn(): CFrame
	return CFrame.new(0, Config.FloorY(ROOF) + 4, 20) * CFrame.Angles(0, 0, 0)
end

local function arenaSpawn(f: number): CFrame
	local refs = WorldBuilder.Floors[f]
	local zFront = Config.FloorHalfZ - Config.AirlockDepth - 6
	local x = math.random(-24, 24) -- clear of the corner ramps
	local z = zFront - math.random(0, 14)
	return CFrame.new(x, refs.center.Y + 4, z)
end

-- Put a player at the right place for their current floor
local function placePlayer(plr: Player)
	local f = plr:GetAttribute("CurrentFloor") or 0
	plr:SetAttribute("InArena", nil)
	plr:SetAttribute("SlowMult", nil)
	Remotes.Fire(plr, "Fx", { name = "Clear" })
	if f == 0 then
		teleport(plr, WorldBuilder.LobbySpawn)
	elseif f >= ROOF then
		teleport(plr, roofSpawn())
	else
		teleport(plr, Config.AirlockSpawn(f) + Vector3.new(math.random(-20, 20), 0, 0))
	end
	Remotes.Fire(plr, "Location", { floor = f })
end

function TowerManager.MoveTo(plr: Player, f: number)
	plr:SetAttribute("CurrentFloor", f)
	placePlayer(plr)
end

local function advance(plr: Player, fromFloor: number, reward: boolean)
	local p = PlayerData.Get(plr)
	if not p then
		return
	end
	local nextFloor = fromFloor + 1
	p.Checkpoint = math.max(p.Checkpoint, nextFloor)
	p.BestFloor = math.max(p.BestFloor, fromFloor)
	local coins = 0
	if reward then
		coins = PlayerData.AddCoins(plr, Config.FloorReward(fromFloor), true)
	else
		PlayerData.Sync(plr)
	end
	Remotes.Fire(plr, "FloorCleared", { floor = fromFloor, coins = coins, nextFloor = nextFloor })
	TowerManager.MoveTo(plr, nextFloor)
end

----------------------------------------------------------------------
-- a floor's round loop
----------------------------------------------------------------------
local function setStatus(f: number, text: string)
	local refs = WorldBuilder.Floors[f]
	if refs then
		refs.statusLabel.Text = text
	end
end

local function spawnCoins(ctx: any)
	ctx:Every(2.5, function()
		local pos = ctx:RandomPoint(6) + Vector3.new(0, 2.5, 0)
		local coin = ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 3, 3),
			Position = pos,
			Color = Color3.fromRGB(255, 210, 0),
			Material = Enum.Material.Neon,
		})
		coin:SetAttribute("Spin", 3)
		CollectionService:AddTag(coin, "Spinner")
		local taken = false
		ctx:AddHazard(coin, {
			cooldown = 99,
			onHit = function(plr: Player)
				if taken then
					return
				end
				taken = true
				coin:Destroy()
				PlayerData.AddCoins(plr, 3, true)
				Remotes.Fire(plr, "Fx", { name = "CoinPickup" })
			end,
		})
		task.delay(8, function()
			if coin.Parent then
				coin:Destroy()
			end
		end)
	end)
end

local function runFloor(f: number)
	local info = Config.Disasters[f]
	local module = script.Parent.Disasters:FindFirstChild(info.id)
	local disasterFn = module and require(module) :: any
	local refs = WorldBuilder.Floors[f]
	while true do
		if #playersOnFloor(f) == 0 then
			setStatus(f, "Waiting for survivors...")
			task.wait(1)
			continue
		end

		-- countdown in the safe room
		local cancelled = false
		for t = Config.IntermissionTime, 1, -1 do
			if #playersOnFloor(f) == 0 then
				cancelled = true
				break
			end
			setStatus(f, string.format("%s %s in %d...", info.emoji, info.name, t))
			fireFloor(f, "Round", { floor = f, phase = "intermission", time = t, disaster = info.id })
			task.wait(1)
		end
		if cancelled then
			continue
		end

		-- send everyone in the waiting room into the arena
		local participants = {}
		for _, plr in playersOnFloor(f) do
			if alive(plr) and not plr:GetAttribute("InArena") then
				table.insert(participants, plr)
				plr:SetAttribute("InArena", f)
				teleport(plr, arenaSpawn(f))
				local p = PlayerData.Get(plr)
				if p and p.Shields > 0 then
					p.Shields -= 1
					plr:SetAttribute("Shielded", true)
					local char = plr.Character
					if char then
						local ff = Instance.new("ForceField")
						ff.Name = "BubbleShield"
						ff.Parent = char
					end
					Remotes.Notify(plr, "🛡️ Bubble Shield active!", Color3.fromRGB(120, 200, 255))
					PlayerData.Sync(plr)
				end
			end
		end
		if #participants == 0 then
			task.wait(1)
			continue
		end

		local duration = Config.DisasterTime(f)
		local ctx = Kit.new(refs, info, duration, function()
			local list = {}
			for _, plr in Players:GetPlayers() do
				if plr:GetAttribute("InArena") == f and alive(plr) then
					table.insert(list, plr)
				end
			end
			return list
		end)
		activeCtx[f] = ctx
		fireFloor(f, "DisasterStart", { floor = f, disaster = info.id, duration = duration })
		if disasterFn then
			task.spawn(function()
				local ok, err = pcall(disasterFn, ctx)
				if not ok then
					warn("[TowerManager] disaster", info.id, "errored:", err)
				end
			end)
		else
			warn("[TowerManager] missing disaster module", info.id)
		end
		spawnCoins(ctx)

		for t = duration, 1, -1 do
			setStatus(f, string.format("%s %s! Survive %d...", info.emoji, info.name, t))
			fireFloor(f, "Round", { floor = f, phase = "disaster", time = t, disaster = info.id, alive = #ctx:Participants() })
			task.wait(1)
			if #ctx:Participants() == 0 then
				break -- everybody is out, end early
			end
		end
		ctx:Stop()
		activeCtx[f] = nil

		-- survivors move up!
		for _, plr in Players:GetPlayers() do
			if plr:GetAttribute("InArena") == f then
				plr:SetAttribute("InArena", nil)
				plr:SetAttribute("Shielded", nil)
				local char = plr.Character
				local ff = char and char:FindFirstChild("BubbleShield")
				if ff then
					ff:Destroy()
				end
				if alive(plr) then
					advance(plr, f, true)
				end
			end
		end
		setStatus(f, "Next disaster soon...")
		task.wait(2)
	end
end

----------------------------------------------------------------------
-- escape from the roof
----------------------------------------------------------------------
local function escape(plr: Player)
	local p = PlayerData.Get(plr)
	if not p or plr:GetAttribute("Escaping") then
		return { ok = false }
	end
	plr:SetAttribute("Escaping", true)
	p.Wins += 1
	p.BestFloor = math.max(p.BestFloor, Config.FloorCount)
	p.Checkpoint = 1 -- climb again for more coins!
	local coins = PlayerData.AddCoins(plr, Config.CoinsForEscape, true)
	PlayerData.Sync(plr)
	PlayerData.ApplyCharacter(plr)
	Remotes.Fire(plr, "Escaped", { coins = coins, wins = p.Wins })
	Remotes.FireAll("Notify", { text = "🚁 " .. plr.DisplayName .. " ESCAPED THE TOWER! (" .. p.Wins .. " wins)", color = Color3.fromRGB(255, 220, 0) })
	task.spawn(PlayerData.Save, plr)
	task.delay(8, function()
		plr:SetAttribute("Escaping", nil)
		if plr.Parent then
			TowerManager.MoveTo(plr, 0)
		end
	end)
	return { ok = true }
end

----------------------------------------------------------------------
function TowerManager.Init()
	-- register buttons first so they work even if something below fails
	Remotes.Handle("EnterTower", function(plr)
		TowerManager.EnterTower(plr)
		return { ok = true }
	end)
	Remotes.Handle("ReturnLobby", function(plr)
		if plr:GetAttribute("InArena") then
			return { ok = false, msg = "Can't leave during a disaster!" }
		end
		TowerManager.MoveTo(plr, 0)
		return { ok = true }
	end)
	Remotes.Handle("Radio", function(plr)
		if plr:GetAttribute("CurrentFloor") ~= ROOF then
			return { ok = false, msg = "You need to reach the roof first!" }
		end
		return escape(plr)
	end)

	Remotes.Safe("RespawnTime", function()
		Players.RespawnTime = 3
	end)

	local function setup(plr: Player)
		plr:SetAttribute("CurrentFloor", 0)
		plr.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
			char:WaitForChild("HumanoidRootPart", 10)
			task.wait(0.1)
			if plr:GetAttribute("CurrentFloor") ~= 0 then
				placePlayer(plr)
			end
			if hum then
				hum.Died:Connect(function()
					local f = plr:GetAttribute("InArena")
					local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
					if f then
						lastDeath[plr] = { floor = f, time = os.clock(), cf = root and root.CFrame or arenaSpawn(f) }
						plr:SetAttribute("InArena", nil)
						local info = Config.Disasters[f]
						Remotes.Fire(plr, "Died", { floor = f, message = info and info.death or "You died!", canRevive = activeCtx[f] ~= nil })
					end
					plr:SetAttribute("SlowMult", nil)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, plr in Players:GetPlayers() do
		setup(plr)
	end
	Players.PlayerRemoving:Connect(function(plr)
		lastDeath[plr] = nil
	end)

	-- lobby portal + pads (touch based)
	local touchDebounce: { [Player]: number } = {}
	local function onTouch(tag: string, fn: (Player) -> ())
		for _, part in CollectionService:GetTagged(tag) do
			(part :: BasePart).Touched:Connect(function(hit)
				local char = hit:FindFirstAncestorOfClass("Model")
				local plr = char and Players:GetPlayerFromCharacter(char)
				if plr and alive(plr) and (not touchDebounce[plr] or os.clock() - touchDebounce[plr] > 1.5) then
					touchDebounce[plr] = os.clock()
					fn(plr)
				end
			end)
		end
	end
	-- (each pad set is hooked up separately so one bad part can't break the rest)
	local function safeTouch(tag: string, fn: (Player) -> ())
		Remotes.Safe("Touch " .. tag, function()
			onTouch(tag, fn)
		end)
	end
	safeTouch("TowerPortal", function(plr)
		TowerManager.EnterTower(plr)
	end)
	safeTouch("LockedPortal", function(plr)
		Remotes.Notify(plr, "🔒 This tower is COMING SOON! Beat Tower 1 first!", Color3.fromRGB(255, 120, 120))
	end)
	safeTouch("LobbyPad", function(plr)
		if plr:GetAttribute("InArena") then
			return
		end
		TowerManager.MoveTo(plr, 0)
		Remotes.Notify(plr, "Back in the lobby! Your checkpoint is saved.", Color3.fromRGB(150, 255, 150))
	end)

	-- Robux products that affect the tower
	Monetization.OnProduct("SkipFloor", function(plr)
		local f = plr:GetAttribute("CurrentFloor") or 0
		if f >= 1 and f <= Config.FloorCount and not plr:GetAttribute("InArena") then
			advance(plr, f, false)
		else
			local p = PlayerData.Get(plr)
			if not p then
				return false
			end
			p.Checkpoint = math.min(p.Checkpoint + 1, ROOF)
			PlayerData.Sync(plr)
		end
		Remotes.Notify(plr, "⏭️ Floor skipped!", Color3.fromRGB(255, 220, 0))
		return true
	end)
	Monetization.OnProduct("Shield", function(plr)
		local p = PlayerData.Get(plr)
		if not p then
			return false
		end
		p.Shields += 1
		PlayerData.Sync(plr)
		Remotes.Notify(plr, "🛡️ Bubble Shield ready for your next disaster!", Color3.fromRGB(120, 200, 255))
		return true
	end)
	Monetization.OnProduct("Revive", function(plr)
		local d = lastDeath[plr]
		if d and activeCtx[d.floor] and os.clock() - d.time < 20 and plr:GetAttribute("CurrentFloor") == d.floor then
			lastDeath[plr] = nil
			plr:LoadCharacter()
			task.wait(0.5)
			plr:SetAttribute("InArena", d.floor)
			teleport(plr, d.cf + Vector3.new(0, 3, 0))
			local char = plr.Character
			if char then
				local ff = Instance.new("ForceField")
				ff.Parent = char
				task.delay(3, function()
					ff:Destroy()
				end)
			end
			Remotes.Notify(plr, "💖 REVIVED! Keep going!", Color3.fromRGB(255, 120, 200))
			return true
		end
		-- disaster already over: give a shield instead so the purchase isn't wasted
		local p = PlayerData.Get(plr)
		if not p then
			return false
		end
		p.Shields += 1
		PlayerData.Sync(plr)
		Remotes.Notify(plr, "Too late to revive - you got a 🛡️ Bubble Shield instead!", Color3.fromRGB(120, 200, 255))
		return true
	end)

	for f = 1, Config.FloorCount do
		task.spawn(runFloor, f)
	end
end

function TowerManager.EnterTower(plr: Player)
	if (plr:GetAttribute("CurrentFloor") or 0) ~= 0 then
		return
	end
	local p = PlayerData.Get(plr)
	if not p then
		Remotes.Notify(plr, "Still loading your save... try again in a second!", Color3.fromRGB(255, 220, 120))
		return
	end
	local f = math.clamp(p.Checkpoint, 1, ROOF)
	if f <= Config.FloorCount and not WorldBuilder.Floors[f] then
		Remotes.Notify(plr, "Floor " .. f .. " failed to build - check the Output window for [Startup] errors.", Color3.fromRGB(255, 120, 120))
		return
	end
	Remotes.Fire(plr, "Fx", { name = "Portal" })
	TowerManager.MoveTo(plr, f)
	if f == 1 then
		Remotes.Notify(plr, "Survive 20 disasters and radio for help from the roof!", Color3.fromRGB(120, 255, 200))
	else
		Remotes.Notify(plr, "Welcome back! Continuing from Floor " .. f, Color3.fromRGB(120, 255, 200))
	end
end

return TowerManager
