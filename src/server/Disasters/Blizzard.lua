-- Floor 5: freezing blizzard. Stay near the campfires; dodge rolling snowballs.
local Debris = game:GetService("Debris")
local WARM_RADIUS = 13

return function(ctx)
	ctx:Fx("Weather", { kind = "Snow" })
	local floor = ctx.floor.arenaFloor
	floor.Material = Enum.Material.Ice
	floor.Color = Color3.fromRGB(200, 235, 255)
	floor.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.05, 0.3, 100, 1)

	local fires = {}
	local function makeFire()
		local pos = ctx:RandomPoint(16)
		local model = Instance.new("Model")
		model.Name = "Campfire"
		model.Parent = ctx.folder
		local logs = ctx:Part({ Size = Vector3.new(4, 1, 4), Position = pos + Vector3.new(0, 0.5, 0), Color = Color3.fromRGB(110, 60, 20), Material = Enum.Material.Wood, Parent = model, CanCollide = true })
		local fire = Instance.new("Fire")
		fire.Size = 8
		fire.Heat = 12
		fire.Parent = logs
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 160, 60)
		light.Range = WARM_RADIUS * 1.6
		light.Brightness = 3
		light.Parent = logs
		ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, WARM_RADIUS * 2, WARM_RADIUS * 2),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(255, 150, 40),
			Material = Enum.Material.Neon,
			Transparency = 0.75,
			CanQuery = false,
			Parent = model,
		})
		table.insert(fires, { pos = pos, model = model })
	end
	for _ = 1, 3 do
		makeFire()
	end
	-- a fire burns out every few seconds and a new one lights elsewhere
	ctx:Every(9, function()
		if ctx:Progress() < 0.05 then
			return
		end
		local old = table.remove(fires, 1)
		if old then
			makeFire()
			for _, d in old.model:GetDescendants() do
				if d:IsA("Fire") then
					d.Enabled = false
				end
			end
			Debris:AddItem(old.model, 1)
		end
	end)

	-- freezing damage away from fires
	ctx:Every(1, function()
		for _, plr in ctx:Participants() do
			local root = ctx:RootOf(plr)
			if root then
				local warm = false
				for _, f in fires do
					if ctx:Flat(root.Position, f.pos) <= WARM_RADIUS then
						warm = true
						break
					end
				end
				if not warm then
					ctx:Hurt(plr, 5 + 4 * ctx:Progress())
				end
				ctx:SetSlow(plr, if warm then nil else 0.8)
			end
		end
	end)

	-- rolling snowballs
	ctx:Every(function()
		return 3 - 1.5 * ctx:Progress()
	end, function()
		local size = math.random(6, 10)
		local alongX = math.random() < 0.5
		local dir = math.random() < 0.5 and 1 or -1
		local start, finish
		if alongX then
			local z = ctx:RandomPoint().Z
			start = Vector3.new(ctx.center.X - dir * (ctx.size.X / 2 + 6), ctx.y + size / 2, z)
			finish = Vector3.new(ctx.center.X + dir * (ctx.size.X / 2 + 6), ctx.y + size / 2, z)
		else
			local x = ctx:RandomPoint().X
			start = Vector3.new(x, ctx.y + size / 2, ctx.center.Z - dir * (ctx.size.Z / 2 + 6))
			finish = Vector3.new(x, ctx.y + size / 2, ctx.center.Z + dir * (ctx.size.Z / 2 + 6))
		end
		ctx:Warn(Vector3.new(start.X, ctx.y, start.Z):Lerp(Vector3.new(finish.X, ctx.y, finish.Z), 0.05), 4, 0.8, Color3.fromRGB(120, 200, 255))
		ctx:Delay(0.8, function()
			local ball = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(size, size, size), Position = start, Color = Color3.new(1, 1, 1), Material = Enum.Material.Snow })
			ctx:AddHazard(ball, { damage = 20, cooldown = 1, knockback = 55, lift = 25 })
			local t = (finish - start).Magnitude / 35
			ctx:Tween(ball, t, { Position = finish })
			Debris:AddItem(ball, t)
		end)
	end)
end
