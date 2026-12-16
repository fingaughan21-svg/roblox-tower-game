-- Floor 8: acid rain! Shelter under the umbrellas - but they keep moving.
local Debris = game:GetService("Debris")
local CANOPY_RADIUS = 7
local CANOPY_HEIGHT = 11

return function(ctx)
	ctx:Fx("Weather", { kind = "Acid" })
	local umbrellas = {}
	local colors = { Color3.fromRGB(255, 60, 120), Color3.fromRGB(60, 200, 255), Color3.fromRGB(255, 200, 0), Color3.fromRGB(160, 80, 255) }

	local function makeUmbrella(i: number)
		local pos = ctx:RandomPoint(12)
		local model = Instance.new("Model")
		model.Name = "Umbrella"
		model.Parent = ctx.folder
		ctx:Part({ Size = Vector3.new(0.6, CANOPY_HEIGHT, 0.6), Position = pos + Vector3.new(0, CANOPY_HEIGHT / 2, 0), Color = Color3.new(1, 1, 1), Material = Enum.Material.Metal, CanCollide = true, Parent = model })
		local canopy = ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1, CANOPY_RADIUS * 2, CANOPY_RADIUS * 2),
			CFrame = CFrame.new(pos + Vector3.new(0, CANOPY_HEIGHT, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = colors[(i - 1) % #colors + 1],
			Material = Enum.Material.Neon,
			Parent = model,
		})
		ctx:Part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.2, CANOPY_RADIUS * 2, CANOPY_RADIUS * 2),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(80, 255, 120),
			Material = Enum.Material.Neon,
			Transparency = 0.7,
			CanQuery = false,
			Parent = model,
		})
		return { pos = pos, model = model, canopy = canopy, closing = false }
	end
	for i = 1, 4 do
		umbrellas[i] = makeUmbrella(i)
	end

	-- every few seconds one umbrella blinks, then folds up and reappears elsewhere
	local nextIdx = 1
	ctx:Every(function()
		return 7 - 3 * ctx:Progress()
	end, function()
		if ctx:Progress() < 0.08 then
			return
		end
		local idx = nextIdx
		nextIdx = nextIdx % #umbrellas + 1
		local u = umbrellas[idx]
		u.closing = true
		task.spawn(function()
			for b = 1, 8 do
				if not ctx.active then
					return
				end
				u.canopy.Transparency = b % 2 == 0 and 0 or 0.7
				task.wait(0.25)
			end
			Debris:AddItem(u.model, 0)
			if ctx.active then
				umbrellas[idx] = makeUmbrella(idx)
			end
		end)
	end)

	-- acid burns anyone not sheltered
	ctx:Every(0.5, function()
		for _, plr in ctx:Participants() do
			local root = ctx:RootOf(plr)
			if root then
				local safe = false
				for _, u in umbrellas do
					if u.model.Parent and ctx:Flat(root.Position, u.pos) <= CANOPY_RADIUS and root.Position.Y < ctx.y + CANOPY_HEIGHT then
						safe = true
						break
					end
				end
				if not safe then
					ctx:Hurt(plr, 5 + 3 * ctx:Progress())
				end
			end
		end
	end)
end
