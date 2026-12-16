-- Floor 18: UFOs hunt you with tractor beams and zap lasers.
local Debris = game:GetService("Debris")
local BEAM_RADIUS = 6

return function(ctx)
	ctx:Fx("Weather", { kind = "Dark" })
	local ufoY = ctx.y + ctx.size.Y - 8
	local ufos = {}
	local function makeUfo()
		local model = Instance.new("Model")
		model.Name = "UFO"
		model.Parent = ctx.folder
		local start = ctx:RandomPoint(15)
		local disc = ctx:Part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.5, 16, 16), Color = Color3.fromRGB(180, 190, 200), Material = Enum.Material.Metal, Parent = model })
		local dome = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(7, 7, 7), Color = Color3.fromRGB(100, 255, 140), Material = Enum.Material.Glass, Transparency = 0.3, Parent = model })
		ctx:Emoji(dome, "👽", 4)
		local beamLen = ufoY - ctx.y
		local beam = ctx:Part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(beamLen, BEAM_RADIUS * 2, BEAM_RADIUS * 2), Color = Color3.fromRGB(120, 255, 120), Material = Enum.Material.Neon, Transparency = 0.7, Parent = model })
		ctx:AddHazard(beam, { damage = 10, cooldown = 0.3, lift = 30 })
		local u = { disc = disc, dome = dome, beam = beam, pos = start, target = start, spin = 0 }
		table.insert(ufos, u)
	end
	makeUfo()
	makeUfo()
	ctx:Delay(ctx.duration * 0.5, makeUfo)

	ctx:Every(3, function()
		for _, u in ufos do
			local plr = ctx:RandomParticipant()
			local root = plr and ctx:RootOf(plr)
			u.target = root and Vector3.new(root.Position.X, ctx.y, root.Position.Z) or ctx:RandomPoint(10)
		end
	end)
	ctx:Every(0.05, function()
		local speed = 8 + 6 * ctx:Progress()
		for _, u in ufos do
			local delta = u.target - u.pos
			if delta.Magnitude > 0.3 then
				u.pos += delta.Unit * math.min(speed * 0.05, delta.Magnitude)
			end
			u.spin += 0.15
			local top = Vector3.new(u.pos.X, ufoY, u.pos.Z)
			u.disc.CFrame = CFrame.new(top) * CFrame.Angles(0, u.spin, math.rad(90))
			u.dome.CFrame = CFrame.new(top + Vector3.new(0, 1.5, 0))
			u.beam.CFrame = CFrame.new((top + Vector3.new(u.pos.X, ctx.y, u.pos.Z)) / 2) * CFrame.Angles(0, 0, math.rad(90))
		end
	end)
	-- laser zaps
	ctx:Every(function()
		return 1.2 - 0.5 * ctx:Progress()
	end, function()
		local u = ufos[math.random(1, #ufos)]
		local plr = ctx:RandomParticipant()
		local root = plr and ctx:RootOf(plr)
		if not u or not root then
			return
		end
		local from = u.disc.Position - Vector3.new(0, 2, 0)
		local to = root.Position + (root.AssemblyLinearVelocity * 0.3)
		local dir = (to - from).Unit
		local finish = from + dir * 120
		local shot = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), Position = from, Color = Color3.fromRGB(0, 255, 80), Material = Enum.Material.Neon })
		ctx:AddHazard(shot, {
			damage = 15,
			cooldown = 1,
			onHit = function()
				shot:Destroy()
			end,
		})
		ctx:Tween(shot, 120 / 60, { Position = finish })
		Debris:AddItem(shot, 2)
	end)
end
