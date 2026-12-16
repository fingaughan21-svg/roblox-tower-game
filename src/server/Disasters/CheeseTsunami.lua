-- Floor 16: waves of nacho cheese! Jump the small ones, climb for the MEGA waves.
local Debris = game:GetService("Debris")

return function(ctx)
	local count = 0
	ctx:Every(function()
		return 4 - 1.5 * ctx:Progress()
	end, function()
		count += 1
		local mega = count % 4 == 0
		local height = mega and 7 or 4
		local thick = mega and 8 or 3
		local alongZ = math.random() < 0.5
		local dir = math.random() < 0.5 and 1 or -1
		local len = alongZ and ctx.size.X or ctx.size.Z
		local travel = alongZ and ctx.size.Z or ctx.size.X
		local function at(off: number): CFrame
			if alongZ then
				return CFrame.new(ctx.center.X, ctx.y + height / 2, ctx.center.Z + off)
			end
			return CFrame.new(ctx.center.X + off, ctx.y + height / 2, ctx.center.Z) * CFrame.Angles(0, math.rad(90), 0)
		end
		ctx:Fx("Banner", { text = mega and "🧀 MEGA CHEESE WAVE! GET UP HIGH! 🧀" or "🧀 Cheese wave incoming!", color = Color3.fromRGB(255, 210, 60) })
		-- warning strip on the starting wall
		local warnStrip = ctx:Part({ Size = Vector3.new(len, 0.3, 4), CFrame = at(-dir * (travel / 2 - 2)) - Vector3.new(0, height / 2 - 0.2, 0), Color = Color3.fromRGB(255, 200, 0), Material = Enum.Material.Neon, Transparency = 0.3, CanQuery = false })
		Debris:AddItem(warnStrip, 1.5)
		ctx:Delay(1.5, function()
			local wave = ctx:Part({ Size = Vector3.new(len, height, thick), CFrame = at(-dir * (travel / 2)), Color = Color3.fromRGB(255, 190, 30), Material = Enum.Material.SmoothPlastic, Reflectance = 0.1 })
			local foam = ctx:Part({ Size = Vector3.new(len, 1, thick + 1), CFrame = at(-dir * (travel / 2)) + Vector3.new(0, height / 2, 0), Color = Color3.fromRGB(255, 240, 130), Material = Enum.Material.Neon, CanQuery = false })
			ctx:AddHazard(wave, { damage = mega and 55 or 35, cooldown = 1, knockback = 45, lift = 30 })
			local speed = 26 + 10 * ctx:Progress()
			local t = travel / speed
			ctx:Tween(wave, t, { CFrame = at(dir * (travel / 2)) })
			ctx:Tween(foam, t, { CFrame = at(dir * (travel / 2)) + Vector3.new(0, height / 2, 0) })
			Debris:AddItem(wave, t)
			Debris:AddItem(foam, t)
		end)
	end)
end
