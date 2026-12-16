-- Floor 1: water rises - climb the corner platforms!
return function(ctx)
	local s = ctx.size
	local function waterAt(h: number)
		return { Size = Vector3.new(s.X - 0.5, h, s.Z - 0.5), Position = Vector3.new(ctx.center.X, ctx.y + h / 2, ctx.center.Z) }
	end
	local start = waterAt(0.3)
	local water = ctx:Part({
		Size = start.Size,
		Position = start.Position,
		Color = Color3.fromRGB(30, 140, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.35,
		Reflectance = 0.2,
	})
	ctx:AddHazard(water, { damage = 8, cooldown = 0.4 })
	ctx:Fx("Weather", { kind = "Rain" })
	local maxH = 6.5
	ctx:Delay(3, function()
		ctx:Tween(water, ctx.duration * 0.4, waterAt(maxH), Enum.EasingStyle.Sine)
	end)
	-- waves: the water bobs up and down once it's high
	ctx:Delay(3 + ctx.duration * 0.4, function()
		local up = true
		ctx:Every(2, function()
			ctx:Tween(water, 2, waterAt(up and maxH + 0.8 or maxH), Enum.EasingStyle.Sine)
			up = not up
		end)
	end)
end
