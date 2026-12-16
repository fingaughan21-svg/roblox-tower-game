-- Builds the whole map from code: lobby (ground floor), 20 tower floors and the roof.
-- Building from code keeps the project 100% text so it's easy to version and edit.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)

local WorldBuilder = {}

export type FloorRefs = {
	index: number,
	model: Model,
	arenaFloor: BasePart,
	props: Folder,
	hazards: Folder,
	center: Vector3, -- arena centre at floor level
	size: Vector3, -- arena size (x, height, z)
	statusLabel: TextLabel,
}

WorldBuilder.Floors = {} :: { FloorRefs }
WorldBuilder.LobbySpawn = CFrame.new(0, 4, 30)
WorldBuilder.Leaderboard = nil :: Frame?
WorldBuilder.Roof = nil :: Model?

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	local parent = props.Parent
	props.Parent = nil
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end
WorldBuilder.Part = part

local function wedge(props: { [string]: any }): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.Material = Enum.Material.SmoothPlastic
	local parent = props.Parent
	props.Parent = nil
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function sign(p: BasePart, face: Enum.NormalId, text: string, color: Color3?, bg: Color3?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = bg or Color3.fromRGB(20, 10, 40)
	label.BackgroundTransparency = bg and 0 or 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.08, 0)
	pad.PaddingBottom = UDim.new(0.08, 0)
	pad.Parent = label
	return label
end
WorldBuilder.Sign = sign

local function billboard(adornee: BasePart, text: string, color: Color3, size: Vector2, offset: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.StudsOffset = Vector3.new(0, offset, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Parent = gui
	gui.Parent = adornee
	return label
end
WorldBuilder.Billboard = billboard

local function prompt(p: BasePart, action: string, objectText: string, tag: string, hold: number?): ProximityPrompt
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = action
	pp.ObjectText = objectText
	pp.HoldDuration = hold or 0
	pp.MaxActivationDistance = 12
	pp.RequiresLineOfSight = false
	pp:SetAttribute("Action", tag)
	pp.Parent = p
	return pp
end
WorldBuilder.Prompt = prompt

local function sparkles(p: BasePart, color: Color3, rate: number?)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Rate = rate or 20
	pe.Lifetime = NumberRange.new(1, 2)
	pe.Speed = NumberRange.new(2, 5)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new(0.6, 0)
	pe.Parent = p
	return pe
end
WorldBuilder.Sparkles = sparkles

local function spin(p: BasePart, speed: number)
	-- tagged parts are spun smoothly on each client (see client Effects)
	p:SetAttribute("Spin", speed)
	CollectionService:AddTag(p, "Spinner")
end

----------------------------------------------------------------------
-- Lighting: bright, saturated, glowy
----------------------------------------------------------------------
local function buildLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.5
	Lighting.Ambient = Color3.fromRGB(120, 110, 140)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 170)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true
	pcall(function()
		Lighting.Technology = Enum.Technology.ShadowMap
	end)

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.7
	bloom.Size = 30
	bloom.Threshold = 1.2
	bloom.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BaseColor"
	cc.Saturation = 0.25
	cc.Contrast = 0.08
	cc.Brightness = 0.02
	cc.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Parent = Lighting

	local atm = Instance.new("Atmosphere")
	atm.Density = 0.25
	atm.Color = Color3.fromRGB(200, 170, 255)
	atm.Decay = Color3.fromRGB(110, 90, 170)
	atm.Glare = 0.3
	atm.Haze = 1
	atm.Parent = Lighting
end

----------------------------------------------------------------------
-- LOBBY (ground floor of the tower)
----------------------------------------------------------------------
local LOBBY_COLORS = {
	Color3.fromRGB(45, 25, 90),
	Color3.fromRGB(30, 20, 70),
}

local function buildPortal(parent: Instance, position: Vector3, color: Color3, title: string, subtitle: string, locked: boolean): BasePart
	local model = Instance.new("Model")
	model.Name = title
	model.Parent = parent
	local w, h = 22, 28
	-- frame
	for _, x in { -w / 2, w / 2 } do
		part({ Size = Vector3.new(3, h, 3), Position = position + Vector3.new(x, h / 2, 0), Color = color, Material = Enum.Material.Neon, Parent = model })
	end
	part({ Size = Vector3.new(w + 3, 3, 3), Position = position + Vector3.new(0, h, 0), Color = color, Material = Enum.Material.Neon, Parent = model })
	-- base
	part({ Size = Vector3.new(w + 10, 1, 12), Position = position + Vector3.new(0, 0.5, 4), Color = Color3.fromRGB(20, 20, 30), Material = Enum.Material.Metal, Parent = model })
	-- swirling portal surface
	local surface = part({
		Name = "PortalSurface",
		Size = Vector3.new(w - 3, h - 3, 1),
		Position = position + Vector3.new(0, h / 2, 0),
		Color = locked and Color3.fromRGB(40, 40, 50) or color,
		Material = Enum.Material.Neon,
		Transparency = locked and 0.2 or 0.35,
		CanCollide = locked,
		Parent = model,
	})
	local pe = sparkles(surface, color, locked and 5 or 60)
	pe.Speed = NumberRange.new(4, 10)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 30
	light.Brightness = 3
	light.Parent = surface
	-- title sign above
	local signPart = part({ Size = Vector3.new(w + 6, 6, 1), Position = position + Vector3.new(0, h + 6, 0), Color = Color3.fromRGB(15, 10, 30), Parent = model })
	sign(signPart, Enum.NormalId.Back, title, color)
	local sub = billboard(surface, locked and ("🔒 " .. subtitle .. "\nCOMING SOON!") or subtitle, locked and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 255, 120), Vector2.new(320, 110), 0)
	sub.Parent.Name = "PortalLabel"
	if locked then
		-- chains across the portal
		for i = -1, 1, 2 do
			local chain = part({ Size = Vector3.new(w * 1.3, 1, 1), Color = Color3.fromRGB(120, 120, 130), Material = Enum.Material.DiamondPlate, Parent = model })
			chain.CFrame = CFrame.new(position + Vector3.new(0, h / 2, -1)) * CFrame.Angles(0, 0, math.rad(50 * i))
		end
		local lock = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(6, 6, 6), Position = position + Vector3.new(0, h / 2, -2), Color = Color3.fromRGB(255, 200, 40), Material = Enum.Material.Metal, Parent = model })
		billboard(lock, "🔒", Color3.new(1, 1, 1), Vector2.new(80, 80), 0)
	end
	return surface
end

local function buildPalm(parent: Instance, pos: Vector3)
	local trunk = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(14, 2, 2), Color = Color3.fromRGB(140, 90, 50), Material = Enum.Material.Wood, Parent = parent })
	trunk.CFrame = CFrame.new(pos + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90))
	for i = 1, 6 do
		local leaf = part({ Size = Vector3.new(1, 0.4, 8), Color = Color3.fromRGB(40, 200, 80), Material = Enum.Material.Grass, CanCollide = false, Parent = parent })
		leaf.CFrame = CFrame.new(pos + Vector3.new(0, 14, 0)) * CFrame.Angles(0, math.rad(i * 60), 0) * CFrame.Angles(math.rad(25), 0, 0) * CFrame.new(0, 0, -4)
	end
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 6, 6), Position = pos + Vector3.new(0, 1, 0), Color = Color3.fromRGB(255, 100, 60), Orientation = Vector3.new(0, 0, 90), Parent = parent })
end

local function buildLobby()
	local H = Config.LobbyHalfSize
	local height = Config.LobbyHeight
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	lobby.Parent = workspace

	-- checker floor with neon grid
	local tile = 20
	local count = math.floor(H * 2 / tile)
	for i = 0, count - 1 do
		for j = 0, count - 1 do
			part({
				Size = Vector3.new(tile, 2, tile),
				Position = Vector3.new(-H + tile / 2 + i * tile, -1, -H + tile / 2 + j * tile),
				Color = LOBBY_COLORS[(i + j) % 2 + 1],
				Material = Enum.Material.Glass,
				Reflectance = 0.15,
				Parent = lobby,
			})
		end
	end
	for i = 0, count do
		local c = Color3.fromHSV(i / count, 0.8, 1)
		part({ Size = Vector3.new(0.4, 0.1, H * 2), Position = Vector3.new(-H + i * tile, 0.02, 0), Color = c, Material = Enum.Material.Neon, CanCollide = false, Parent = lobby })
		part({ Size = Vector3.new(H * 2, 0.1, 0.4), Position = Vector3.new(0, 0.02, -H + i * tile), Color = c, Material = Enum.Material.Neon, CanCollide = false, Parent = lobby })
	end

	-- walls + ceiling
	local wallColor = Color3.fromRGB(60, 40, 110)
	local walls = {
		{ Vector3.new(0, height / 2, -H - 1), Vector3.new(H * 2 + 4, height, 2) },
		{ Vector3.new(0, height / 2, H + 1), Vector3.new(H * 2 + 4, height, 2) },
		{ Vector3.new(-H - 1, height / 2, 0), Vector3.new(2, height, H * 2 + 4) },
		{ Vector3.new(H + 1, height / 2, 0), Vector3.new(2, height, H * 2 + 4) },
	}
	for _, w in walls do
		part({ Size = w[2], Position = w[1], Color = wallColor, Material = Enum.Material.Concrete, Parent = lobby })
	end
	part({ Size = Vector3.new(H * 2 + 4, 2, H * 2 + 4), Position = Vector3.new(0, height + 1, 0), Color = Color3.fromRGB(35, 20, 70), Parent = lobby })
	-- glowing trim lines on the walls
	for _, y in { 1, 20, height - 1 } do
		for idx, w in walls do
			local size = w[2]
			local horizontal = idx <= 2
			part({
				Size = horizontal and Vector3.new(size.X - 4, 0.8, 2.4) or Vector3.new(2.4, 0.8, size.Z - 4),
				Position = Vector3.new(w[1].X, y, w[1].Z),
				Color = Color3.fromRGB(0, 230, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = lobby,
			})
		end
	end
	-- ceiling light panels
	for x = -80, 80, 40 do
		for z = -80, 80, 40 do
			local panel = part({ Size = Vector3.new(14, 0.5, 14), Position = Vector3.new(x, height - 0.3, z), Color = Color3.fromRGB(255, 240, 255), Material = Enum.Material.Neon, CanCollide = false, Parent = lobby })
			local sl = Instance.new("SurfaceLight")
			sl.Face = Enum.NormalId.Bottom
			sl.Range = 40
			sl.Brightness = 1.2
			sl.Angle = 120
			sl.Parent = panel
		end
	end
	-- big windows on side walls to show the sky
	for _, side in { -1, 1 } do
		for z = -60, 60, 40 do
			part({ Size = Vector3.new(2.4, 20, 26), Position = Vector3.new(side * (H + 1), 38, z), Color = Color3.fromRGB(160, 220, 255), Material = Enum.Material.Glass, Transparency = 0.5, Parent = lobby })
		end
	end

	-- spawn pad + fountain in the middle
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "LobbySpawn"
	spawnPad.Anchored = true
	spawnPad.Size = Vector3.new(16, 1, 16)
	spawnPad.Position = Vector3.new(0, 0.5, 30)
	spawnPad.Color = Color3.fromRGB(0, 255, 200)
	spawnPad.Material = Enum.Material.Neon
	spawnPad.Duration = 0
	spawnPad.Neutral = true
	spawnPad.TopSurface = Enum.SurfaceType.Smooth
	spawnPad.Parent = lobby
	local decal = spawnPad:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	WorldBuilder.LobbySpawn = CFrame.new(0, 4, 30)

	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 26, 26), Position = Vector3.new(0, 1.5, -15), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(240, 240, 255), Material = Enum.Material.Marble, Parent = lobby })
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 23, 23), Position = Vector3.new(0, 3, -15), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(0, 170, 255), Material = Enum.Material.Neon, Transparency = 0.3, CanCollide = false, Parent = lobby })
	local spout = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(10, 3, 3), Position = Vector3.new(0, 7, -15), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(240, 240, 255), Material = Enum.Material.Marble, Parent = lobby })
	local jet = Instance.new("ParticleEmitter")
	jet.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	jet.Color = ColorSequence.new(Color3.fromRGB(120, 220, 255))
	jet.Acceleration = Vector3.new(0, -40, 0)
	jet.Speed = NumberRange.new(18, 24)
	jet.SpreadAngle = Vector2.new(20, 20)
	jet.Rate = 120
	jet.Lifetime = NumberRange.new(1, 1.3)
	jet.Size = NumberSequence.new(0.8, 0.2)
	jet.LightEmission = 0.6
	jet.EmissionDirection = Enum.NormalId.Right
	jet.Parent = spout

	-- giant hanging title
	local title = part({ Size = Vector3.new(110, 16, 2), Position = Vector3.new(0, 50, -H + 1), Color = Color3.fromRGB(15, 5, 35), Parent = lobby })
	local titleLabel = sign(title, Enum.NormalId.Back, "SURVIVE DISASTER TOWER!", Color3.fromRGB(255, 230, 0))
	titleLabel.Name = "TitleLabel"
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 230, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 220, 255)),
	})
	grad.Parent = titleLabel
	CollectionService:AddTag(grad, "RainbowGradient")

	-- PORTALS (north wall)
	local portalZ = -H + 8
	local towerPortal = buildPortal(lobby, Vector3.new(0, 0, portalZ), Color3.fromRGB(0, 255, 150), "TOWER 1", "▲ CLIMB THE TOWER ▲\n20 DISASTERS", false)
	towerPortal.Name = "TowerPortal"
	CollectionService:AddTag(towerPortal, "TowerPortal")
	for i, future in Config.FutureTowers do
		local x = (i == 1) and -55 or 55
		local surface = buildPortal(lobby, Vector3.new(x, 0, portalZ), future.color, future.name, future.subtitle, true)
		surface.Name = "LockedPortal"
		CollectionService:AddTag(surface, "LockedPortal")
	end

	-- VIP LOUNGE (west side)
	local vip = Instance.new("Model")
	vip.Name = "VIPLounge"
	vip.Parent = lobby
	local gold = Color3.fromRGB(255, 200, 40)
	local vx0, vx1 = -H, -H + 40
	part({ Size = Vector3.new(40, 0.2, 60), Position = Vector3.new((vx0 + vx1) / 2, 0.1, 0), Color = Color3.fromRGB(170, 20, 40), Material = Enum.Material.Fabric, CanCollide = false, Parent = vip })
	for _, z in { -30, 30 } do
		part({ Size = Vector3.new(40, 24, 2), Position = Vector3.new((vx0 + vx1) / 2, 12, z), Color = Color3.fromRGB(40, 20, 10), Material = Enum.Material.Wood, Parent = vip })
		part({ Size = Vector3.new(40, 1, 2.4), Position = Vector3.new((vx0 + vx1) / 2, 24, z), Color = gold, Material = Enum.Material.Neon, Parent = vip })
	end
	-- front wall with doorway
	for _, seg in { { -22, 16 }, { 22, 16 } } do
		part({ Size = Vector3.new(2, 24, seg[2]), Position = Vector3.new(vx1, 12, seg[1]), Color = Color3.fromRGB(40, 20, 10), Material = Enum.Material.Wood, Parent = vip })
	end
	part({ Size = Vector3.new(2, 10, 28), Position = Vector3.new(vx1, 19, 0), Color = Color3.fromRGB(40, 20, 10), Material = Enum.Material.Wood, Parent = vip })
	local vipSign = part({ Size = Vector3.new(2.4, 6, 26), Position = Vector3.new(vx1 + 0.2, 20, 0), Color = Color3.fromRGB(20, 10, 0), Parent = vip })
	sign(vipSign, Enum.NormalId.Right, "👑 VIP LOUNGE 👑", gold)
	local door = part({
		Name = "VIPDoor",
		Size = Vector3.new(1, 14, 28),
		Position = Vector3.new(vx1, 7, 0),
		Color = gold,
		Material = Enum.Material.ForceField,
		Transparency = 0.2,
		Parent = vip,
	})
	CollectionService:AddTag(door, "VIPDoor")
	billboard(door, "👑 VIP ONLY 👑\nTouch to unlock!", gold, Vector2.new(260, 90), 9)
	-- throne
	local throneBase = part({ Size = Vector3.new(8, 2, 8), Position = Vector3.new(-H + 8, 1, 0), Color = gold, Material = Enum.Material.Metal, Parent = vip })
	part({ Size = Vector3.new(2, 14, 8), Position = Vector3.new(-H + 4, 8, 0), Color = gold, Material = Enum.Material.Metal, Parent = vip })
	local seat = Instance.new("Seat")
	seat.Anchored = true
	seat.Size = Vector3.new(6, 1, 6)
	seat.Position = Vector3.new(-H + 8, 2.5, 0)
	seat.Color = Color3.fromRGB(200, 0, 40)
	seat.Material = Enum.Material.Fabric
	seat.Orientation = Vector3.new(0, 90, 0)
	seat.Parent = vip
	sparkles(throneBase, gold, 25)
	-- VIP chest
	local vchest = part({ Name = "VIPChest", Size = Vector3.new(6, 4, 4), Position = Vector3.new(-H + 26, 2, -20), Color = gold, Material = Enum.Material.Neon, Parent = vip })
	part({ Size = Vector3.new(6.4, 1.5, 4.4), Position = Vector3.new(-H + 26, 4.6, -20), Color = Color3.fromRGB(160, 60, 0), Material = Enum.Material.Wood, Parent = vip })
	billboard(vchest, "VIP CHEST", gold, Vector2.new(200, 50), 5)
	prompt(vchest, "Open", "VIP Chest", "VIPChest")
	sparkles(vchest, gold, 15)
	-- comfy couches
	for _, z in { 18, -6 } do
		part({ Size = Vector3.new(6, 3, 12), Position = Vector3.new(-H + 30, 1.5, z), Color = Color3.fromRGB(120, 0, 160), Material = Enum.Material.Fabric, Parent = vip })
		part({ Size = Vector3.new(2, 6, 12), Position = Vector3.new(-H + 34, 3, z), Color = Color3.fromRGB(120, 0, 160), Material = Enum.Material.Fabric, Parent = vip })
	end

	-- SHOP + DAILY + CODES (east side)
	local east = Instance.new("Model")
	east.Name = "Shops"
	east.Parent = lobby
	local shopCounter = part({ Size = Vector3.new(8, 4, 26), Position = Vector3.new(H - 14, 2, -30), Color = Color3.fromRGB(255, 120, 0), Material = Enum.Material.Wood, Parent = east })
	part({ Size = Vector3.new(14, 1, 30), Position = Vector3.new(H - 12, 16, -30), Color = Color3.fromRGB(255, 60, 120), Parent = east })
	for _, z in { -44, -16 } do
		part({ Size = Vector3.new(1, 16, 1), Position = Vector3.new(H - 18, 8, z), Color = Color3.new(1, 1, 1), Parent = east })
	end
	local shopSign = part({ Size = Vector3.new(1, 7, 26), Position = Vector3.new(H - 19, 20, -30), Color = Color3.fromRGB(20, 0, 30), Parent = east })
	sign(shopSign, Enum.NormalId.Left, "🛒 SHOP 🛒", Color3.fromRGB(255, 255, 0))
	prompt(shopCounter, "Open Shop", "Coin Shop", "Shop")
	sparkles(shopCounter, Color3.fromRGB(255, 255, 0), 10)

	local daily = part({ Name = "DailyChest", Size = Vector3.new(7, 5, 5), Position = Vector3.new(H - 14, 2.5, 10), Color = Color3.fromRGB(0, 180, 255), Material = Enum.Material.Neon, Parent = east })
	part({ Size = Vector3.new(7.4, 1.6, 5.4), Position = Vector3.new(H - 14, 5.6, 10), Color = Color3.fromRGB(255, 220, 0), Material = Enum.Material.Metal, Parent = east })
	billboard(daily, "🎁 DAILY REWARD 🎁", Color3.fromRGB(120, 230, 255), Vector2.new(260, 60), 6)
	prompt(daily, "Claim", "Daily Reward", "Daily")
	sparkles(daily, Color3.fromRGB(120, 230, 255), 25)

	local codes = part({ Size = Vector3.new(1, 12, 18), Position = Vector3.new(H - 0.5, 8, 40), Color = Color3.fromRGB(20, 20, 40), Parent = east })
	sign(codes, Enum.NormalId.Left, "🎟️ CODES 🎟️\nFollow us for new codes!", Color3.fromRGB(0, 255, 160))
	local codesPad = part({ Size = Vector3.new(8, 1, 18), Position = Vector3.new(H - 6, 0.5, 40), Color = Color3.fromRGB(0, 255, 160), Material = Enum.Material.Neon, Parent = east })
	prompt(codesPad, "Enter Code", "Codes", "Codes")

	-- Game pass pedestals
	for i, pass in Config.GamePasses do
		local z = 20 + (i - 1) * 11
		local ped = part({ Size = Vector3.new(6, 4, 6), Position = Vector3.new(H - 32, 2, z), Color = Color3.fromRGB(30, 30, 50), Material = Enum.Material.Marble, Parent = east })
		local orb = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Position = ped.Position + Vector3.new(0, 4.5, 0), Color = Color3.fromHSV(i / #Config.GamePasses, 0.7, 1), Material = Enum.Material.Neon, CanCollide = false, Parent = east })
		spin(orb, 1)
		billboard(orb, pass.emoji .. " " .. pass.name .. "\n R$ " .. pass.price, Color3.new(1, 1, 1), Vector2.new(200, 70), 3)
		local pp = prompt(ped, "Buy", pass.name, "BuyPass")
		pp:SetAttribute("Key", pass.key)
	end

	-- LEADERBOARD + blocked exit (south wall)
	local board = part({ Size = Vector3.new(36, 40, 2), Position = Vector3.new(-60, 22, H - 1.5), Color = Color3.fromRGB(10, 10, 25), Parent = lobby })
	local boardGui = Instance.new("SurfaceGui")
	boardGui.Face = Enum.NormalId.Front
	boardGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	boardGui.PixelsPerStud = 20
	boardGui.LightInfluence = 0
	boardGui.Parent = board
	local frame = Instance.new("Frame")
	frame.Name = "Board"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(20, 10, 45)
	frame.Parent = boardGui
	local header = Instance.new("TextLabel")
	header.Size = UDim2.fromScale(1, 0.12)
	header.BackgroundColor3 = Color3.fromRGB(255, 190, 0)
	header.Font = Enum.Font.FredokaOne
	header.TextScaled = true
	header.Text = "🏆 TOP ESCAPERS 🏆"
	header.TextColor3 = Color3.fromRGB(60, 20, 0)
	header.Parent = frame
	local list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromScale(0.03, 0.14)
	list.Size = UDim2.fromScale(0.94, 0.84)
	list.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.01, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	WorldBuilder.Leaderboard = list
	for _, x in { -78, -42 } do
		part({ Size = Vector3.new(1.5, 42, 3), Position = Vector3.new(x, 21, H - 1.5), Color = Color3.fromRGB(255, 190, 0), Material = Enum.Material.Neon, Parent = lobby })
	end

	-- the blocked exit - the whole reason you're climbing!
	part({ Size = Vector3.new(30, 26, 2), Position = Vector3.new(30, 13, H - 1.2), Color = Color3.fromRGB(90, 60, 40), Material = Enum.Material.Wood, Parent = lobby })
	for i = 1, 4 do
		local plank = part({ Size = Vector3.new(34, 2.4, 0.8), Color = Color3.fromRGB(150, 100, 50), Material = Enum.Material.WoodPlanks, Parent = lobby })
		plank.CFrame = CFrame.new(30, 4 + i * 5, H - 2.4) * CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 12 or -12))
	end
	local exitSign = part({ Size = Vector3.new(36, 8, 1), Position = Vector3.new(30, 32, H - 1.5), Color = Color3.fromRGB(200, 20, 20), Material = Enum.Material.Neon, Parent = lobby })
	sign(exitSign, Enum.NormalId.Front, "⛔ EXIT BLOCKED! ⛔", Color3.new(1, 1, 1))
	local hint = part({ Size = Vector3.new(36, 6, 1), Position = Vector3.new(30, 42, H - 1.5), Color = Color3.fromRGB(20, 10, 30), Parent = lobby })
	sign(hint, Enum.NormalId.Front, "📻 Climb to the ROOF and radio for help! 📻", Color3.fromRGB(255, 255, 120))

	-- decorations: palms + glowing pillars
	for _, pos in { Vector3.new(-40, 0, -40), Vector3.new(40, 0, -40), Vector3.new(-40, 0, 60), Vector3.new(40, 0, 60) } do
		buildPalm(lobby, pos)
	end
	for _, pos in { Vector3.new(-70, 0, -70), Vector3.new(70, 0, -70), Vector3.new(-70, 0, 80), Vector3.new(70, 0, 80) } do
		part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, 5, 5), Position = pos + Vector3.new(0, height / 2, 0), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(80, 50, 140), Parent = lobby })
		for y = 8, height - 6, 12 do
			local ring = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 6.5, 6.5), Position = pos + Vector3.new(0, y, 0), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromHSV((y / height), 0.9, 1), Material = Enum.Material.Neon, CanCollide = false, Parent = lobby })
			CollectionService:AddTag(ring, "ColorCycle")
		end
	end
end

----------------------------------------------------------------------
-- TOWER FLOORS
----------------------------------------------------------------------
local function buildFloor(parent: Instance, f: number): FloorRefs
	local y = Config.FloorY(f)
	local hx, hz = Config.FloorHalfX, Config.FloorHalfZ
	local H = Config.ArenaHeight
	local theme = Config.FloorColors[(f - 1) % #Config.FloorColors + 1]
	local disaster = Config.Disasters[f]
	local model = Instance.new("Model")
	model.Name = "Floor" .. f
	model.Parent = parent

	local zSplit = hz - Config.AirlockDepth
	-- arena floor (separate so disasters can restyle it)
	local arenaFloor = part({
		Name = "ArenaFloor",
		Size = Vector3.new(hx * 2, 2, hz + zSplit),
		Position = Vector3.new(0, y - 1, (-hz + zSplit) / 2),
		Color = Color3.fromRGB(70, 70, 90),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	-- grid lines on arena floor for that "game show" look
	for x = -hx + 20, hx - 20, 20 do
		part({ Size = Vector3.new(0.3, 0.05, hz + zSplit), Position = Vector3.new(x, y + 0.02, (-hz + zSplit) / 2), Color = theme, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Parent = model })
	end
	-- airlock floor
	part({ Size = Vector3.new(hx * 2, 2, Config.AirlockDepth), Position = Vector3.new(0, y - 1, hz - Config.AirlockDepth / 2), Color = Color3.fromRGB(30, 30, 45), Material = Enum.Material.DiamondPlate, Parent = model })
	-- ceiling
	part({ Size = Vector3.new(hx * 2 + 4, 2, hz * 2 + 4), Position = Vector3.new(0, y + H + 1, 0), Color = Color3.fromRGB(40, 40, 55), Parent = model })
	for x = -40, 40, 40 do
		for z = -40, 40, 40 do
			local lp = part({ Size = Vector3.new(10, 0.4, 10), Position = Vector3.new(x, y + H - 0.2, z), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Parent = model })
			local sl = Instance.new("SurfaceLight")
			sl.Face = Enum.NormalId.Bottom
			sl.Range = 45
			sl.Brightness = 1.5
			sl.Angle = 120
			sl.Parent = lp
		end
	end
	-- outer walls with window band
	local wallColor = Color3.fromRGB(50, 45, 70)
	local function wall(pos: Vector3, size: Vector3)
		part({ Size = size, Position = pos, Color = wallColor, Material = Enum.Material.Concrete, Parent = model })
	end
	wall(Vector3.new(0, y + H / 2, -hz - 1), Vector3.new(hx * 2 + 4, H, 2))
	wall(Vector3.new(0, y + H / 2, hz + 1), Vector3.new(hx * 2 + 4, H, 2))
	wall(Vector3.new(-hx - 1, y + H / 2, 0), Vector3.new(2, H, hz * 2 + 4))
	wall(Vector3.new(hx + 1, y + H / 2, 0), Vector3.new(2, H, hz * 2 + 4))
	for _, trimY in { y + 0.4, y + H - 0.6 } do
		part({ Size = Vector3.new(hx * 2, 0.8, 0.5), Position = Vector3.new(0, trimY, -hz + 0.2), Color = theme, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Parent = model })
		part({ Size = Vector3.new(0.5, 0.8, hz * 2), Position = Vector3.new(-hx + 0.2, trimY, 0), Color = theme, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Parent = model })
		part({ Size = Vector3.new(0.5, 0.8, hz * 2), Position = Vector3.new(hx - 0.2, trimY, 0), Color = theme, Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, Parent = model })
	end

	-- glass divider between airlock and arena
	part({
		Name = "AirlockGlass",
		Size = Vector3.new(hx * 2, H, 1),
		Position = Vector3.new(0, y + H / 2, zSplit),
		Color = Color3.fromRGB(180, 230, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.65,
		Parent = model,
	})
	part({ Size = Vector3.new(hx * 2, 1, 1.4), Position = Vector3.new(0, y + 0.5, zSplit), Color = theme, Material = Enum.Material.Neon, Parent = model })

	-- big floor number + disaster name on the back wall of the airlock (facing the arena glass)
	local banner = part({ Size = Vector3.new(60, 12, 1), Position = Vector3.new(0, y + 24, hz - 0.2), Color = Color3.fromRGB(15, 10, 30), Parent = model })
	sign(banner, Enum.NormalId.Front, string.format("FLOOR %d  %s", f, disaster and (disaster.emoji .. " " .. disaster.name) or ""), theme)
	-- status board inside the airlock (shows countdowns)
	local statusPart = part({ Size = Vector3.new(40, 6, 1), Position = Vector3.new(0, y + 14, hz - 0.2), Color = Color3.fromRGB(10, 10, 20), Parent = model })
	local statusLabel = sign(statusPart, Enum.NormalId.Front, "Waiting for players...", Color3.fromRGB(255, 255, 255))
	-- floor number painted on the arena's far wall
	local farSign = part({ Size = Vector3.new(50, 14, 1), Position = Vector3.new(0, y + 26, -hz + 0.6), Color = Color3.fromRGB(15, 10, 30), Parent = model })
	sign(farSign, Enum.NormalId.Back, "FLOOR " .. f .. " / " .. Config.FloorCount, theme)

	-- return to lobby pad in airlock
	local lobbyPad = part({ Name = "LobbyPad", Size = Vector3.new(8, 0.6, 8), Position = Vector3.new(hx - 8, y + 0.3, hz - Config.AirlockDepth / 2), Color = Color3.fromRGB(255, 80, 80), Material = Enum.Material.Neon, Parent = model })
	billboard(lobbyPad, "🏠 LOBBY", Color3.fromRGB(255, 150, 150), Vector2.new(140, 50), 3)
	CollectionService:AddTag(lobbyPad, "LobbyPad")
	-- skip floor pedestal in airlock
	local skipPed = part({ Size = Vector3.new(5, 4, 5), Position = Vector3.new(-hx + 8, y + 2, hz - Config.AirlockDepth / 2), Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.Neon, Parent = model })
	billboard(skipPed, "⏭️ SKIP FLOOR", Color3.fromRGB(255, 230, 120), Vector2.new(170, 50), 4)
	prompt(skipPed, "Skip Floor", "Robux", "SkipFloor")

	-- arena props: corner platforms with ramps + centre stage (disasters may hide these)
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = model
	local arenaCenterZ = (-hz + zSplit) / 2
	local platH = 8
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			local px = cx * (hx - 12)
			local pz = arenaCenterZ + cz * ((hz + zSplit) / 2 - 12)
			part({ Name = "Platform", Size = Vector3.new(16, platH, 16), Position = Vector3.new(px, y + platH / 2, pz), Color = theme, Material = Enum.Material.SmoothPlastic, Parent = props })
			part({ Size = Vector3.new(16.4, 0.4, 16.4), Position = Vector3.new(px, y + platH + 0.2, pz), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, CanCollide = false, Parent = props })
			-- ramp pointing toward the arena centre along x
			local ramp = wedge({ Size = Vector3.new(10, platH, 14), Color = Color3.fromRGB(200, 200, 220), Parent = props })
			ramp.CFrame = CFrame.new(px - cx * 13, y + platH / 2, pz) * CFrame.Angles(0, math.rad(cx > 0 and 90 or -90), 0)
		end
	end
	part({ Name = "Stage", Size = Vector3.new(18, 3, 18), Position = Vector3.new(0, y + 1.5, arenaCenterZ), Color = Color3.fromRGB(240, 240, 255), Material = Enum.Material.SmoothPlastic, Parent = props })

	local hazards = Instance.new("Folder")
	hazards.Name = "Hazards"
	hazards.Parent = model

	local center, size = Config.ArenaBounds(f)
	return {
		index = f,
		model = model,
		arenaFloor = arenaFloor,
		props = props,
		hazards = hazards,
		center = Vector3.new(center.X, y, center.Z),
		size = size,
		statusLabel = statusLabel,
	}
end

local function buildRoof(parent: Instance)
	local y = Config.FloorY(Config.FloorCount + 1)
	local hx, hz = Config.FloorHalfX, Config.FloorHalfZ
	local roof = Instance.new("Model")
	roof.Name = "Roof"
	roof.Parent = parent
	part({ Size = Vector3.new(hx * 2 + 4, 2, hz * 2 + 4), Position = Vector3.new(0, y - 1, 0), Color = Color3.fromRGB(70, 70, 80), Material = Enum.Material.Concrete, Parent = roof })
	-- railings
	for _, s in { -1, 1 } do
		part({ Size = Vector3.new(hx * 2 + 4, 5, 1), Position = Vector3.new(0, y + 2.5, s * (hz + 1.5)), Color = Color3.fromRGB(255, 220, 0), Material = Enum.Material.Neon, Transparency = 0.3, Parent = roof })
		part({ Size = Vector3.new(1, 5, hz * 2 + 4), Position = Vector3.new(s * (hx + 1.5), y + 2.5, 0), Color = Color3.fromRGB(255, 220, 0), Material = Enum.Material.Neon, Transparency = 0.3, Parent = roof })
	end
	-- invisible tall walls so nobody falls off
	for _, s in { -1, 1 } do
		part({ Size = Vector3.new(hx * 2 + 4, 60, 1), Position = Vector3.new(0, y + 30, s * (hz + 2)), Transparency = 1, Parent = roof })
		part({ Size = Vector3.new(1, 60, hz * 2 + 4), Position = Vector3.new(s * (hx + 2), y + 30, 0), Transparency = 1, Parent = roof })
	end
	-- helipad
	part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 44, 44), Position = Vector3.new(0, y + 0.2, -15), Orientation = Vector3.new(0, 0, 90), Color = Color3.fromRGB(40, 40, 45), Parent = roof })
	local hLetter = part({ Size = Vector3.new(24, 0.1, 24), Position = Vector3.new(0, y + 0.45, -15), Transparency = 1, CanCollide = false, Parent = roof })
	sign(hLetter, Enum.NormalId.Top, "H", Color3.fromRGB(255, 255, 255))
	-- radio antenna tower
	local mast = part({ Size = Vector3.new(2, 40, 2), Position = Vector3.new(30, y + 20, 35), Color = Color3.fromRGB(200, 30, 30), Material = Enum.Material.Metal, Parent = roof })
	local beacon = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(3, 3, 3), Position = mast.Position + Vector3.new(0, 21, 0), Color = Color3.fromRGB(255, 0, 0), Material = Enum.Material.Neon, Parent = roof })
	CollectionService:AddTag(beacon, "Blinker")
	-- radio console
	part({ Size = Vector3.new(10, 4, 5), Position = Vector3.new(0, y + 2, 32), Color = Color3.fromRGB(60, 60, 70), Material = Enum.Material.Metal, Parent = roof })
	local radio = part({ Name = "Radio", Size = Vector3.new(6, 4, 3), Position = Vector3.new(0, y + 6, 32), Color = Color3.fromRGB(40, 120, 40), Material = Enum.Material.Metal, Parent = roof })
	part({ Size = Vector3.new(0.3, 6, 0.3), Position = radio.Position + Vector3.new(2, 5, 0), Color = Color3.fromRGB(200, 200, 200), Material = Enum.Material.Metal, Parent = roof })
	billboard(radio, "📻 RADIO FOR HELP! 📻", Color3.fromRGB(120, 255, 120), Vector2.new(320, 70), 6)
	sparkles(radio, Color3.fromRGB(120, 255, 120), 30)
	prompt(radio, "RADIO FOR HELP!", "Emergency Radio", "Radio", 1)
	local roofSign = part({ Size = Vector3.new(50, 10, 1), Position = Vector3.new(0, y + 12, hz + 0.5), Color = Color3.fromRGB(10, 10, 20), Parent = roof })
	sign(roofSign, Enum.NormalId.Front, "🎉 YOU MADE IT TO THE ROOF! 🎉", Color3.fromRGB(255, 230, 0))
	WorldBuilder.Roof = roof
end

----------------------------------------------------------------------
function WorldBuilder.Build()
	-- each piece is built separately so one problem can't stop the rest
	Remotes.Safe("Lighting", buildLighting)
	Remotes.Safe("Lobby", buildLobby)
	local tower = Instance.new("Model")
	tower.Name = "Tower"
	tower.Parent = workspace
	for f = 1, Config.FloorCount do
		Remotes.Safe("Floor " .. f, function()
			WorldBuilder.Floors[f] = buildFloor(tower, f)
		end)
	end
	Remotes.Safe("Roof", function()
		buildRoof(tower)
	end)
end

return WorldBuilder
