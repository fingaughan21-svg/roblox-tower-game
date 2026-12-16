-- Visual + physics effects on the client: weather, shakes, knockback, forces,
-- spinning/rainbow decorations, VIP door, proximity prompts, chat tags, helicopter.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config)
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local Effects = {}

----------------------------------------------------------------------
-- helpers
----------------------------------------------------------------------
local function character(): (Model?, Humanoid?, BasePart?)
	local char = player.Character
	if not char then
		return nil, nil, nil
	end
	return char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function assemblyMass(root: BasePart): number
	return root.AssemblyMass
end

----------------------------------------------------------------------
-- WEATHER
----------------------------------------------------------------------
local weatherPart = Instance.new("Part")
weatherPart.Name = "LocalWeather"
weatherPart.Anchored = true
weatherPart.CanCollide = false
weatherPart.CanQuery = false
weatherPart.CanTouch = false
weatherPart.Transparency = 1
weatherPart.Size = Vector3.new(90, 1, 90)
weatherPart.Parent = workspace
local emitter = Instance.new("ParticleEmitter")
emitter.Enabled = false
emitter.EmissionDirection = Enum.NormalId.Bottom
emitter.Parent = weatherPart

local weatherCC = Instance.new("ColorCorrectionEffect")
weatherCC.Name = "WeatherCC"
weatherCC.Parent = Lighting

local weatherToken = 0

local WEATHER = {
	Rain = { color = Color3.fromRGB(150, 200, 255), size = 0.25, speed = 80, rate = 400, tint = Color3.fromRGB(200, 220, 255), bright = -0.05 },
	Snow = { color = Color3.new(1, 1, 1), size = 0.6, speed = 15, rate = 300, tint = Color3.fromRGB(210, 235, 255), bright = 0.05, spread = 30 },
	Acid = { color = Color3.fromRGB(120, 255, 60), size = 0.3, speed = 70, rate = 450, tint = Color3.fromRGB(190, 255, 170), bright = -0.05 },
	Sand = { color = Color3.fromRGB(230, 190, 120), size = 0.8, speed = 40, rate = 500, tint = Color3.fromRGB(255, 220, 160), bright = 0, spread = 70 },
	Storm = { color = Color3.fromRGB(170, 190, 230), size = 0.25, speed = 90, rate = 500, tint = Color3.fromRGB(150, 150, 200), bright = -0.2 },
	Dark = { tint = Color3.fromRGB(170, 140, 200), bright = -0.15 },
	Space = { color = Color3.fromRGB(220, 180, 255), size = 0.3, speed = 4, rate = 120, tint = Color3.fromRGB(170, 130, 255), bright = -0.2, spread = 180 },
	Disco = { tint = Color3.new(1, 1, 1), bright = 0, disco = true },
	Mega = { color = Color3.fromRGB(255, 120, 60), size = 0.4, speed = 30, rate = 200, tint = Color3.fromRGB(255, 160, 160), bright = -0.1, pulse = true },
}

local function setWeather(kind: string)
	weatherToken += 1
	local token = weatherToken
	local w = WEATHER[kind]
	if not w then
		emitter.Enabled = false
		UI.Tween(weatherCC, 1, { TintColor = Color3.new(1, 1, 1), Brightness = 0 })
		return
	end
	if w.color then
		emitter.Color = ColorSequence.new(w.color)
		emitter.Size = NumberSequence.new(w.size)
		emitter.Speed = NumberRange.new(w.speed)
		emitter.Rate = w.rate
		emitter.Lifetime = NumberRange.new(1.5, 2.5)
		emitter.SpreadAngle = Vector2.new(w.spread or 5, w.spread or 5)
		emitter.LightEmission = 0.5
		emitter.Enabled = true
	else
		emitter.Enabled = false
	end
	UI.Tween(weatherCC, 1, { TintColor = w.tint, Brightness = w.bright })
	if kind == "Storm" then
		task.spawn(function()
			while token == weatherToken do
				task.wait(math.random(15, 40) / 10)
				if token ~= weatherToken then
					break
				end
				weatherCC.Brightness = 0.5
				UI.Tween(weatherCC, 0.25, { Brightness = w.bright })
			end
		end)
	end
	if w.disco or w.pulse then
		task.spawn(function()
			local h = 0
			while token == weatherToken do
				h = (h + 0.08) % 1
				local tint = w.disco and Color3.fromHSV(h, 0.35, 1) or (math.floor(os.clock() * 2) % 2 == 0 and Color3.fromRGB(255, 140, 140) or Color3.fromRGB(255, 200, 160))
				UI.Tween(weatherCC, 0.4, { TintColor = tint })
				task.wait(0.4)
			end
		end)
	end
end

----------------------------------------------------------------------
-- FORCES (wind, tornado pull, black hole)
----------------------------------------------------------------------
local forceSpec: any = nil
local vectorForce: VectorForce? = nil

local function clearForce()
	forceSpec = nil
	if vectorForce then
		vectorForce:Destroy()
		vectorForce = nil
	end
end

local function ensureForce(root: BasePart): VectorForce?
	if vectorForce and vectorForce.Parent == root then
		return vectorForce
	end
	local att = root:FindFirstChild("RootAttachment") :: Attachment?
	if not att then
		return nil
	end
	local vf = Instance.new("VectorForce")
	vf.Name = "DisasterForce"
	vf.Attachment0 = att
	vf.RelativeTo = Enum.ActuatorRelativeTo.World
	vf.ApplyAtCenterOfMass = true
	vf.Parent = root
	vectorForce = vf
	return vf
end

RunService.Heartbeat:Connect(function()
	local _, hum, root = character()
	if not forceSpec or not root or not hum or hum.Health <= 0 then
		if vectorForce then
			vectorForce.Force = Vector3.zero
		end
		return
	end
	local vf = ensureForce(root)
	if not vf then
		return
	end
	local mass = assemblyMass(root)
	if forceSpec.mode == "wind" then
		vf.Force = forceSpec.dir * forceSpec.strength * mass
	else
		local target: Vector3? = forceSpec.point
		if forceSpec.part then
			if not forceSpec.part.Parent then
				vf.Force = Vector3.zero
				return
			end
			target = forceSpec.part.Position
		end
		if not target then
			return
		end
		local delta = Vector3.new(target.X - root.Position.X, 0, target.Z - root.Position.Z)
		local dist = delta.Magnitude
		if dist < 0.5 or dist > (forceSpec.radius or 100) then
			vf.Force = Vector3.zero
			return
		end
		local falloff = 1 - 0.6 * (dist / (forceSpec.radius or 100))
		vf.Force = delta.Unit * forceSpec.strength * falloff * mass
	end
end)

----------------------------------------------------------------------
-- SCREEN FX
----------------------------------------------------------------------
local gui: ScreenGui
local shakeUntil = 0
local shakeIntensity = 0

local function shake(intensity: number, time: number)
	shakeIntensity = math.max(shakeIntensity, intensity)
	shakeUntil = math.max(shakeUntil, os.clock() + time)
end

RunService.RenderStepped:Connect(function()
	local _, hum = character()
	if not hum then
		return
	end
	if os.clock() < shakeUntil then
		local i = shakeIntensity
		hum.CameraOffset = Vector3.new((math.random() - 0.5) * i, (math.random() - 0.5) * i, (math.random() - 0.5) * i)
	elseif hum.CameraOffset ~= Vector3.zero then
		hum.CameraOffset = Vector3.zero
		shakeIntensity = 0
	end
	-- keep the weather emitter above the camera
	weatherPart.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 25, 0))
end)

local function screenFlash(color: Color3, from: number, time: number)
	local f = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, BackgroundTransparency = from, BorderSizePixel = 0, ZIndex = 30, Parent = gui })
	UI.Tween(f, time, { BackgroundTransparency = 1 })
	task.delay(time, function()
		f:Destroy()
	end)
end

local function splat()
	for _ = 1, math.random(2, 4) do
		local s = UI.Label({
			Size = UDim2.fromOffset(math.random(120, 220), math.random(120, 220)),
			Position = UDim2.fromScale(math.random(15, 85) / 100, math.random(20, 80) / 100),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Text = "💩",
			Rotation = math.random(-30, 30),
			ZIndex = 25,
			Parent = gui,
		})
		task.delay(1.2, function()
			UI.Tween(s, 0.8, { TextTransparency = 1, Position = s.Position + UDim2.fromScale(0, 0.08) })
			task.wait(0.8)
			s:Destroy()
		end)
	end
end

local function clearAll()
	setWeather("")
	clearForce()
	shakeUntil = 0
end

----------------------------------------------------------------------
-- HELICOPTER RESCUE (local cinematic on the roof)
----------------------------------------------------------------------
local function helicopter()
	local y = Config.FloorY(Config.FloorCount + 1)
	local model = Instance.new("Model")
	model.Name = "RescueHeli"
	local function p(size: Vector3, color: Color3, offset: CFrame, shape: Enum.PartType?): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Shape = shape or Enum.PartType.Block
		part:SetAttribute("Offset", offset)
		part.Parent = model
		return part
	end
	local body = p(Vector3.new(10, 8, 16), Color3.fromRGB(255, 60, 60), CFrame.new(), Enum.PartType.Ball)
	p(Vector3.new(2, 2, 16), Color3.fromRGB(255, 60, 60), CFrame.new(0, 1, 14))
	p(Vector3.new(6, 4, 6), Color3.fromRGB(150, 220, 255), CFrame.new(0, 1, -6), Enum.PartType.Ball)
	p(Vector3.new(0.6, 5, 1), Color3.new(1, 1, 1), CFrame.new(1.3, 2, 22))
	p(Vector3.new(1, 3, 1), Color3.fromRGB(60, 60, 60), CFrame.new(0, 5, 0))
	local rotor = p(Vector3.new(34, 0.4, 2), Color3.fromRGB(40, 40, 40), CFrame.new(0, 6.6, 0))
	local rotor2 = p(Vector3.new(2, 0.4, 34), Color3.fromRGB(40, 40, 40), CFrame.new(0, 6.6, 0))
	for _, x in { -3, 3 } do
		p(Vector3.new(0.6, 0.6, 14), Color3.fromRGB(60, 60, 60), CFrame.new(x, -5, 0))
	end
	model.PrimaryPart = body
	model.Parent = workspace
	local startCF = CFrame.new(220, y + 80, -260)
	local endCF = CFrame.new(0, y + 6, -15) * CFrame.Angles(0, math.rad(180), 0)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = math.min((os.clock() - t0) / 4, 1)
		local eased = 1 - (1 - t) ^ 3
		local cf = startCF:Lerp(endCF, eased)
		local spin = os.clock() * 25
		for _, part in model:GetChildren() do
			local off = part:GetAttribute("Offset") :: CFrame?
			if off then
				local extra = if part == rotor or part == rotor2 then CFrame.Angles(0, spin, 0) else CFrame.identity
				local bp = part :: BasePart
				bp.CFrame = cf * off * extra
			end
		end
	end)
	task.delay(8, function()
		conn:Disconnect()
		model:Destroy()
	end)
end

----------------------------------------------------------------------
function Effects.Init(screen: ScreenGui, shop: any)
	gui = screen

	Net.On("Fx", function(p)
		local name, data = p.name, p.data
		if name == "Weather" then
			setWeather(data.kind)
		elseif name == "Shake" then
			shake(data.intensity or 0.5, data.time or 0.3)
		elseif name == "Quake" then
			shake(0.6, data.time or 10)
		elseif name == "Force" then
			forceSpec = data
		elseif name == "Splat" then
			splat()
		elseif name == "Flash" then
			screenFlash(Color3.new(1, 1, 1), 0.2, 0.3)
		elseif name == "Portal" then
			screenFlash(Color3.fromRGB(0, 255, 160), 0, 0.8)
		elseif name == "Clear" then
			clearAll()
		end
	end)
	Net.On("Knockback", function(v: Vector3)
		local _, hum, root = character()
		if hum and root and hum.Health > 0 then
			hum:ChangeState(Enum.HumanoidStateType.Freefall)
			root.AssemblyLinearVelocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) + v
		end
	end)
	Net.On("Hurt", function()
		screenFlash(Color3.fromRGB(255, 0, 0), 0.65, 0.35)
	end)
	Net.On("Died", clearAll)
	Net.On("Location", clearAll)
	Net.On("Escaped", function()
		helicopter()
	end)
	player.CharacterAdded:Connect(function()
		clearForce()
		shakeUntil = 0
	end)

	------------------------------------------------------------------
	-- decorations driven by tags (smooth because they run locally)
	------------------------------------------------------------------
	local spinners: { [BasePart]: boolean } = {}
	local function addSpinner(inst: Instance)
		if inst:IsA("BasePart") then
			spinners[inst] = true
		end
	end
	for _, inst in CollectionService:GetTagged("Spinner") do
		addSpinner(inst)
	end
	CollectionService:GetInstanceAddedSignal("Spinner"):Connect(addSpinner)
	CollectionService:GetInstanceRemovedSignal("Spinner"):Connect(function(inst)
		spinners[inst :: BasePart] = nil
	end)

	RunService.RenderStepped:Connect(function(dt)
		for part in spinners do
			if part.Parent then
				part.CFrame = part.CFrame * CFrame.Angles(0, (part:GetAttribute("Spin") or 1) * dt, 0)
			else
				spinners[part] = nil
			end
		end
		local t = os.clock()
		for _, ring in CollectionService:GetTagged("ColorCycle") do
			(ring :: BasePart).Color = Color3.fromHSV((t * 0.15 + ring.Position.Y / 60) % 1, 0.9, 1)
		end
		for _, g in CollectionService:GetTagged("RainbowGradient") do
			(g :: UIGradient).Offset = Vector2.new(math.sin(t * 1.5) * 0.3, 0)
		end
		for _, b in CollectionService:GetTagged("Blinker") do
			(b :: BasePart).Transparency = (math.floor(t * 2) % 2 == 0) and 0 or 0.8
		end
	end)

	------------------------------------------------------------------
	-- torches & braziers flicker (only lights near the camera, for speed)
	------------------------------------------------------------------
	task.spawn(function()
		while true do
			task.wait(0.09)
			local camPos = camera.CFrame.Position
			for _, light in CollectionService:GetTagged("TorchLight") do
				local l = light :: PointLight
				local holder = l.Parent
				if holder and holder:IsA("BasePart") and (holder.Position - camPos).Magnitude < 140 then
					local base = l:GetAttribute("Base") or 1.4
					l.Brightness = base * (0.82 + math.random() * 0.3)
				end
			end
		end
	end)

	------------------------------------------------------------------
	-- VIP gate: a solid golden portcullis for everyone; for VIPs it rises
	-- (locally) so they can walk into the Royal Vault.
	------------------------------------------------------------------
	local lastVipPrompt = 0
	local gateRaised = false
	local function setGate(raised: boolean)
		if raised == gateRaised then
			return
		end
		gateRaised = raised
		local offset = Vector3.new(0, raised and 13 or -13, 0)
		for _, tag in { "VIPDoor", "VIPGateBar" } do
			for _, p in CollectionService:GetTagged(tag) do
				local bp = p :: BasePart
				UI.Tween(bp, 1.4, { CFrame = bp.CFrame + offset }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			end
		end
	end
	local function setupDoor(door: BasePart)
		local function refresh()
			local vip = player:GetAttribute("VIP") == true
			door.CanCollide = not vip
			setGate(vip)
		end
		task.delay(1, refresh) -- wait for the gate bars to replicate
		player:GetAttributeChangedSignal("VIP"):Connect(refresh)
		door.Touched:Connect(function(hit)
			local char = player.Character
			if char and hit:IsDescendantOf(char) and not player:GetAttribute("VIP") and os.clock() - lastVipPrompt > 6 then
				lastVipPrompt = os.clock()
				Net.Emit("Notify", { text = "👑 VIP only! Get VIP to enter the lounge.", color = UI.Colors.Gold })
				Net.Request("Purchase", "VIP")
			end
		end)
	end
	for _, door in CollectionService:GetTagged("VIPDoor") do
		setupDoor(door :: BasePart)
	end
	CollectionService:GetInstanceAddedSignal("VIPDoor"):Connect(function(d)
		setupDoor(d :: BasePart)
	end)

	------------------------------------------------------------------
	-- proximity prompts in the world
	------------------------------------------------------------------
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		local action = prompt:GetAttribute("Action")
		if action == "Shop" then
			shop.OpenShop()
		elseif action == "Daily" then
			shop.OpenDaily()
		elseif action == "Codes" then
			shop.OpenCodes()
		elseif action == "VIPChest" then
			local r = Net.Request("ClaimVIPChest")
			if r.needPass then
				Net.Request("Purchase", r.needPass)
			elseif r.ok then
				Net.Emit("Celebrate", { text = "👑 VIP CHEST OPENED!" })
			end
		elseif action == "BuyPass" then
			Net.Request("Purchase", prompt:GetAttribute("Key"))
		elseif action == "SkipFloor" then
			Net.Request("Purchase", "SkipFloor")
		elseif action == "Radio" then
			Net.Request("Radio")
		end
	end)

	------------------------------------------------------------------
	-- [VIP] chat tag
	------------------------------------------------------------------
	pcall(function()
		TextChatService.OnIncomingMessage = function(message: TextChatMessage)
			local props = Instance.new("TextChatMessageProperties")
			local source = message.TextSource
			local plr = source and Players:GetPlayerByUserId(source.UserId)
			if plr and plr:GetAttribute("VIP") then
				props.PrefixText = "<font color='#FFD700'>[👑 VIP]</font> " .. message.PrefixText
			end
			return props
		end
	end)
end

return Effects
