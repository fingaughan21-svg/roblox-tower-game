-- Floor 12: THE FLOOR IS LAVA - flashing tiles become lava.
local TILE = 10

return function(ctx)
	if ctx.intensity >= 1 then
		ctx:HideProps()
	end
	local cols = math.floor(ctx.size.X / TILE)
	local rows = math.floor(ctx.size.Z / TILE)
	local tiles = {}
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			local pos = Vector3.new(ctx.center.X - cols * TILE / 2 + TILE / 2 + i * TILE, ctx.y, ctx.center.Z - rows * TILE / 2 + TILE / 2 + j * TILE)
			local tile = ctx:Part({
				Size = Vector3.new(TILE - 0.4, 0.2, TILE - 0.4),
				Position = pos + Vector3.new(0, 0.1, 0),
				Color = ((i + j) % 2 == 0) and Color3.fromRGB(90, 90, 110) or Color3.fromRGB(110, 110, 130),
				CanQuery = false,
			})
			table.insert(tiles, { part = tile, pos = pos, base = tile.Color, busy = false })
		end
	end

	local function cycle()
		local fraction = (0.25 + 0.45 * ctx:Progress()) * math.min(ctx.intensity, 1)
		local count = math.floor(#tiles * fraction)
		local chosen = {}
		for _ = 1, count do
			local t = tiles[math.random(1, #tiles)]
			if not t.busy then
				t.busy = true
				table.insert(chosen, t)
			end
		end
		task.spawn(function()
			-- warning flashes
			for f = 1, 6 do
				if not ctx.active then
					return
				end
				for _, t in chosen do
					t.part.Color = f % 2 == 0 and Color3.fromRGB(255, 170, 0) or t.base
					t.part.Material = f % 2 == 0 and Enum.Material.Neon or Enum.Material.SmoothPlastic
				end
				task.wait(0.25)
			end
			local hitboxes = {}
			for _, t in chosen do
				t.part.Color = Color3.fromRGB(255, 60, 0)
				t.part.Material = Enum.Material.Neon
				local hb = ctx:Part({ Size = Vector3.new(TILE - 0.6, 2, TILE - 0.6), Position = t.pos + Vector3.new(0, 1, 0), Transparency = 1 })
				ctx:AddHazard(hb, { damage = 22, cooldown = 0.4, lift = 35 })
				table.insert(hitboxes, hb)
			end
			task.wait(2.5)
			for _, hb in hitboxes do
				hb:Destroy()
			end
			for _, t in chosen do
				if t.part.Parent then
					t.part.Color = t.base
					t.part.Material = Enum.Material.SmoothPlastic
				end
				t.busy = false
			end
		end)
	end
	ctx:Every(function()
		return 3.2 - 0.8 * ctx:Progress()
	end, cycle)
end
