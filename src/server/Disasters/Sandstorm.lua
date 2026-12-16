-- Floor 14: a sandstorm blows you toward walls of cactus. Fight the wind!
local Debris = game:GetService("Debris")

return function(ctx)
	ctx:Fx("Weather", { kind = "Sand" })
	local hx = ctx.size.X / 2
	-- cactus walls on both ends of the arena (the wind direction)
	for _, side in { -1, 1 } do
		for z = -ctx.size.Z / 2 + 4, ctx.size.Z / 2 - 4, 7 do
			local base = Vector3.new(ctx.center.X + side * (hx - 2.5), ctx.y, ctx.center.Z + z)
			local h = math.random(7, 11)
			local cactus = ctx:Part({ Size = Vector3.new(3, h, 3), Position = base + Vector3.new(0, h / 2, 0), Color = Color3.fromRGB(40, 160, 60), Material = Enum.Material.Grass, CanCollide = true })
			ctx:Part({ Size = Vector3.new(1.6, 3, 1.6), Position = base + Vector3.new(0, h * 0.6, 2.2), Color = Color3.fromRGB(40, 160, 60), Material = Enum.Material.Grass })
			local hitbox = ctx:Part({ Size = Vector3.new(5, h + 2, 6.5), Position = base + Vector3.new(0, h / 2, 0), Transparency = 1 })
			ctx:AddHazard(hitbox, { damage = 20, cooldown = 0.7, knockback = 45, lift = 20 })
			local _ = cactus
		end
	end

	local dir = 1
	local function blow()
		local strength = 55 + 55 * ctx:Progress()
		ctx:Fx("Force", { mode = "wind", dir = Vector3.new(dir, 0, 0), strength = strength })
		ctx:Fx("Banner", { text = dir > 0 and "WIND ➡️➡️➡️" or "⬅️⬅️⬅️ WIND", color = Color3.fromRGB(255, 210, 120) })
	end
	blow()
	ctx:Every(7, function()
		if ctx:Progress() > 0.05 then
			dir = -dir
			blow()
		end
	end)

	-- tumbleweeds roll along with the wind
	ctx:Every(function()
		return 1.6 - 0.8 * ctx:Progress()
	end, function()
		local z = ctx:RandomPoint().Z
		local size = math.random(3, 5)
		local start = Vector3.new(ctx.center.X - dir * (hx - 6), ctx.y + size / 2, z)
		local finish = Vector3.new(ctx.center.X + dir * (hx - 6), ctx.y + size / 2, z)
		local weed = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(size, size, size), Position = start, Color = Color3.fromRGB(170, 130, 70), Material = Enum.Material.Wood, Transparency = 0.2 })
		ctx:AddHazard(weed, { damage = 10, cooldown = 1, knockback = 30, lift = 20 })
		local t = (finish - start).Magnitude / 30
		ctx:Tween(weed, t, { Position = finish, Orientation = Vector3.new(0, 0, -dir * 720) })
		Debris:AddItem(weed, t)
	end)
end
