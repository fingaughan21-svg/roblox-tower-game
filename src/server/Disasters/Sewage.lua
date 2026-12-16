-- Floor 4: the sewer pipes burst! Dodge flying poop and wade through sludge.
local Debris = game:GetService("Debris")
local Remotes = require(script.Parent.Parent.Remotes)

return function(ctx)
	local hx = ctx.size.X / 2
	local pipes = {}
	for i = 1, 6 do
		local side = (i % 2 == 0) and 1 or -1
		local z = ctx.center.Z + (math.floor((i - 1) / 2) - 1) * 28
		local mouth = Vector3.new(ctx.center.X + side * (hx - 2), ctx.y + 10, z)
		local pipe = ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(6, 4, 4),
			CFrame = CFrame.new(mouth + Vector3.new(side * 1, 0, 0)),
			Color = Color3.fromRGB(70, 110, 60),
			Material = Enum.Material.Metal,
			CanCollide = true,
		})
		local drip = Instance.new("ParticleEmitter")
		drip.Color = ColorSequence.new(Color3.fromRGB(110, 70, 30))
		drip.Size = NumberSequence.new(0.6)
		drip.Rate = 15
		drip.Acceleration = Vector3.new(0, -50, 0)
		drip.Speed = NumberRange.new(2)
		drip.Parent = pipe
		table.insert(pipes, { mouth = mouth, side = side })
	end

	-- sludge slowly rises (not deadly, but slows you down)
	local sludge = ctx:Part({
		Size = Vector3.new(ctx.size.X - 0.5, 0.2, ctx.size.Z - 0.5),
		Position = Vector3.new(ctx.center.X, ctx.y + 0.1, ctx.center.Z),
		Color = Color3.fromRGB(100, 65, 25),
		Material = Enum.Material.Mud,
		Transparency = 0.1,
	})
	ctx:Tween(sludge, ctx.duration * 0.6, { Size = Vector3.new(ctx.size.X - 0.5, 2.5, ctx.size.Z - 0.5), Position = Vector3.new(ctx.center.X, ctx.y + 1.25, ctx.center.Z) })
	ctx:Every(0.3, function()
		local level = ctx.y + sludge.Size.Y
		for _, plr in ctx:Participants() do
			local root = ctx:RootOf(plr)
			if root then
				local inSludge = root.Position.Y - 3 < level - 0.2
				ctx:SetSlow(plr, if inSludge then 0.6 else nil)
			end
		end
	end)

	local function firePoop()
		local pipe = pipes[math.random(1, #pipes)]
		local plr = ctx:RandomParticipant()
		local root = plr and ctx:RootOf(plr)
		local target = root and root.Position + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4)) or ctx:RandomPoint() + Vector3.new(0, 3, 0)
		local dir = (target - pipe.mouth).Unit
		local finish = pipe.mouth + dir * 140
		local poop = ctx:Part({
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3, 3, 3),
			Position = pipe.mouth,
			Color = Color3.fromRGB(110, 65, 25),
			Material = Enum.Material.Sand,
		})
		ctx:Emoji(poop, "💩", 4.5)
		ctx:AddHazard(poop, {
			damage = 15,
			cooldown = 1,
			knockback = 25,
			onHit = function(hitPlr)
				Remotes.Fire(hitPlr, "Fx", { name = "Splat" })
				poop:Destroy()
			end,
		})
		local speed = 45 + 20 * ctx:Progress()
		ctx:Tween(poop, 140 / speed, { Position = finish })
		Debris:AddItem(poop, 140 / speed)
	end
	ctx:Every(function()
		return 0.9 - 0.55 * ctx:Progress()
	end, firePoop)
end
