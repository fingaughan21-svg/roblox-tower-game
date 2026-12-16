-- Floor 13: angry bees chase you around.
return function(ctx)
	local hivePos = Vector3.new(ctx.center.X, ctx.y + ctx.size.Y - 4, ctx.center.Z)
	local hive = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(8, 10, 8), Position = hivePos, Color = Color3.fromRGB(230, 170, 40), Material = Enum.Material.Cobblestone })
	ctx:Emoji(hive, "🍯", 6)
	local bees = {}
	local maxBees = math.floor(14 * math.min(ctx.intensity * 1.5, 1))
	local function spawnBee()
		local bee = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Position = hivePos - Vector3.new(0, 5, 0), Color = Color3.fromRGB(255, 210, 0), Material = Enum.Material.Neon })
		ctx:Emoji(bee, "🐝", 3.2)
		local b = { part = bee, phase = math.random() * 10 }
		ctx:AddHazard(bee, {
			damage = 8,
			cooldown = 0.8,
			knockback = 20,
			onHit = function()
				-- bee bounces back after a sting
				b.part.Position += Vector3.new(math.random(-8, 8), 6, math.random(-8, 8))
			end,
		})
		table.insert(bees, b)
	end
	for _ = 1, 3 do
		spawnBee()
	end
	ctx:Every(2.2, function()
		if #bees < maxBees then
			spawnBee()
		end
	end)
	ctx:Every(0.05, function()
		local speed = 11 + 6 * ctx:Progress()
		local targets = {}
		for _, plr in ctx:Participants() do
			local root = ctx:RootOf(plr)
			if root then
				table.insert(targets, root.Position)
			end
		end
		for _, b in bees do
			local p = b.part.Position
			local best, bestD = nil, math.huge
			for _, t in targets do
				local d = (t - p).Magnitude
				if d < bestD then
					best, bestD = t, d
				end
			end
			b.phase += 0.25
			local wobble = Vector3.new(math.sin(b.phase), math.cos(b.phase * 1.3), math.sin(b.phase * 0.7)) * 0.35
			if best then
				local dir = (best - p)
				p += (dir.Magnitude > 0.1 and dir.Unit or Vector3.zero) * speed * 0.05 + wobble
			else
				p += wobble
			end
			b.part.Position = p
		end
	end)
end
