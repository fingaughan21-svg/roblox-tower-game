-- Toolkit every disaster uses: spawning parts, hazards, warnings, explosions,
-- client effects and automatic clean-up when the disaster ends.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Remotes = require(script.Parent.Remotes)

local Kit = {}
Kit.__index = Kit

export type HazardOpts = {
	damage: number?, -- damage per hit
	cooldown: number?, -- seconds between hits on the same player
	knockback: number?, -- fling strength away from the hazard
	lift: number?, -- extra upward fling
	onHit: ((Player, Model) -> ())?,
}

type HazardEntry = { part: BasePart, opts: HazardOpts, last: { [Player]: number } }

export type Ctx = typeof(setmetatable(
	{} :: {
		floor: any,
		info: any,
		y: number,
		center: Vector3,
		size: Vector3,
		folder: Folder,
		active: boolean,
		startTime: number,
		duration: number,
		intensity: number,
		_hazards: { HazardEntry },
		_conns: { RBXScriptConnection },
		_getParticipants: () -> { Player },
		_onStop: { () -> () },
		_hiddenProps: { [BasePart]: { number } },
	},
	Kit
))

function Kit.new(floorRefs: any, info: any, duration: number, getParticipants: () -> { Player }): Ctx
	local folder = Instance.new("Folder")
	folder.Name = "Disaster_" .. info.id
	folder.Parent = floorRefs.hazards
	local self = setmetatable({
		floor = floorRefs,
		info = info,
		y = floorRefs.center.Y,
		center = floorRefs.center,
		size = floorRefs.size,
		folder = folder,
		active = true,
		startTime = os.clock(),
		duration = duration,
		intensity = 1,
		_hazards = {},
		_conns = {},
		_getParticipants = getParticipants,
		_onStop = {},
		_hiddenProps = {},
	}, Kit)

	-- hazard scanning loop (10x per second)
	local acc = 0
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	table.insert(
		self._conns,
		RunService.Heartbeat:Connect(function(dt)
			acc += dt
			if acc < 0.1 then
				return
			end
			acc = 0
			self:_scanHazards(overlap)
		end)
	)
	return self
end

-- 0..1 progress through the disaster
function Kit.Progress(self: Ctx): number
	return math.clamp((os.clock() - self.startTime) / self.duration, 0, 1)
end

function Kit.Participants(self: Ctx): { Player }
	return self._getParticipants()
end

function Kit.Characters(self: Ctx): { Model }
	local list = {}
	for _, plr in self:Participants() do
		local char = plr.Character
		if char then
			table.insert(list, char)
		end
	end
	return list
end

function Kit.RootOf(_self: Ctx, plr: Player): BasePart?
	local char = plr.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function Kit.RandomParticipant(self: Ctx): Player?
	local list = self:Participants()
	if #list == 0 then
		return nil
	end
	return list[math.random(1, #list)]
end

-- random point on the arena floor (y = floor level)
function Kit.RandomPoint(self: Ctx, margin: number?): Vector3
	local m = margin or 4
	local hx = self.size.X / 2 - m
	local hz = self.size.Z / 2 - m
	return Vector3.new(self.center.X + (math.random() * 2 - 1) * hx, self.y, self.center.Z + (math.random() * 2 - 1) * hz)
end

function Kit.InArena(self: Ctx, pos: Vector3): boolean
	return math.abs(pos.X - self.center.X) <= self.size.X / 2 and math.abs(pos.Z - self.center.Z) <= self.size.Z / 2
end

function Kit.Part(self: Ctx, props: { [string]: any }): BasePart
	local className = props.ClassName or "Part"
	props.ClassName = nil
	local p = Instance.new(className) :: BasePart
	p.Anchored = true
	p.CanCollide = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	local parent = props.Parent or self.folder
	props.Parent = nil
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

function Kit.Tween(_self: Ctx, inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Linear, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

-- Runs fn every `interval` seconds while the disaster is active.
-- interval can be a function so disasters can speed up over time.
function Kit.Every(self: Ctx, interval: number | () -> number, fn: () -> ())
	task.spawn(function()
		while self.active do
			local ok, err = pcall(fn)
			if not ok then
				warn("[Disaster]", self.info.id, err)
			end
			local wait = typeof(interval) == "function" and (interval :: () -> number)() or interval :: number
			task.wait(wait)
		end
	end)
end

function Kit.Delay(self: Ctx, t: number, fn: () -> ())
	task.delay(t, function()
		if self.active then
			fn()
		end
	end)
end

function Kit.OnStop(self: Ctx, fn: () -> ())
	table.insert(self._onStop, fn)
end

function Kit.Connect(self: Ctx, signal: RBXScriptSignal, fn: (...any) -> ())
	table.insert(self._conns, signal:Connect(fn))
end

----------------------------------------------------------------------
-- damage
----------------------------------------------------------------------
function Kit.Hurt(_self: Ctx, plr: Player, amount: number)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	if plr:GetAttribute("Shielded") then
		return
	end
	hum:TakeDamage(amount) -- respects ForceFields
	Remotes.Fire(plr, "Hurt", amount)
end

function Kit.Knockback(_self: Ctx, plr: Player, velocity: Vector3)
	-- the client owns its character's physics, so the client applies the fling
	Remotes.Fire(plr, "Knockback", velocity)
end

function Kit.AddHazard(self: Ctx, p: BasePart, opts: HazardOpts)
	table.insert(self._hazards, { part = p, opts = opts, last = {} })
end

function Kit._scanHazards(self: Ctx, overlap: OverlapParams)
	if #self._hazards == 0 then
		return
	end
	local chars = self:Characters()
	if #chars == 0 then
		return
	end
	overlap.FilterDescendantsInstances = chars
	local now = os.clock()
	local i = 1
	while i <= #self._hazards do
		local h = self._hazards[i]
		if not h.part.Parent then
			table.remove(self._hazards, i)
			continue
		end
		local hits = workspace:GetPartsInPart(h.part, overlap)
		local seen: { [Player]: boolean } = {}
		for _, hit in hits do
			local char = hit:FindFirstAncestorOfClass("Model")
			local plr = char and Players:GetPlayerFromCharacter(char)
			if plr and char and not seen[plr] then
				seen[plr] = true
				local cd = h.opts.cooldown or 0.5
				if not h.last[plr] or now - h.last[plr] >= cd then
					h.last[plr] = now
					if h.opts.damage then
						self:Hurt(plr, h.opts.damage)
					end
					if h.opts.knockback or h.opts.lift then
						local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
						if root then
							local away = root.Position - h.part.Position
							away = Vector3.new(away.X, 0, away.Z)
							away = away.Magnitude > 0.01 and away.Unit or Vector3.new(1, 0, 0)
							self:Knockback(plr, away * (h.opts.knockback or 0) + Vector3.new(0, h.opts.lift or 0, 0))
						end
					end
					if h.opts.onHit then
						h.opts.onHit(plr, char)
					end
				end
			end
		end
		i += 1
	end
end

----------------------------------------------------------------------
-- visuals
----------------------------------------------------------------------
-- A pulsing red warning circle on the floor. Returns the marker.
function Kit.Warn(self: Ctx, pos: Vector3, radius: number, time: number, color: Color3?): BasePart
	local marker = self:Part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, radius * 2, radius * 2),
		CFrame = CFrame.new(pos.X, pos.Y + 0.15, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color or Color3.fromRGB(255, 30, 30),
		Material = Enum.Material.Neon,
		Transparency = 0.6,
		CanQuery = false,
	})
	self:Tween(marker, time, { Transparency = 0.1 })
	Debris:AddItem(marker, time + 0.1)
	return marker
end

-- Big flashy explosion that damages participants in radius.
function Kit.Explode(self: Ctx, pos: Vector3, radius: number, damage: number, color: Color3?)
	local boom = Instance.new("Explosion")
	boom.Position = pos
	boom.BlastRadius = radius
	boom.BlastPressure = 0
	boom.DestroyJointRadiusPercent = 0
	boom.Parent = self.folder
	local ball = self:Part({
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2, 2, 2),
		Position = pos,
		Color = color or Color3.fromRGB(255, 140, 0),
		Material = Enum.Material.Neon,
		CanQuery = false,
	})
	self:Tween(ball, 0.35, { Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 }, Enum.EasingStyle.Quad)
	Debris:AddItem(ball, 0.4)
	for _, plr in self:Participants() do
		local root = self:RootOf(plr)
		if root then
			local d = (root.Position - pos).Magnitude
			if d <= radius then
				self:Hurt(plr, damage * (1 - 0.5 * d / radius))
				local dir = (root.Position - pos)
				dir = dir.Magnitude > 0.01 and dir.Unit or Vector3.yAxis
				self:Knockback(plr, dir * 40 + Vector3.new(0, 30, 0))
			end
		end
	end
	self:Fx("Shake", { intensity = 0.6, time = 0.3 })
end

export type DropOpts = {
	size: number,
	color: Color3,
	material: Enum.Material?,
	warnTime: number?,
	fallTime: number?,
	height: number?,
	damage: number,
	explodeRadius: number?,
	linger: number?,
	emoji: string?,
	onLand: ((BasePart) -> ())?,
}

-- Something falls from the ceiling onto `target` after a warning circle.
function Kit.Drop(self: Ctx, target: Vector3, opts: DropOpts)
	local warnTime = opts.warnTime or 1.2
	local fallTime = math.min(opts.fallTime or 0.5, warnTime)
	local height = opts.height or 34
	self:Warn(target, opts.explodeRadius or opts.size / 2 + 1, warnTime)
	self:Delay(warnTime - fallTime, function()
		local p = self:Part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(opts.size, opts.size, opts.size),
			Position = target + Vector3.new(0, height, 0),
			Color = opts.color,
			Material = opts.material or Enum.Material.Neon,
		})
		if opts.emoji then
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromScale(opts.size * 1.3, opts.size * 1.3)
			bb.LightInfluence = 0
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency = 1
			t.Size = UDim2.fromScale(1, 1)
			t.TextScaled = true
			t.Text = opts.emoji
			t.Parent = bb
			bb.Parent = p
		end
		local fire = Instance.new("Fire")
		fire.Size = opts.size
		fire.Heat = 15
		fire.Color = opts.color
		fire.Enabled = opts.explodeRadius ~= nil
		fire.Parent = p
		self:AddHazard(p, { damage = opts.damage, cooldown = 1 })
		self:Tween(p, fallTime, { Position = target + Vector3.new(0, opts.size / 2, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		self:Delay(fallTime, function()
			if opts.explodeRadius then
				self:Explode(target + Vector3.new(0, 1, 0), opts.explodeRadius, opts.damage, opts.color)
				p:Destroy()
			else
				self:Fx("Shake", { intensity = 0.3, time = 0.2 })
				task.delay(0.15, function()
					-- stop hurting once it has landed, leave it as harmless rubble
					if p.Parent then
						local rubble = p:Clone()
						rubble.Parent = self.folder
						p:Destroy()
						Debris:AddItem(rubble, opts.linger or 2)
						self:Tween(rubble, opts.linger or 2, { Transparency = 1 })
					end
				end)
			end
			if opts.onLand then
				opts.onLand(p)
			end
		end)
	end)
end

function Kit.Emoji(_self: Ctx, p: BasePart, emoji: string, scale: number)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(scale, scale)
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.TextScaled = true
	t.Text = emoji
	t.Parent = bb
	bb.Parent = p
	return bb
end

-- Flat-ground distance helper
function Kit.Flat(_self: Ctx, a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function Kit.Fx(self: Ctx, name: string, payload: any?)
	for _, plr in self:Participants() do
		Remotes.Fire(plr, "Fx", { name = name, data = payload })
	end
end

-- Temporarily hide the arena's platforms (for disasters that need an open floor).
function Kit.HideProps(self: Ctx)
	for _, d in self.floor.props:GetDescendants() do
		if d:IsA("BasePart") then
			self._hiddenProps[d] = { d.Transparency, d.CanCollide and 1 or 0 }
			d.Transparency = 1
			d.CanCollide = false
		end
	end
end

function Kit.SetSlow(_self: Ctx, plr: Player, mult: number?)
	-- cleared automatically when the disaster stops (see Kit.Stop)
	if plr:GetAttribute("SlowMult") ~= mult then
		plr:SetAttribute("SlowMult", mult)
	end
end

function Kit.Stop(self: Ctx)
	if not self.active then
		return
	end
	self.active = false
	for _, c in self._conns do
		c:Disconnect()
	end
	for _, fn in self._onStop do
		pcall(fn)
	end
	for p, state in self._hiddenProps do
		p.Transparency = state[1]
		p.CanCollide = state[2] == 1
	end
	-- restore arena floor look
	local af = self.floor.arenaFloor :: BasePart
	local baseMat = af:GetAttribute("BaseMaterial")
	af.Material = (typeof(baseMat) == "string" and (Enum.Material :: any)[baseMat]) or Enum.Material.Slate
	local baseColor = af:GetAttribute("BaseColor")
	af.Color = typeof(baseColor) == "Color3" and baseColor or Color3.fromRGB(92, 86, 80)
	af.CustomPhysicalProperties = nil
	self.folder:Destroy()
	self:Fx("Clear")
	for _, plr in Players:GetPlayers() do
		if plr:GetAttribute("SlowMult") and plr:GetAttribute("CurrentFloor") == self.floor.index then
			plr:SetAttribute("SlowMult", nil)
		end
	end
end

return Kit
