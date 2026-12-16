-- Floor 19: a black hole opens in the middle and pulls everything in.
return function(ctx)
	ctx:Fx("Weather", { kind = "Space" })
	local core = Vector3.new(ctx.center.X, ctx.y + 4, ctx.center.Z)
	local hole = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(2, 2, 2), Position = core, Color = Color3.new(0, 0, 0), Material = Enum.Material.SmoothPlastic })
	local disk = ctx:Part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 4, 4),
		CFrame = CFrame.new(core) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(170, 60, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.3,
		CanQuery = false,
	})
	local swirl = Instance.new("ParticleEmitter")
	swirl.Color = ColorSequence.new(Color3.fromRGB(200, 100, 255), Color3.fromRGB(40, 0, 80))
	swirl.Size = NumberSequence.new(1.5, 0)
	swirl.Rate = 80
	swirl.Speed = NumberRange.new(-25)
	swirl.Lifetime = NumberRange.new(1)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.LightEmission = 1
	swirl.Parent = hole
	ctx:AddHazard(hole, { damage = 100, cooldown = 0.2 })
	ctx:Tween(hole, ctx.duration * 0.8, { Size = Vector3.new(14, 14, 14) }, Enum.EasingStyle.Sine)
	ctx:Tween(disk, ctx.duration * 0.8, { Size = Vector3.new(0.4, 36, 36) }, Enum.EasingStyle.Sine)

	local function pull()
		ctx:Fx("Force", { mode = "toward", point = core, strength = 35 + 55 * ctx:Progress(), radius = 200 })
	end
	pull()
	ctx:Every(3, pull)

	-- debris orbiting the hole
	local debris = {}
	ctx:Every(1.5, function()
		if #debris >= 10 then
			return
		end
		local d = ctx:Part({ Size = Vector3.new(math.random(2, 4), math.random(2, 4), math.random(2, 4)), Color = Color3.fromHSV(math.random(), 0.6, 0.9), Material = Enum.Material.Neon })
		ctx:AddHazard(d, { damage = 15, cooldown = 1, knockback = 30 })
		table.insert(debris, { part = d, r = math.random(14, 30), a = math.random() * 6.28, h = math.random(1, 6), s = 0.6 + math.random() * 0.8 })
	end)
	ctx:Every(0.05, function()
		for _, d in debris do
			d.a += d.s * 0.05
			d.r = math.max(d.r - 0.02, 9)
			d.part.CFrame = CFrame.new(core + Vector3.new(math.cos(d.a) * d.r, d.h - 3, math.sin(d.a) * d.r)) * CFrame.Angles(d.a, d.a * 2, 0)
		end
		disk.CFrame = disk.CFrame * CFrame.Angles(0.05, 0, 0)
	end)
end
