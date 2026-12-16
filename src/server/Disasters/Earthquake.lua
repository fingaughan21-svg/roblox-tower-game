-- Floor 2: the ground shakes and rocks fall from the ceiling.
return function(ctx)
	ctx:Fx("Quake", { time = ctx.duration })
	ctx:Every(function()
		return 0.7 - 0.4 * ctx:Progress()
	end, function()
		local target
		local plr = math.random() < 0.5 and ctx:RandomParticipant()
		local root = plr and ctx:RootOf(plr)
		if root then
			target = Vector3.new(root.Position.X, ctx.y, root.Position.Z)
		else
			target = ctx:RandomPoint()
		end
		ctx:Drop(target, {
			size = math.random(4, 7),
			color = Color3.fromRGB(120 + math.random(0, 30), 90, 60),
			material = Enum.Material.Slate,
			warnTime = 1.1,
			damage = 35,
			linger = 3,
		})
	end)
end
