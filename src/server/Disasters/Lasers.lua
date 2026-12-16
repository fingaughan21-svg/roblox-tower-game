-- Floor 15: sweeping lasers. Jump the low ones; get off the platforms for the high ones!
local Debris = game:GetService("Debris")

return function(ctx)
	ctx:Fx("Weather", { kind = "Dark" })
	local function sweep(height: number, alongZ: boolean, color: Color3)
		local len = alongZ and ctx.size.X or ctx.size.Z
		local travel = alongZ and ctx.size.Z or ctx.size.X
		local dir = math.random() < 0.5 and 1 or -1
		local speed = 16 + 14 * ctx:Progress()
		local y = ctx.y + height
		local startOff = -dir * (travel / 2 - 1)
		local endOff = dir * (travel / 2 - 1)
		local function at(off: number): CFrame
			if alongZ then
				return CFrame.new(ctx.center.X, y, ctx.center.Z + off)
			end
			return CFrame.new(ctx.center.X + off, y, ctx.center.Z) * CFrame.Angles(0, math.rad(90), 0)
		end
		local beam = ctx:Part({ Size = Vector3.new(len, 0.7, 0.7), CFrame = at(startOff), Color = color, Material = Enum.Material.Neon })
		local glow = Instance.new("PointLight")
		glow.Color = color
		glow.Range = 10
		glow.Parent = beam
		ctx:AddHazard(beam, { damage = 30, cooldown = 0.7, lift = 25 })
		local t = travel / speed
		ctx:Tween(beam, t, { CFrame = at(endOff) })
		Debris:AddItem(beam, t)
	end
	local n = 0
	ctx:Every(function()
		return 2.6 - 1.1 * ctx:Progress()
	end, function()
		n += 1
		local alongZ = ctx:Progress() < 0.3 or math.random() < 0.6
		if n % 4 == 0 then
			-- high laser: hits anyone standing on a platform
			sweep(10.5, alongZ, Color3.fromRGB(255, 0, 200))
		else
			sweep(1.4, alongZ, Color3.fromRGB(255, 20, 40))
		end
		if ctx:Progress() > 0.6 and math.random() < 0.35 then
			sweep(1.4, not alongZ, Color3.fromRGB(255, 120, 0))
		end
	end)
end
