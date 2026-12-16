-- Builds the whole map from code: lobby (ground floor), 20 tower floors and the roof.
-- Theme: a torch-lit dungeon tower - stone, wood, iron, chains, banners and gold.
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
-- palette
----------------------------------------------------------------------
local C = {
	Stone = Color3.fromRGB(112, 104, 96),
	StoneLight = Color3.fromRGB(140, 132, 120),
	StoneDark = Color3.fromRGB(72, 66, 62),
	Grout = Color3.fromRGB(35, 32, 30),
	Moss = Color3.fromRGB(80, 96, 62),
	Wood = Color3.fromRGB(120, 80, 45),
	WoodDark = Color3.fromRGB(72, 46, 28),
	Iron = Color3.fromRGB(58, 58, 62),
	Gold = Color3.fromRGB(225, 175, 60),
	Flame = Color3.fromRGB(255, 150, 50),
	Parchment = Color3.fromRGB(236, 216, 170),
	Ink = Color3.fromRGB(60, 35, 20),
	Crimson = Color3.fromRGB(150, 28, 34),
	Royal = Color3.fromRGB(40, 60, 150),
	Magic = Color3.fromRGB(90, 255, 200),
}
WorldBuilder.Colors = C

local SIGN_FONT = Enum.Font.Fantasy

----------------------------------------------------------------------
-- generic helpers
----------------------------------------------------------------------
local function make(className: string, props: { [string]: any }): any
	local p = Instance.new(className)
	if p:IsA("BasePart") then
		p.Anchored = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = Enum.Material.SmoothPlastic
	end
	local parent = props.Parent
	props.Parent = nil
	-- Shape first so sizes aren't overridden
	if props.Shape then
		(p :: any).Shape = props.Shape
		props.Shape = nil
	end
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function part(props: { [string]: any }): Part
	return make("Part", props)
end
WorldBuilder.Part = part

local function wedge(props: { [string]: any }): WedgePart
	return make("WedgePart", props)
end

-- cylinder standing upright (Roblox cylinders lie along X by default)
local function column(parent: Instance, pos: Vector3, height: number, diameter: number, color: Color3, material: Enum.Material, extra: { [string]: any }?): Part
	local props = {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material,
		Parent = parent,
	}
	if extra then
		for k, v in extra do
			props[k] = v
		end
	end
	return part(props)
end

-- text on the FRONT face of a part (build the part facing the viewer with CFrame.lookAt)
local function sign(p: BasePart, text: string, color: Color3?, bg: Color3?, font: Enum.Font?, face: Enum.NormalId?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0.3
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = bg or C.Parchment
	label.BackgroundTransparency = bg and 0 or 1
	label.Font = font or SIGN_FONT
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or C.Gold
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = Color3.fromRGB(25, 15, 8)
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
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
	label.TextStrokeColor3 = Color3.fromRGB(30, 15, 5)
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
	pe.Size = NumberSequence.new(0.5, 0)
	pe.Parent = p
	return pe
end
WorldBuilder.Sparkles = sparkles

local function spin(p: BasePart, speed: number)
	-- tagged parts are spun smoothly on each client (see client Effects)
	p:SetAttribute("Spin", speed)
	CollectionService:AddTag(p, "Spinner")
end

-- warm flickering light (flicker is animated on the client, see "TorchLight")
local function fireLight(p: BasePart, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light:SetAttribute("Base", brightness)
	light.Parent = p
	CollectionService:AddTag(light, "TorchLight")
	return light
end

local function embers(p: BasePart, rate: number)
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 80, 20))
	pe.LightEmission = 1
	pe.Rate = rate
	pe.Lifetime = NumberRange.new(1, 2)
	pe.Speed = NumberRange.new(2, 4)
	pe.Acceleration = Vector3.new(0, 4, 0)
	pe.SpreadAngle = Vector2.new(25, 25)
	pe.Size = NumberSequence.new(0.25, 0)
	pe.Parent = p
end

----------------------------------------------------------------------
-- dungeon props
----------------------------------------------------------------------
-- Wall torch. `cf` sits on the wall surface with its look vector pointing into the room.
local function torch(parent: Instance, cf: CFrame, light: boolean?)
	part({ Size = Vector3.new(0.7, 0.7, 1.4), CFrame = cf * CFrame.new(0, 0, -0.7), Color = C.Iron, Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	part({ Size = Vector3.new(0.5, 2.4, 0.5), CFrame = cf * CFrame.new(0, 0.7, -1.5) * CFrame.Angles(math.rad(-20), 0, 0), Color = C.WoodDark, Material = Enum.Material.Wood, CanCollide = false, Parent = parent })
	local flame = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), CFrame = cf * CFrame.new(0, 2, -1.95), Color = C.Flame, Material = Enum.Material.Neon, Transparency = 0.25, CanCollide = false, CanQuery = false, CastShadow = false, Parent = parent })
	local fire = Instance.new("Fire")
	fire.Size = 2.2
	fire.Heat = 7
	fire.Color = Color3.fromRGB(255, 150, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 60, 0)
	fire.Parent = flame
	if light ~= false then
		fireLight(flame, 22, 1.4)
	end
	return flame
end
WorldBuilder.Torch = torch

local function brazier(parent: Instance, pos: Vector3, scale: number?)
	local s = scale or 1
	column(parent, pos + Vector3.new(0, 1.5 * s, 0), 3 * s, 3 * s, C.StoneDark, Enum.Material.Cobblestone)
	column(parent, pos + Vector3.new(0, 3.6 * s, 0), 1.2 * s, 5 * s, C.Iron, Enum.Material.CorrodedMetal)
	local coals = column(parent, pos + Vector3.new(0, 4.2 * s, 0), 0.4 * s, 4.2 * s, Color3.fromRGB(255, 90, 20), Enum.Material.Neon, { CanCollide = false })
	local fire = Instance.new("Fire")
	fire.Size = 5 * s
	fire.Heat = 12
	fire.Parent = coals
	fireLight(coals, 30 * s, 2)
	embers(coals, 8)
	return coals
end

local function chain(parent: Instance, from: Vector3, to: Vector3)
	local dir = to - from
	local len = dir.Magnitude
	local links = math.max(1, math.floor(len / 1.4))
	for i = 0, links - 1 do
		local p = from + dir * ((i + 0.5) / links)
		part({
			Size = Vector3.new(0.25, 0.7, 1.4),
			CFrame = CFrame.lookAt(p, to) * CFrame.Angles(0, 0, (i % 2) * math.rad(90)),
			Color = C.Iron,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- hanging chandelier with candles
local function chandelier(parent: Instance, pos: Vector3, ceilingY: number)
	chain(parent, Vector3.new(pos.X, ceilingY, pos.Z), pos + Vector3.new(0, 1, 0))
	column(parent, pos, 0.6, 1.5, C.Iron, Enum.Material.Metal, { CanCollide = false })
	local r = 4
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local p = pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		part({ Size = Vector3.new(0.4, 0.4, 3.2), CFrame = CFrame.lookAt(p, p + Vector3.new(-math.sin(a), 0, math.cos(a))), Color = C.Iron, Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, Parent = parent })
		if i % 2 == 0 then
			column(parent, p + Vector3.new(0, 0.8, 0), 1.2, 0.5, Color3.fromRGB(245, 235, 210), Enum.Material.SmoothPlastic, { CanCollide = false, CanQuery = false })
			part({ Shape = Enum.PartType.Ball, Size = Vector3.new(0.35, 0.35, 0.35), Position = p + Vector3.new(0, 1.6, 0), Color = Color3.fromRGB(255, 200, 90), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false, CastShadow = false, Parent = parent })
		end
	end
	local glow = part({ Size = Vector3.new(0.2, 0.2, 0.2), Position = pos + Vector3.new(0, 1.5, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = parent })
	fireLight(glow, 45, 1.3)
end

-- row of vertical iron bars between a and b (horizontal), from baseY up `height`
local function bars(parent: Instance, a: Vector3, b: Vector3, baseY: number, height: number, spacing: number, color: Color3?, tag: string?)
	local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local len = dir.Magnitude
	local n = math.floor(len / spacing)
	local list = {}
	for i = 0, n do
		local p = Vector3.new(a.X, baseY + height / 2, a.Z) + dir.Unit * (i * len / n)
		local bar = column(parent, p, height, 0.45, color or C.Iron, Enum.Material.Metal, { CanCollide = false, CanQuery = false })
		table.insert(list, bar)
	end
	for _, y in { baseY + 0.4, baseY + height - 0.4, baseY + height * 0.55 } do
		local mid = Vector3.new((a.X + b.X) / 2, y, (a.Z + b.Z) / 2)
		local band = part({ Size = Vector3.new(0.5, 0.5, len), CFrame = CFrame.lookAt(mid, mid + dir), Color = color or C.Iron, Material = Enum.Material.Metal, CanCollide = false, CanQuery = false, Parent = parent })
		table.insert(list, band)
	end
	if tag then
		for _, p in list do
			CollectionService:AddTag(p, tag)
		end
	end
	return list
end

-- fabric banner hanging on a wall; `cf` on the wall surface, looking into the room
local function banner(parent: Instance, cf: CFrame, w: number, h: number, color: Color3, text: string): TextLabel
	part({ Size = Vector3.new(w + 1.5, 0.5, 0.5), CFrame = cf * CFrame.new(0, h / 2 + 0.3, -0.6), Color = C.Gold, Material = Enum.Material.Metal, CanCollide = false, Parent = parent })
	local cloth = part({ Size = Vector3.new(w, h, 0.2), CFrame = cf * CFrame.new(0, 0, -0.5), Color = color, Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false, Parent = parent })
	return sign(cloth, text, C.Gold)
end

-- wooden sign board with an iron rim; returns the text label
local function board(parent: Instance, cf: CFrame, w: number, h: number, text: string, textColor: Color3?, parchment: boolean?): TextLabel
	part({ Size = Vector3.new(w + 1, h + 1, 0.6), CFrame = cf * CFrame.new(0, 0, -0.3), Color = C.Iron, Material = Enum.Material.Metal, Parent = parent })
	local face = part({ Size = Vector3.new(w, h, 0.4), CFrame = cf * CFrame.new(0, 0, -0.7), Color = C.Wood, Material = Enum.Material.WoodPlanks, Parent = parent })
	if parchment then
		return sign(face, text, textColor or C.Ink, C.Parchment)
	end
	return sign(face, text, textColor or C.Gold)
end

local function barrel(parent: Instance, pos: Vector3)
	column(parent, pos + Vector3.new(0, 2, 0), 4, 3.2, C.Wood, Enum.Material.WoodPlanks)
	for _, y in { 0.7, 3.3 } do
		column(parent, pos + Vector3.new(0, y, 0), 0.3, 3.35, C.Iron, Enum.Material.Metal, { CanCollide = false })
	end
end

local function crate(parent: Instance, pos: Vector3, s: number?)
	local size = s or 3.5
	local c = part({ Size = Vector3.new(size, size, size), Position = pos + Vector3.new(0, size / 2, 0), Color = C.Wood, Material = Enum.Material.WoodPlanks, Parent = parent })
	c.Orientation = Vector3.new(0, math.random(-20, 20), 0)
	return c
end

-- engaged stone pillar on a wall; `cf` on the wall at floor level, looking into the room
local function wallPillar(parent: Instance, cf: CFrame, height: number, withTorch: boolean)
	part({ Size = Vector3.new(5, height, 2.5), CFrame = cf * CFrame.new(0, height / 2, -1.25), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = parent })
	part({ Size = Vector3.new(6, 1.5, 3.2), CFrame = cf * CFrame.new(0, 0.75, -1.6), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = parent })
	if withTorch then
		torch(parent, cf * CFrame.new(0, 10, -2.5))
	end
end

local function cobweb(parent: Instance, cf: CFrame)
	local w = wedge({ Size = Vector3.new(0.1, 6, 6), Color = Color3.fromRGB(235, 235, 235), Material = Enum.Material.SmoothPlastic, Transparency = 0.65, CanCollide = false, CanQuery = false, CastShadow = false, Parent = parent })
	w.CFrame = cf
end

----------------------------------------------------------------------
-- Lighting: warm torch-lit dusk with haze
----------------------------------------------------------------------
local function buildLighting()
	Lighting.ClockTime = 19.3
	Lighting.Brightness = 1.4
	Lighting.Ambient = Color3.fromRGB(105, 92, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(95, 92, 120)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.GlobalShadows = true
	Lighting.FogColor = Color3.fromRGB(40, 35, 45)

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.55
	bloom.Size = 26
	bloom.Threshold = 1.3
	bloom.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "BaseColor"
	cc.Saturation = 0.08
	cc.Contrast = 0.14
	cc.Brightness = 0.02
	cc.TintColor = Color3.fromRGB(255, 240, 222)
	cc.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.04
	rays.Parent = Lighting

	local atm = Instance.new("Atmosphere")
	atm.Density = 0.32
	atm.Color = Color3.fromRGB(180, 160, 150)
	atm.Decay = Color3.fromRGB(90, 70, 100)
	atm.Glare = 0.2
	atm.Haze = 1.6
	atm.Parent = Lighting
end

----------------------------------------------------------------------
-- LOBBY (ground floor of the tower: the great hall)
----------------------------------------------------------------------
local function buildArchway(parent: Instance, position: Vector3, magic: Color3, title: string, subtitle: string, locked: boolean): BasePart
	local model = Instance.new("Model")
	model.Name = title
	model.Parent = parent
	local w, h = 22, 26
	-- stacked-block columns
	for _, x in { -w / 2 - 2, w / 2 + 2 } do
		for y = 0, h - 3, 3 do
			local shade = (y / 3) % 2 == 0 and C.StoneLight or C.Stone
			part({ Size = Vector3.new(4 + (y % 6 == 0 and 0.4 or 0), 3, 4.4), Position = position + Vector3.new(x, y + 1.5, 0), Color = shade, Material = Enum.Material.Cobblestone, Parent = model })
		end
	end
	-- lintel + keystone
	part({ Size = Vector3.new(w + 8, 4, 4.4), Position = position + Vector3.new(0, h + 2, 0), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = model })
	local key = part({ Size = Vector3.new(5, 6, 5), Position = position + Vector3.new(0, h + 3, 0.2), Color = locked and C.StoneDark or C.Gold, Material = locked and Enum.Material.Slate or Enum.Material.Metal, Parent = model })
	local _ = key
	-- step in front
	part({ Size = Vector3.new(w + 12, 1, 10), Position = position + Vector3.new(0, 0.5, 4), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = model })

	local surface = part({
		Name = "PortalSurface",
		Size = Vector3.new(w, h, 1),
		Position = position + Vector3.new(0, h / 2, 0),
		Color = locked and Color3.fromRGB(20, 18, 22) or magic,
		Material = locked and Enum.Material.Slate or Enum.Material.ForceField,
		Transparency = locked and 0 or 0.05,
		CanCollide = locked,
		Parent = model,
	})
	if not locked then
		local pe = sparkles(surface, magic, 45)
		pe.Speed = NumberRange.new(3, 8)
		local light = Instance.new("PointLight")
		light.Color = magic
		light.Range = 28
		light.Brightness = 2.5
		light.Parent = surface
		brazier(model, position + Vector3.new(-w / 2 - 9, 0, 4))
		brazier(model, position + Vector3.new(w / 2 + 9, 0, 4))
	end

	-- carved title board above
	local boardCF = CFrame.lookAt(position + Vector3.new(0, h + 8.5, 2.6), position + Vector3.new(0, h + 8.5, 10))
	board(model, boardCF, w + 2, 5, title, locked and Color3.fromRGB(200, 190, 175) or C.Gold)
	local sub = billboard(surface, locked and ("🔒 " .. subtitle .. "\nSEALED - COMING SOON!") or subtitle, locked and Color3.fromRGB(230, 220, 200) or Color3.fromRGB(255, 230, 140), Vector2.new(320, 110), 0)
	sub.Parent.Name = "PortalLabel"

	if locked then
		-- iron portcullis + chains + padlock
		bars(model, position + Vector3.new(-w / 2, 0, 1.2), position + Vector3.new(w / 2, 0, 1.2), 0, h, 2.4)
		for i = -1, 1, 2 do
			chain(model, position + Vector3.new(-w / 2 * i, h - 2, 2.2), position + Vector3.new(w / 2 * i, 3, 2.2))
		end
		local lock = part({ Size = Vector3.new(4, 4.5, 1.6), Position = position + Vector3.new(0, h / 2, 2.6), Color = C.Gold, Material = Enum.Material.Metal, Parent = model })
		billboard(lock, "🔒", Color3.new(1, 1, 1), Vector2.new(80, 80), 0)
	end
	return surface
end

local function buildLobby()
	local H = Config.LobbyHalfSize
	local height = Config.LobbyHeight
	local lobby = Instance.new("Model")
	lobby.Name = "Lobby"
	lobby.Parent = workspace

	-- flagstone floor over dark grout
	part({ Size = Vector3.new(H * 2, 2, H * 2), Position = Vector3.new(0, -1.1, 0), Color = C.Grout, Material = Enum.Material.Slate, Parent = lobby })
	local tile = 20
	local count = math.floor(H * 2 / tile)
	local shades = { C.Stone, C.StoneLight, Color3.fromRGB(100, 96, 90), C.Stone }
	for i = 0, count - 1 do
		for j = 0, count - 1 do
			part({
				Size = Vector3.new(tile - 0.5, 2, tile - 0.5),
				Position = Vector3.new(-H + tile / 2 + i * tile, -1 + (math.random() * 0.06), -H + tile / 2 + j * tile),
				Color = shades[math.random(1, #shades)],
				Material = Enum.Material.Slate,
				Parent = lobby,
			})
		end
	end

	-- walls (brick), stone skirting, ceiling with wooden beams
	local walls = {
		{ Vector3.new(0, height / 2, -H - 1), Vector3.new(H * 2 + 4, height, 2) },
		{ Vector3.new(0, height / 2, H + 1), Vector3.new(H * 2 + 4, height, 2) },
		{ Vector3.new(-H - 1, height / 2, 0), Vector3.new(2, height, H * 2 + 4) },
		{ Vector3.new(H + 1, height / 2, 0), Vector3.new(2, height, H * 2 + 4) },
	}
	for _, w in walls do
		part({ Size = w[2], Position = w[1], Color = C.StoneDark, Material = Enum.Material.Brick, Parent = lobby })
		part({ Size = w[2] + Vector3.new(0.6, 0, 0.6) * Vector3.new(w[2].X > 3 and 0 or 1, 0, w[2].Z > 3 and 0 or 1) + Vector3.new(0, -height + 4, 0), Position = Vector3.new(w[1].X, 2, w[1].Z), Color = C.Stone, Material = Enum.Material.Cobblestone, Parent = lobby })
	end
	part({ Size = Vector3.new(H * 2 + 4, 2, H * 2 + 4), Position = Vector3.new(0, height + 1, 0), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = lobby })
	for z = -H + 10, H - 10, 22 do
		part({ Size = Vector3.new(H * 2, 3, 3), Position = Vector3.new(0, height - 1.5, z), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = lobby })
	end

	-- wall pillars with torches
	for x = -H + 20, H - 20, 30 do
		if x ~= 0 then -- (behind the tower portal)
			wallPillar(lobby, CFrame.lookAt(Vector3.new(x, 0, -H), Vector3.new(x, 0, 0)), height, math.abs(x) > 70)
		end
		if math.abs(x - 30) > 20 and math.abs(x + 60) > 22 then -- (not behind the exit door / leaderboard)
			wallPillar(lobby, CFrame.lookAt(Vector3.new(x, 0, H), Vector3.new(x, 0, 0)), height, true)
		end
	end
	for z = -H + 20, H - 20, 30 do
		if z < -36 or z > 36 then
			wallPillar(lobby, CFrame.lookAt(Vector3.new(-H, 0, z), Vector3.new(0, 0, z)), height, true)
		end
		if z ~= 30 then -- (codes tablet)
			wallPillar(lobby, CFrame.lookAt(Vector3.new(H, 0, z), Vector3.new(0, 0, z)), height, z ~= -30)
		end
	end

	-- barred windows high on the side walls (moonlight)
	for _, side in { -1, 1 } do
		for z = -75, 75, 50 do
			local inner = side * (H - 0.2)
			part({ Size = Vector3.new(2.2, 14, 6), Position = Vector3.new(side * (H + 1), 40, z), Color = Color3.fromRGB(120, 150, 210), Material = Enum.Material.Glass, Transparency = 0.45, Parent = lobby })
			bars(lobby, Vector3.new(inner, 0, z - 3), Vector3.new(inner, 0, z + 3), 33, 14, 1.5)
			local beam = part({ Size = Vector3.new(0.2, 0.2, 0.2), Position = Vector3.new(inner - side * 2, 40, z), Transparency = 1, CanCollide = false, Parent = lobby })
			local moon = Instance.new("SpotLight")
			moon.Color = Color3.fromRGB(150, 180, 255)
			moon.Range = 40
			moon.Brightness = 1.2
			moon.Angle = 50
			moon.Face = side > 0 and Enum.NormalId.Left or Enum.NormalId.Right
			moon.Parent = beam
		end
	end

	-- chandeliers
	for _, p in { Vector3.new(-50, 0, -45), Vector3.new(50, 0, -45), Vector3.new(-50, 0, 55), Vector3.new(50, 0, 55), Vector3.new(0, 0, 25) } do
		chandelier(lobby, Vector3.new(p.X, height - 18, p.Z), height)
	end

	-- floating dust in the torchlight
	local dust = part({ Size = Vector3.new(H * 2 - 10, 30, H * 2 - 10), Position = Vector3.new(0, 18, 0), Transparency = 1, CanCollide = false, CanQuery = false, Parent = lobby })
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Color = ColorSequence.new(Color3.fromRGB(255, 220, 170))
	motes.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
	motes.Size = NumberSequence.new(0.15)
	motes.Rate = 60
	motes.Lifetime = NumberRange.new(6, 10)
	motes.Speed = NumberRange.new(0.3, 1)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Parent = dust

	-- spawn: rune circle dais
	column(lobby, Vector3.new(0, 0.4, 30), 0.8, 22, C.StoneLight, Enum.Material.Slate)
	column(lobby, Vector3.new(0, 0.82, 30), 0.05, 19, C.Magic, Enum.Material.Neon, { Transparency = 0.75, CanCollide = false, CastShadow = false })
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "LobbySpawn"
	spawnPad.Anchored = true
	spawnPad.Size = Vector3.new(14, 0.2, 14)
	spawnPad.Position = Vector3.new(0, 0.9, 30)
	spawnPad.Transparency = 1
	spawnPad.CanCollide = false
	spawnPad.Duration = 0
	spawnPad.Neutral = true
	spawnPad.Parent = lobby
	local decal = spawnPad:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	WorldBuilder.LobbySpawn = CFrame.new(0, 4, 30)

	-- great fire pit in the middle of the hall
	local pitCenter = Vector3.new(0, 0, -15)
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		local p = pitCenter + Vector3.new(math.cos(a) * 8, 1.2, math.sin(a) * 8)
		part({ Size = Vector3.new(4.2, 2.4, 3), CFrame = CFrame.lookAt(p, pitCenter + Vector3.new(0, 1.2, 0)), Color = i % 2 == 0 and C.Stone or C.StoneLight, Material = Enum.Material.Cobblestone, Parent = lobby })
	end
	local coals = column(lobby, pitCenter + Vector3.new(0, 0.6, 0), 1.2, 13, Color3.fromRGB(255, 90, 20), Enum.Material.Neon, { CanCollide = true })
	local logs = part({ Size = Vector3.new(8, 1.2, 1.2), CFrame = CFrame.new(pitCenter + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, math.rad(30), 0), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = lobby })
	part({ Size = Vector3.new(8, 1.2, 1.2), CFrame = CFrame.new(pitCenter + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, math.rad(-40), 0), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = lobby })
	local fire = Instance.new("Fire")
	fire.Size = 12
	fire.Heat = 20
	fire.Parent = logs
	fireLight(coals, 50, 2.5)
	embers(coals, 25)

	-- giant hanging title board (on chains)
	local titleCF = CFrame.lookAt(Vector3.new(0, 49, -H + 4), Vector3.new(0, 49, 0))
	local titleLabel = board(lobby, titleCF, 100, 15, "SURVIVE DISASTER TOWER!", C.Gold)
	titleLabel.Name = "TitleLabel"
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 200, 80)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 245, 200)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 160, 40)),
	})
	grad.Parent = titleLabel
	CollectionService:AddTag(grad, "RainbowGradient")
	for _, x in { -45, 45 } do
		chain(lobby, Vector3.new(x, height, -H + 3), Vector3.new(x, 57, -H + 3))
	end

	-- PORTALS (north wall)
	local portalZ = -H + 8
	local towerPortal = buildArchway(lobby, Vector3.new(0, 0, portalZ), C.Magic, "TOWER I", "▲ CLIMB THE TOWER ▲\n20 DISASTERS", false)
	towerPortal.Name = "TowerPortal"
	CollectionService:AddTag(towerPortal, "TowerPortal")
	for i, future in Config.FutureTowers do
		local x = (i == 1) and -58 or 58
		local surface = buildArchway(lobby, Vector3.new(x, 0, portalZ), future.color, future.name, future.subtitle, true)
		surface.Name = "LockedPortal"
		CollectionService:AddTag(surface, "LockedPortal")
	end

	------------------------------------------------------------------
	-- ROYAL VAULT (VIP, west side)
	------------------------------------------------------------------
	local vip = Instance.new("Model")
	vip.Name = "VIPLounge"
	vip.Parent = lobby
	local vx0, vx1 = -H, -H + 40
	local vcx = (vx0 + vx1) / 2
	part({ Size = Vector3.new(40, 0.3, 60), Position = Vector3.new(vcx, 0.15, 0), Color = Color3.fromRGB(60, 50, 40), Material = Enum.Material.Marble, Parent = vip })
	part({ Size = Vector3.new(30, 0.35, 10), Position = Vector3.new(vcx + 3, 0.2, 0), Color = C.Crimson, Material = Enum.Material.Fabric, CanCollide = false, Parent = vip })
	for _, z in { -30, 30 } do
		part({ Size = Vector3.new(40, 26, 2), Position = Vector3.new(vcx, 13, z), Color = C.StoneDark, Material = Enum.Material.Brick, Parent = vip })
		part({ Size = Vector3.new(40, 1.2, 2.6), Position = Vector3.new(vcx, 26, z), Color = C.Gold, Material = Enum.Material.Metal, Parent = vip })
		banner(vip, CFrame.lookAt(Vector3.new(vcx, 15, z - math.sign(z) * 1), Vector3.new(vcx, 15, 0)), 8, 12, C.Crimson, "👑")
	end
	part({ Size = Vector3.new(40, 2, 62), Position = Vector3.new(vcx, 27, 0), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = vip })
	-- front wall with gate opening
	for _, seg in { { -22.5, 15 }, { 22.5, 15 } } do
		part({ Size = Vector3.new(2, 26, seg[2]), Position = Vector3.new(vx1, 13, seg[1]), Color = C.StoneDark, Material = Enum.Material.Brick, Parent = vip })
	end
	part({ Size = Vector3.new(2, 12, 30), Position = Vector3.new(vx1, 20, 0), Color = C.StoneDark, Material = Enum.Material.Brick, Parent = vip })
	board(vip, CFrame.lookAt(Vector3.new(vx1 + 1, 20, 0), Vector3.new(vx1 + 10, 20, 0)), 24, 5, "👑 ROYAL VAULT 👑", C.Gold)
	torch(vip, CFrame.lookAt(Vector3.new(vx1 + 1, 0, -19), Vector3.new(vx1 + 10, 0, -19)) * CFrame.new(0, 10, 0))
	torch(vip, CFrame.lookAt(Vector3.new(vx1 + 1, 0, 19), Vector3.new(vx1 + 10, 0, 19)) * CFrame.new(0, 10, 0))
	-- golden portcullis: solid for everyone, VIPs see it rise (client side)
	local door = part({
		Name = "VIPDoor",
		Size = Vector3.new(1, 14, 30),
		Position = Vector3.new(vx1, 7, 0),
		Color = C.Gold,
		Material = Enum.Material.ForceField,
		Transparency = 0.6,
		Parent = vip,
	})
	CollectionService:AddTag(door, "VIPDoor")
	bars(vip, Vector3.new(vx1 + 0.6, 0, -14.5), Vector3.new(vx1 + 0.6, 0, 14.5), 0, 14, 2.2, C.Gold, "VIPGateBar")
	billboard(door, "👑 VIP ONLY 👑\nTouch to unlock!", C.Gold, Vector2.new(260, 90), 9)
	-- throne on a dais
	part({ Size = Vector3.new(10, 1.5, 12), Position = Vector3.new(-H + 7, 0.75, 0), Color = C.StoneLight, Material = Enum.Material.Marble, Parent = vip })
	local throneBack = part({ Size = Vector3.new(1.5, 14, 8), Position = Vector3.new(-H + 3.5, 8.5, 0), Color = C.Gold, Material = Enum.Material.Metal, Parent = vip })
	part({ Size = Vector3.new(1.6, 10, 5), Position = Vector3.new(-H + 4.3, 8, 0), Color = C.Crimson, Material = Enum.Material.Fabric, Parent = vip })
	for _, z in { -3.6, 3.6 } do
		part({ Size = Vector3.new(6, 1, 1), Position = Vector3.new(-H + 7, 4.5, z), Color = C.Gold, Material = Enum.Material.Metal, Parent = vip })
	end
	local seat = Instance.new("Seat")
	seat.Anchored = true
	seat.Size = Vector3.new(6, 1, 6)
	seat.Position = Vector3.new(-H + 7, 2.5, 0)
	seat.Color = C.Crimson
	seat.Material = Enum.Material.Fabric
	seat.Orientation = Vector3.new(0, 90, 0)
	seat.Parent = vip
	sparkles(throneBack, C.Gold, 12)
	-- treasure heaps
	for _, pos in { Vector3.new(-H + 10, 0, -22), Vector3.new(-H + 10, 0, 22), Vector3.new(-H + 30, 0, 24) } do
		for _ = 1, 14 do
			local r = math.random(1, 3)
			part({ Shape = Enum.PartType.Ball, Size = Vector3.new(r, r, r), Position = pos + Vector3.new(math.random(-3, 3), r / 3, math.random(-3, 3)), Color = C.Gold, Material = Enum.Material.Metal, Parent = vip })
		end
		local gem = part({ Size = Vector3.new(1.4, 1.4, 1.4), Position = pos + Vector3.new(0, 2.6, 0), Orientation = Vector3.new(45, 45, 0), Color = Color3.fromRGB(80, 220, 255), Material = Enum.Material.Glass, Parent = vip })
		sparkles(gem, Color3.fromRGB(150, 240, 255), 6)
	end
	brazier(vip, Vector3.new(-H + 34, 0, -10), 0.8)
	brazier(vip, Vector3.new(-H + 34, 0, 10), 0.8)
	-- VIP chest
	local vchest = part({ Name = "VIPChest", Size = Vector3.new(6, 3.5, 4), Position = Vector3.new(-H + 26, 1.75, -20), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = vip })
	part({ Size = Vector3.new(6.3, 1.4, 4.3), Position = Vector3.new(-H + 26, 4.2, -20), Color = C.Gold, Material = Enum.Material.Metal, Parent = vip })
	billboard(vchest, "👑 VIP CHEST", C.Gold, Vector2.new(200, 50), 5)
	prompt(vchest, "Open", "VIP Chest", "VIPChest")
	sparkles(vchest, C.Gold, 15)

	------------------------------------------------------------------
	-- MERCHANT, TREASURE CHEST, CODES, PASS PEDESTALS (east side)
	------------------------------------------------------------------
	local east = Instance.new("Model")
	east.Name = "Shops"
	east.Parent = lobby
	local shopCounter = part({ Size = Vector3.new(6, 4, 26), Position = Vector3.new(H - 14, 2, -30), Color = C.Wood, Material = Enum.Material.WoodPlanks, Parent = east })
	part({ Size = Vector3.new(7, 0.5, 27), Position = Vector3.new(H - 14, 4.25, -30), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = east })
	for _, z in { -43, -17 } do
		part({ Size = Vector3.new(1.2, 16, 1.2), Position = Vector3.new(H - 17.5, 8, z), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = east })
	end
	-- striped cloth awning
	for i = 0, 5 do
		local strip = part({ Size = Vector3.new(14, 0.4, 28 / 6), Position = Vector3.new(H - 12, 16, -43 + 28 / 12 + i * 28 / 6), Color = i % 2 == 0 and C.Crimson or C.Parchment, Material = Enum.Material.Fabric, Parent = east })
		strip.Orientation = Vector3.new(0, 0, -12)
	end
	board(east, CFrame.lookAt(Vector3.new(H - 18.5, 20, -30), Vector3.new(0, 20, -30)), 22, 5, "🛒 MERCHANT 🛒", C.Gold)
	-- potions on the counter
	for i, col in { Color3.fromRGB(255, 60, 60), Color3.fromRGB(80, 160, 255), Color3.fromRGB(100, 255, 120), Color3.fromRGB(220, 120, 255) } do
		local potion = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.4, 1.4, 1.4), Position = Vector3.new(H - 15, 5.2, -38 + i * 3.5), Color = col, Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false, Parent = east })
		local glow = Instance.new("PointLight")
		glow.Color = col
		glow.Range = 5
		glow.Brightness = 1
		glow.Parent = potion
	end
	barrel(east, Vector3.new(H - 7, 0, -45))
	barrel(east, Vector3.new(H - 4, 0, -41))
	crate(east, Vector3.new(H - 6, 0, -16))
	crate(east, Vector3.new(H - 6, 3.5, -16), 2.5)
	prompt(shopCounter, "Open Shop", "Merchant", "Shop")

	-- treasure chest (daily reward)
	local daily = part({ Name = "DailyChest", Size = Vector3.new(7, 4, 5), Position = Vector3.new(H - 14, 2, 10), Color = C.Wood, Material = Enum.Material.WoodPlanks, Parent = east })
	part({ Size = Vector3.new(7.3, 2, 5.3), Position = Vector3.new(H - 14, 5, 10), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = east })
	for _, x in { -2.5, 2.5 } do
		part({ Size = Vector3.new(0.6, 6.2, 5.5), Position = Vector3.new(H - 14 + x, 3.1, 10), Color = C.Gold, Material = Enum.Material.Metal, Parent = east })
	end
	part({ Size = Vector3.new(1.2, 1.4, 0.4), Position = Vector3.new(H - 14, 4, 7.4), Color = C.Gold, Material = Enum.Material.Metal, Parent = east })
	billboard(daily, "🎁 DAILY TREASURE 🎁", Color3.fromRGB(255, 225, 140), Vector2.new(260, 60), 6)
	prompt(daily, "Claim", "Daily Treasure", "Daily")
	sparkles(daily, C.Gold, 20)

	-- codes: carved stone tablet on the wall
	local tabletCF = CFrame.lookAt(Vector3.new(H, 9, 40), Vector3.new(0, 9, 40))
	part({ Size = Vector3.new(18, 13, 1.2), CFrame = tabletCF * CFrame.new(0, 0, -0.6), Color = C.StoneLight, Material = Enum.Material.Slate, Parent = east })
	local tabletFace = part({ Size = Vector3.new(16, 11, 0.3), CFrame = tabletCF * CFrame.new(0, 0, -1.3), Color = C.Stone, Material = Enum.Material.Slate, Parent = east })
	sign(tabletFace, "🎟️ SECRET CODES 🎟️\nWhisper a code for gold!", Color3.fromRGB(255, 230, 160))
	local codesPad = part({ Size = Vector3.new(8, 0.6, 16), Position = Vector3.new(H - 6, 0.3, 40), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = east })
	prompt(codesPad, "Enter Code", "Codes", "Codes")

	-- game pass pedestals with glowing crystals
	for i, pass in Config.GamePasses do
		local z = 20 + (i - 1) * 11
		local pedPos = Vector3.new(H - 32, 2, z)
		local ped = column(east, pedPos, 4, 5, C.StoneLight, Enum.Material.Marble)
		column(east, Vector3.new(H - 32, 4.2, z), 0.4, 5.6, C.Gold, Enum.Material.Metal)
		local hue = Color3.fromHSV(i / #Config.GamePasses, 0.65, 1)
		local crystal = part({ Size = Vector3.new(2.2, 2.2, 2.2), Position = pedPos + Vector3.new(0, 4.6, 0), Orientation = Vector3.new(45, 0, 45), Color = hue, Material = Enum.Material.Glass, Transparency = 0.1, CanCollide = false, Parent = east })
		local light = Instance.new("PointLight")
		light.Color = hue
		light.Range = 10
		light.Brightness = 1.5
		light.Parent = crystal
		spin(crystal, 1)
		billboard(crystal, pass.emoji .. " " .. pass.name .. "\n R$ " .. pass.price, Color3.fromRGB(255, 240, 200), Vector2.new(200, 70), 3)
		local pp = prompt(ped, "Buy", pass.name, "BuyPass")
		pp:SetAttribute("Key", pass.key)
	end

	------------------------------------------------------------------
	-- HALL OF ESCAPERS leaderboard + sealed exit (south wall)
	------------------------------------------------------------------
	local lbCF = CFrame.lookAt(Vector3.new(-60, 22, H), Vector3.new(-60, 22, 0))
	part({ Size = Vector3.new(38, 42, 1), CFrame = lbCF * CFrame.new(0, 0, -0.5), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = lobby })
	local boardPart = part({ Size = Vector3.new(34, 38, 0.4), CFrame = lbCF * CFrame.new(0, 0, -1.2), Color = C.Parchment, Material = Enum.Material.SmoothPlastic, Parent = lobby })
	local boardGui = Instance.new("SurfaceGui")
	boardGui.Face = Enum.NormalId.Front
	boardGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	boardGui.PixelsPerStud = 20
	boardGui.LightInfluence = 0.4
	boardGui.Parent = boardPart
	local frame = Instance.new("Frame")
	frame.Name = "Board"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = C.Parchment
	frame.Parent = boardGui
	local header = Instance.new("TextLabel")
	header.Size = UDim2.fromScale(1, 0.12)
	header.BackgroundColor3 = C.Crimson
	header.Font = SIGN_FONT
	header.TextScaled = true
	header.Text = "🏆 HALL OF ESCAPERS 🏆"
	header.TextColor3 = C.Gold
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
	for _, x in { -82, -38 } do
		torch(lobby, CFrame.lookAt(Vector3.new(x, 14, H), Vector3.new(x, 14, 0)))
	end

	-- the sealed exit - the whole reason you're climbing!
	local exitCF = CFrame.lookAt(Vector3.new(30, 0, H), Vector3.new(30, 0, 0))
	for _, x in { -7.6, 7.6 } do
		part({ Size = Vector3.new(15, 28, 1.5), CFrame = exitCF * CFrame.new(x, 14, -0.75), Color = C.WoodDark, Material = Enum.Material.WoodPlanks, Parent = lobby })
		for _, y in { 5, 14, 23 } do
			part({ Size = Vector3.new(14, 1, 0.4), CFrame = exitCF * CFrame.new(x, y, -1.6), Color = C.Iron, Material = Enum.Material.Metal, Parent = lobby })
		end
	end
	part({ Size = Vector3.new(36, 4, 3), CFrame = exitCF * CFrame.new(0, 30, -1.5), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = lobby })
	for i = 1, 3 do
		local plank = part({ Size = Vector3.new(34, 2.2, 0.8), Color = C.Wood, Material = Enum.Material.WoodPlanks, Parent = lobby })
		plank.CFrame = exitCF * CFrame.new(0, 4 + i * 6, -2.2) * CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 14 or -14))
	end
	chain(lobby, (exitCF * CFrame.new(-14, 24, -2.8)).Position, (exitCF * CFrame.new(14, 6, -2.8)).Position)
	chain(lobby, (exitCF * CFrame.new(14, 24, -2.8)).Position, (exitCF * CFrame.new(-14, 6, -2.8)).Position)
	local padlock = part({ Size = Vector3.new(3.5, 4, 1.4), CFrame = exitCF * CFrame.new(0, 15, -3.4), Color = C.Iron, Material = Enum.Material.CorrodedMetal, Parent = lobby })
	billboard(padlock, "🔒", Color3.new(1, 1, 1), Vector2.new(70, 70), 0)
	board(lobby, exitCF * CFrame.new(0, 35, 0), 34, 5, "⛔ THE EXIT IS SEALED ⛔", Color3.fromRGB(255, 120, 100))
	board(lobby, exitCF * CFrame.new(0, 43, 0), 44, 5, "📻 Climb to the ROOF and radio for help! 📻", C.Ink, true)

	------------------------------------------------------------------
	-- decorations: prison cells, columns, barrels, cobwebs
	------------------------------------------------------------------
	for _, cz in { 62, 88 } do
		local x0 = -H
		local x1 = -H + 16
		part({ Size = Vector3.new(16, 18, 1.5), Position = Vector3.new((x0 + x1) / 2, 9, cz - 11.5), Color = C.StoneDark, Material = Enum.Material.Brick, Parent = lobby })
		bars(lobby, Vector3.new(x1, 0, cz - 11), Vector3.new(x1, 0, cz + 11), 0, 18, 1.6)
		part({ Size = Vector3.new(1, 18, 23), Position = Vector3.new(x1, 9, cz), Transparency = 1, Parent = lobby }) -- collider
		part({ Size = Vector3.new(17, 2, 24), Position = Vector3.new((x0 + x1) / 2, 19, cz), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = lobby })
		part({ Size = Vector3.new(6, 1, 8), Position = Vector3.new(x0 + 5, 0.5, cz + 4), Color = Color3.fromRGB(200, 170, 80), Material = Enum.Material.Grass, Parent = lobby })
		column(lobby, Vector3.new(x0 + 11, 1, cz - 6), 2, 2, C.WoodDark, Enum.Material.Wood)
		chain(lobby, Vector3.new(x0 + 0.5, 12, cz - 3), Vector3.new(x0 + 2, 6, cz - 2))
		chain(lobby, Vector3.new(x0 + 0.5, 12, cz + 3), Vector3.new(x0 + 2, 6, cz + 2))
	end
	board(lobby, CFrame.lookAt(Vector3.new(-H + 16.5, 21.5, 75), Vector3.new(0, 21.5, 75)), 20, 3.5, "THE OLD CELLS", C.Parchment)

	for _, pos in { Vector3.new(-70, 0, -70), Vector3.new(70, 0, -70), Vector3.new(-70, 0, 80), Vector3.new(70, 0, 80) } do
		part({ Size = Vector3.new(7, height, 7), Position = pos + Vector3.new(0, height / 2, 0), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = lobby })
		part({ Size = Vector3.new(9, 2, 9), Position = pos + Vector3.new(0, 1, 0), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = lobby })
		part({ Size = Vector3.new(9, 2, 9), Position = pos + Vector3.new(0, height - 3, 0), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = lobby })
		local inward = Vector3.new(-math.sign(pos.X), 0, 0)
		torch(lobby, CFrame.lookAt(pos + inward * 3.5 + Vector3.new(0, 12, 0), pos + inward * 10 + Vector3.new(0, 12, 0)))
	end
	for _, pos in { Vector3.new(-100, 0, -40), Vector3.new(-96, 0, -44), Vector3.new(100, 0, 100), Vector3.new(-30, 0, 104) } do
		barrel(lobby, pos)
	end
	crate(lobby, Vector3.new(-104, 0, 104), 4)
	crate(lobby, Vector3.new(-99, 0, 104))
	crate(lobby, Vector3.new(-103, 4, 103), 3)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			cobweb(lobby, CFrame.new(sx * (H - 3), height - 3, sz * (H - 3)) * CFrame.Angles(0, math.rad(sx * sz > 0 and 45 or -45), 0) * CFrame.Angles(0, math.rad(90), math.rad(180)))
		end
	end
end

----------------------------------------------------------------------
-- TOWER FLOORS (dungeon chambers)
----------------------------------------------------------------------
local ARENA_FLOOR_COLOR = Color3.fromRGB(92, 86, 80)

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
	local arenaCZ = (-hz + zSplit) / 2
	local arenaDepth = hz + zSplit

	-- arena floor (separate so disasters can restyle it; Kit restores these attributes)
	local arenaFloor = part({
		Name = "ArenaFloor",
		Size = Vector3.new(hx * 2, 2, arenaDepth),
		Position = Vector3.new(0, y - 1, arenaCZ),
		Color = ARENA_FLOOR_COLOR,
		Material = Enum.Material.Slate,
		Parent = model,
	})
	arenaFloor:SetAttribute("BaseColor", ARENA_FLOOR_COLOR)
	arenaFloor:SetAttribute("BaseMaterial", "Slate")
	-- airlock (holding cell) floor: old wooden boards
	part({ Size = Vector3.new(hx * 2, 2, Config.AirlockDepth), Position = Vector3.new(0, y - 1, hz - Config.AirlockDepth / 2), Color = C.Wood, Material = Enum.Material.WoodPlanks, Parent = model })
	-- ceiling + beams + chandeliers
	part({ Size = Vector3.new(hx * 2 + 4, 2, hz * 2 + 4), Position = Vector3.new(0, y + H + 1, 0), Color = C.StoneDark, Material = Enum.Material.Slate, Parent = model })
	for z = -hz + 12, hz - 8, 24 do
		part({ Size = Vector3.new(hx * 2, 2.5, 2.5), Position = Vector3.new(0, y + H - 1.25, z), Color = C.WoodDark, Material = Enum.Material.Wood, CanQuery = false, Parent = model })
	end
	for _, x in { -30, 30 } do
		for _, z in { arenaCZ - 22, arenaCZ + 22 } do
			chandelier(model, Vector3.new(x, y + H - 10, z), y + H)
		end
	end

	-- walls
	local function wall(pos: Vector3, size: Vector3)
		part({ Size = size, Position = pos, Color = C.StoneDark, Material = Enum.Material.Brick, Parent = model })
	end
	wall(Vector3.new(0, y + H / 2, -hz - 1), Vector3.new(hx * 2 + 4, H, 2))
	wall(Vector3.new(0, y + H / 2, hz + 1), Vector3.new(hx * 2 + 4, H, 2))
	wall(Vector3.new(-hx - 1, y + H / 2, 0), Vector3.new(2, H, hz * 2 + 4))
	wall(Vector3.new(hx + 1, y + H / 2, 0), Vector3.new(2, H, hz * 2 + 4))
	-- pillars + torches around the arena
	for _, x in { -40, 0, 40 } do
		wallPillar(model, CFrame.lookAt(Vector3.new(x, y, -hz), Vector3.new(x, y, 0)), H, true)
	end
	for _, side in { -1, 1 } do
		for _, z in { arenaCZ - 25, arenaCZ + 25 } do
			wallPillar(model, CFrame.lookAt(Vector3.new(side * hx, y, z), Vector3.new(0, y, z)), H, true)
		end
	end
	-- theme banners on the far wall + floor plaque
	for _, x in { -20, 20 } do
		banner(model, CFrame.lookAt(Vector3.new(x, y + 24, -hz), Vector3.new(x, y + 24, 0)), 8, 14, theme, disaster and disaster.emoji or "")
	end
	board(model, CFrame.lookAt(Vector3.new(0, y + 31, -hz), Vector3.new(0, y + 31, 0)), 26, 6, "FLOOR " .. f .. " / " .. Config.FloorCount, C.Gold)

	-- iron bars between the holding cell and the arena (+ invisible collider)
	part({ Name = "AirlockGlass", Size = Vector3.new(hx * 2, H, 1), Position = Vector3.new(0, y + H / 2, zSplit), Transparency = 1, Parent = model })
	bars(model, Vector3.new(-hx, 0, zSplit), Vector3.new(hx, 0, zSplit), y, 18, 3)
	part({ Size = Vector3.new(hx * 2, H - 18, 2), Position = Vector3.new(0, y + 18 + (H - 18) / 2, zSplit), Color = C.StoneDark, Material = Enum.Material.Brick, Parent = model })
	part({ Size = Vector3.new(hx * 2, 1.5, 2.6), Position = Vector3.new(0, y + 18.4, zSplit), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = model })

	-- holding cell: banner, status plaque, torches, lobby trapdoor, skip pedestal
	local backCF = function(x: number, yy: number): CFrame
		return CFrame.lookAt(Vector3.new(x, y + yy, hz), Vector3.new(x, y + yy, 0))
	end
	banner(model, backCF(0, 25), 44, 9, theme, string.format("FLOOR %d  %s", f, disaster and (disaster.emoji .. " " .. disaster.name) or ""))
	local statusLabel = board(model, backCF(0, 13), 36, 5, "Waiting for survivors...", C.Ink, true)
	for _, x in { -30, 30 } do
		torch(model, backCF(x, 11))
	end
	local hatch = part({ Name = "LobbyPad", Size = Vector3.new(8, 0.5, 8), Position = Vector3.new(hx - 8, y + 0.25, hz - Config.AirlockDepth / 2), Color = C.WoodDark, Material = Enum.Material.WoodPlanks, Parent = model })
	part({ Size = Vector3.new(8.6, 0.4, 0.6), Position = hatch.Position + Vector3.new(0, 0.1, -2), Color = C.Iron, Material = Enum.Material.Metal, CanCollide = false, Parent = model })
	part({ Size = Vector3.new(8.6, 0.4, 0.6), Position = hatch.Position + Vector3.new(0, 0.1, 2), Color = C.Iron, Material = Enum.Material.Metal, CanCollide = false, Parent = model })
	billboard(hatch, "🏠 BACK TO LOBBY", Color3.fromRGB(255, 220, 170), Vector2.new(170, 50), 3)
	CollectionService:AddTag(hatch, "LobbyPad")
	local skipPos = Vector3.new(-hx + 8, y + 2, hz - Config.AirlockDepth / 2)
	local skipPed = column(model, skipPos, 4, 4, C.StoneLight, Enum.Material.Marble)
	local scroll = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(3, 1.2, 1.2), Position = skipPos + Vector3.new(0, 2.6, 0), Color = C.Parchment, CanCollide = false, Parent = model })
	sparkles(scroll, C.Gold, 8)
	billboard(skipPed, "⏭️ SKIP FLOOR", Color3.fromRGB(255, 225, 140), Vector2.new(170, 50), 4)
	prompt(skipPed, "Skip Floor", "Magic Scroll", "SkipFloor")
	barrel(model, Vector3.new(-hx + 16, y, hz - 4))
	crate(model, Vector3.new(hx - 18, y, hz - 4))

	-- arena props: stone platforms with ramps + round dais (disasters may hide these)
	local props = Instance.new("Folder")
	props.Name = "Props"
	props.Parent = model
	local platH = 8
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			local px = cx * (hx - 12)
			local pz = arenaCZ + cz * (arenaDepth / 2 - 12)
			part({ Name = "Platform", Size = Vector3.new(16, platH, 16), Position = Vector3.new(px, y + platH / 2, pz), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = props })
			part({ Size = Vector3.new(16.4, 0.4, 16.4), Position = Vector3.new(px, y + platH + 0.2, pz), Color = C.Wood, Material = Enum.Material.WoodPlanks, CanCollide = false, Parent = props })
			local ramp = wedge({ Size = Vector3.new(10, platH, 14), Color = C.Stone, Material = Enum.Material.Slate, Parent = props })
			ramp.CFrame = CFrame.new(px - cx * 13, y + platH / 2, pz) * CFrame.Angles(0, math.rad(cx > 0 and 90 or -90), 0)
		end
	end
	column(props, Vector3.new(0, y + 1.5, arenaCZ), 3, 20, C.StoneLight, Enum.Material.Marble).Name = "Stage"
	column(props, Vector3.new(0, y + 3.05, arenaCZ), 0.1, 14, theme, Enum.Material.Fabric, { CanCollide = false })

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

----------------------------------------------------------------------
-- ROOF (castle battlements)
----------------------------------------------------------------------
local function buildRoof(parent: Instance)
	local y = Config.FloorY(Config.FloorCount + 1)
	local hx, hz = Config.FloorHalfX, Config.FloorHalfZ
	local roof = Instance.new("Model")
	roof.Name = "Roof"
	roof.Parent = parent
	part({ Size = Vector3.new(hx * 2 + 4, 2, hz * 2 + 4), Position = Vector3.new(0, y - 1, 0), Color = C.Stone, Material = Enum.Material.Slate, Parent = roof })
	-- parapet with merlons
	for _, s in { -1, 1 } do
		part({ Size = Vector3.new(hx * 2 + 4, 4, 2), Position = Vector3.new(0, y + 2, s * (hz + 1)), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = roof })
		part({ Size = Vector3.new(2, 4, hz * 2 + 4), Position = Vector3.new(s * (hx + 1), y + 2, 0), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = roof })
		for t = -hx, hx, 8 do
			part({ Size = Vector3.new(4, 3, 2.4), Position = Vector3.new(t, y + 5.5, s * (hz + 1)), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = roof })
			part({ Size = Vector3.new(2.4, 3, 4), Position = Vector3.new(s * (hx + 1), y + 5.5, t), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = roof })
		end
	end
	-- invisible tall walls so nobody falls off
	for _, s in { -1, 1 } do
		part({ Size = Vector3.new(hx * 2 + 4, 60, 1), Position = Vector3.new(0, y + 30, s * (hz + 2.5)), Transparency = 1, Parent = roof })
		part({ Size = Vector3.new(1, 60, hz * 2 + 4), Position = Vector3.new(s * (hx + 2.5), y + 30, 0), Transparency = 1, Parent = roof })
	end
	-- corner turrets with flags
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local base = Vector3.new(sx * (hx - 2), y, sz * (hz - 2))
			column(roof, base + Vector3.new(0, 7, 0), 14, 12, C.StoneLight, Enum.Material.Cobblestone)
			for i = 1, 6 do
				local a = i / 6 * math.pi * 2
				part({ Size = Vector3.new(3, 3, 3), Position = base + Vector3.new(math.cos(a) * 5, 15.5, math.sin(a) * 5), Color = C.StoneLight, Material = Enum.Material.Cobblestone, Parent = roof })
			end
			part({ Size = Vector3.new(0.5, 14, 0.5), Position = base + Vector3.new(0, 21, 0), Color = C.WoodDark, Material = Enum.Material.Wood, Parent = roof })
			part({ Size = Vector3.new(0.2, 4, 7), Position = base + Vector3.new(0, 25.5, 3.5), Color = C.Crimson, Material = Enum.Material.Fabric, Parent = roof })
			brazier(roof, base + Vector3.new(-sx * 10, 0, -sz * 10), 0.9)
		end
	end
	-- helipad: lighter stone circle with a painted H
	column(roof, Vector3.new(0, y + 0.15, -15), 0.3, 44, C.StoneLight, Enum.Material.Slate)
	column(roof, Vector3.new(0, y + 0.32, -15), 0.05, 42, C.Gold, Enum.Material.SmoothPlastic, { Transparency = 0.6, CanCollide = false })
	local hLetter = part({ Size = Vector3.new(24, 0.1, 24), Position = Vector3.new(0, y + 0.4, -15), Transparency = 1, CanCollide = false, Parent = roof })
	sign(hLetter, "H", C.Gold, nil, Enum.Font.GothamBlack, Enum.NormalId.Top)
	-- signal beacon tower (iron mast with a fire basket + red lamp)
	local mast = part({ Size = Vector3.new(1.6, 36, 1.6), Position = Vector3.new(30, y + 18, 35), Color = C.Iron, Material = Enum.Material.CorrodedMetal, Parent = roof })
	brazier(roof, mast.Position + Vector3.new(0, 17, 0), 0.7)
	local beacon = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), Position = mast.Position + Vector3.new(0, 25, 0), Color = Color3.fromRGB(255, 40, 30), Material = Enum.Material.Neon, Parent = roof })
	CollectionService:AddTag(beacon, "Blinker")
	-- old radio on a wooden desk
	part({ Size = Vector3.new(10, 4, 5), Position = Vector3.new(0, y + 2, 32), Color = C.Wood, Material = Enum.Material.WoodPlanks, Parent = roof })
	local radio = part({ Name = "Radio", Size = Vector3.new(6, 4, 3), Position = Vector3.new(0, y + 6, 32), Color = Color3.fromRGB(70, 90, 60), Material = Enum.Material.CorrodedMetal, Parent = roof })
	part({ Size = Vector3.new(0.3, 6, 0.3), Position = radio.Position + Vector3.new(2, 5, 0), Color = Color3.fromRGB(190, 190, 190), Material = Enum.Material.Metal, Parent = roof })
	local dial = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1, 1, 1), Position = radio.Position + Vector3.new(-1.5, 0.5, -1.5), Color = Color3.fromRGB(120, 255, 120), Material = Enum.Material.Neon, Parent = roof })
	CollectionService:AddTag(dial, "Blinker")
	billboard(radio, "📻 RADIO FOR HELP! 📻", Color3.fromRGB(150, 255, 150), Vector2.new(320, 70), 6)
	sparkles(radio, Color3.fromRGB(150, 255, 150), 20)
	prompt(radio, "RADIO FOR HELP!", "Emergency Radio", "Radio", 1)
	board(roof, CFrame.lookAt(Vector3.new(0, y + 12, hz + 2), Vector3.new(0, y + 12, 0)), 46, 7, "🎉 YOU MADE IT TO THE ROOF! 🎉", C.Gold)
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
