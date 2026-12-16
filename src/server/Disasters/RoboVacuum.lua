-- Floor 10: giant robot vacuums zoom around sucking everything up.
return function(ctx)
	local vacs = {}
	local function makeVac()
		local model = Instance.new("Model")
		model.Name = "RoboVacuum"
		model.Parent = ctx.folder
		local pos = ctx:RandomPoint(14)
		local body = ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3.2, 18, 18),
			CFrame = CFrame.new(pos + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(50, 50, 60),
			Material = Enum.Material.Metal,
			Parent = model,
		})
		local top = ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 8, 8),
			Color = Color3.fromRGB(0, 255, 255),
			Material = Enum.Material.Neon,
			CanQuery = false,
			Parent = model,
		})
		ctx:Emoji(top, "😠", 6).StudsOffset = Vector3.new(0, 3, 0)
		ctx:AddHazard(body, { damage = 25, cooldown = 1, knockback = 70, lift = 45 })
		ctx:Fx("Force", { mode = "toward", part = body, strength = 30, radius = 22 })
		local angle = math.random() * math.pi * 2
		return { body = body, top = top, dir = Vector3.new(math.cos(angle), 0, math.sin(angle)), spin = 0 }
	end
	table.insert(vacs, makeVac())
	ctx:Delay(ctx.duration * 0.35, function()
		table.insert(vacs, makeVac())
	end)
	ctx:Delay(ctx.duration * 0.7, function()
		table.insert(vacs, makeVac())
	end)

	local hx, hz = ctx.size.X / 2 - 9, ctx.size.Z / 2 - 9
	ctx:Every(0.05, function()
		local speed = 20 + 14 * ctx:Progress()
		for _, v in vacs do
			local p = v.body.Position + v.dir * speed * 0.05
			local rel = p - ctx.center
			-- bounce off walls like a screensaver, with a little random turn
			if math.abs(rel.X) > hx then
				v.dir = Vector3.new(-v.dir.X, 0, v.dir.Z + (math.random() - 0.5) * 0.4).Unit
				p = Vector3.new(ctx.center.X + math.sign(rel.X) * hx, p.Y, p.Z)
			end
			if math.abs(rel.Z) > hz then
				v.dir = Vector3.new(v.dir.X + (math.random() - 0.5) * 0.4, 0, -v.dir.Z).Unit
				p = Vector3.new(p.X, p.Y, ctx.center.Z + math.sign(rel.Z) * hz)
			end
			v.spin += 0.3
			v.body.CFrame = CFrame.new(p) * CFrame.Angles(0, v.spin, math.rad(90))
			v.top.CFrame = CFrame.new(p + Vector3.new(0, 1.8, 0)) * CFrame.Angles(0, 0, math.rad(90))
		end
	end)
end
