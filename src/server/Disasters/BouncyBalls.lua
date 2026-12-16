-- Floor 3: giant beach balls bounce around the room.
local COLORS = {
	Color3.fromRGB(255, 60, 60), Color3.fromRGB(60, 160, 255), Color3.fromRGB(255, 230, 40),
	Color3.fromRGB(80, 230, 80), Color3.fromRGB(255, 100, 220),
}

return function(ctx)
	local balls = {}
	local function spawnBall()
		local size = math.random(8, 12)
		local ball = ctx:Part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			Position = ctx:RandomPoint(10) + Vector3.new(0, 25, 0),
			Color = COLORS[math.random(1, #COLORS)],
			Material = Enum.Material.SmoothPlastic,
			Anchored = false,
			CanCollide = true,
			CustomPhysicalProperties = PhysicalProperties.new(0.15, 0, 1, 100, 100),
		})
		ball:SetNetworkOwner(nil)
		ball.AssemblyLinearVelocity = Vector3.new(math.random(-40, 40), 0, math.random(-40, 40))
		ctx:AddHazard(ball, { damage = 12, cooldown = 1, knockback = 60, lift = 35 })
		table.insert(balls, ball)
	end
	for _ = 1, 3 do
		spawnBall()
	end
	ctx:Every(4, function()
		if #balls < 10 then
			spawnBall()
		end
	end)
	-- keep them lively
	ctx:Every(1.5, function()
		for _, b in balls do
			if b.Parent and b.AssemblyLinearVelocity.Magnitude < 25 then
				b.AssemblyLinearVelocity = Vector3.new(math.random(-50, 50), math.random(30, 60), math.random(-50, 50))
			end
		end
	end)
end
