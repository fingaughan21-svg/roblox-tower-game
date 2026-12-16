-- Floor 6: a tornado chases players and flings them.
local RADIUS = 8

return function(ctx)
	local function makeTornado()
		local model = Instance.new("Model")
		model.Name = "Tornado"
		model.Parent = ctx.folder
		local hitbox = ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(ctx.size.Y, RADIUS * 2, RADIUS * 2),
			CFrame = CFrame.new(ctx:RandomPoint(15) + Vector3.new(0, ctx.size.Y / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Transparency = 1,
			Parent = model,
		})
		-- stacked spinning discs that widen toward the top
		for i = 0, 9 do
			local w = 5 + i * 2.6
			local disc = ctx:Part({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(3.6, w, w),
				Color = Color3.fromRGB(150 - i * 5, 150 - i * 5, 165 - i * 5),
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0.35,
				CanQuery = false,
				Parent = model,
			})
			disc:SetAttribute("Offset", i * 4 + 1.8)
		end
		local dust = Instance.new("ParticleEmitter")
		dust.Color = ColorSequence.new(Color3.fromRGB(130, 120, 110))
		dust.Size = NumberSequence.new(2, 6)
		dust.Transparency = NumberSequence.new(0.3, 1)
		dust.Rate = 40
		dust.Speed = NumberRange.new(8, 14)
		dust.SpreadAngle = Vector2.new(180, 20)
		dust.Lifetime = NumberRange.new(1, 2)
		dust.Parent = hitbox
		ctx:AddHazard(hitbox, { damage = 18, cooldown = 0.8, knockback = 85, lift = 75 })
		ctx:Fx("Force", { mode = "toward", part = hitbox, strength = 45, radius = 35 })
		return model, hitbox
	end

	local tornados = {}
	local m, h = makeTornado()
	table.insert(tornados, { model = m, hitbox = h, target = ctx:RandomPoint(15), angle = 0 })
	ctx:Delay(ctx.duration * 0.5, function()
		local m2, h2 = makeTornado()
		table.insert(tornados, { model = m2, hitbox = h2, target = ctx:RandomPoint(15), angle = 0 })
	end)

	-- retarget toward players every couple of seconds
	ctx:Every(2.5, function()
		for _, t in tornados do
			local plr = ctx:RandomParticipant()
			local root = plr and ctx:RootOf(plr)
			t.target = root and Vector3.new(root.Position.X, ctx.y, root.Position.Z) or ctx:RandomPoint(15)
		end
	end)
	ctx:Every(0.05, function()
		local speed = 9 + 6 * ctx:Progress()
		for _, t in tornados do
			local pos = t.hitbox.Position
			local flat = Vector3.new(pos.X, ctx.y, pos.Z)
			local delta = t.target - flat
			local step = delta.Magnitude > 0.5 and delta.Unit * math.min(speed * 0.05, delta.Magnitude) or Vector3.zero
			flat += step
			t.angle += 0.5
			t.hitbox.CFrame = CFrame.new(flat + Vector3.new(0, ctx.size.Y / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
			for _, d in t.model:GetChildren() do
				local off = d:GetAttribute("Offset")
				if off then
					local wobble = Vector3.new(math.sin(t.angle * 0.3 + off) * off * 0.08, 0, math.cos(t.angle * 0.3 + off) * off * 0.08)
					d.CFrame = CFrame.new(flat + Vector3.new(0, off, 0) + wobble) * CFrame.Angles(0, t.angle + off, math.rad(90))
				end
			end
		end
	end)
end
