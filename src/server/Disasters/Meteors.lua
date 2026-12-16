-- Floor 9: meteors smash down and leave burning craters.
local Debris = game:GetService("Debris")

return function(ctx)
	ctx:Fx("Weather", { kind = "Dark" })
	ctx:Every(function()
		return (0.9 - 0.5 * ctx:Progress()) / ctx.intensity
	end, function()
		local plr = math.random() < 0.6 and ctx:RandomParticipant()
		local root = plr and ctx:RootOf(plr)
		local target = root and Vector3.new(root.Position.X, ctx.y, root.Position.Z) or ctx:RandomPoint()
		ctx:Drop(target, {
			size = 5,
			color = Color3.fromRGB(255, 100, 20),
			material = Enum.Material.Neon,
			warnTime = 1.3,
			fallTime = 0.45,
			damage = 45,
			explodeRadius = 9,
			onLand = function()
				local crater = ctx:Part({
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(2, 8, 8),
					CFrame = CFrame.new(target + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
					Color = Color3.fromRGB(255, 70, 0),
					Material = Enum.Material.Neon,
					Transparency = 0.3,
				})
				local fire = Instance.new("Fire")
				fire.Size = 6
				fire.Parent = crater
				ctx:AddHazard(crater, { damage = 8, cooldown = 0.5 })
				ctx:Tween(crater, 3, { Transparency = 1 })
				Debris:AddItem(crater, 3)
			end,
		})
	end)
end
