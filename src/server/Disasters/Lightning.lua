-- Floor 11: lightning targets players - keep moving!
local Debris = game:GetService("Debris")

return function(ctx)
	ctx:Fx("Weather", { kind = "Storm" })
	local function strike(target: Vector3)
		ctx:Warn(target, 7, 1.2, Color3.fromRGB(255, 255, 80))
		ctx:Delay(1.2, function()
			local top = target + Vector3.new(0, ctx.size.Y, 0)
			-- zig-zag bolt
			local prev = top
			local segs = 6
			for i = 1, segs do
				local nextPt = top:Lerp(target, i / segs) + (i < segs and Vector3.new(math.random(-3, 3), 0, math.random(-3, 3)) or Vector3.zero)
				local len = (nextPt - prev).Magnitude
				local bolt = ctx:Part({
					Size = Vector3.new(0.8, 0.8, len),
					CFrame = CFrame.lookAt((prev + nextPt) / 2, nextPt),
					Color = Color3.fromRGB(255, 255, 180),
					Material = Enum.Material.Neon,
					CanQuery = false,
				})
				Debris:AddItem(bolt, 0.25)
				prev = nextPt
			end
			ctx:Explode(target + Vector3.new(0, 1, 0), 7, 45, Color3.fromRGB(255, 255, 120))
			ctx:Fx("Flash")
		end)
	end
	ctx:Every(function()
		return (1.3 - 0.7 * ctx:Progress()) / ctx.intensity
	end, function()
		local plr = ctx:RandomParticipant()
		local root = plr and ctx:RootOf(plr)
		strike(root and Vector3.new(root.Position.X, ctx.y, root.Position.Z) or ctx:RandomPoint())
		if math.random() < 0.4 then
			strike(ctx:RandomPoint())
		end
	end)
end
