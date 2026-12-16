-- Floor 17: disco colour drop. Stand on the colour that's called or fall into lava!
local COLORS = {
	{ name = "RED", color = Color3.fromRGB(255, 40, 40) },
	{ name = "BLUE", color = Color3.fromRGB(40, 120, 255) },
	{ name = "GREEN", color = Color3.fromRGB(40, 230, 60) },
	{ name = "YELLOW", color = Color3.fromRGB(255, 230, 0) },
	{ name = "PINK", color = Color3.fromRGB(255, 80, 220) },
}
local TILE = 10
local LIFT = 7

return function(ctx)
	ctx:HideProps()
	ctx:Fx("Weather", { kind = "Disco" })
	local floor = ctx.floor.arenaFloor
	floor.Material = Enum.Material.Neon
	floor.Color = Color3.fromRGB(255, 80, 0)
	-- deadly lava under the dance floor (switched on after everyone is lifted up)
	local lava = ctx:Part({ Size = Vector3.new(ctx.size.X, 3, ctx.size.Z), Position = Vector3.new(ctx.center.X, ctx.y + 1.5, ctx.center.Z), Transparency = 1 })

	local cols = math.floor(ctx.size.X / TILE)
	local rows = math.floor(ctx.size.Z / TILE)
	local tiles = {}
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			local pos = Vector3.new(ctx.center.X - cols * TILE / 2 + TILE / 2 + i * TILE, ctx.y + LIFT, ctx.center.Z - rows * TILE / 2 + TILE / 2 + j * TILE)
			local tile = ctx:Part({ Size = Vector3.new(TILE, 1, TILE), Position = pos, Material = Enum.Material.Neon, CanCollide = true })
			table.insert(tiles, { part = tile, idx = 1 })
		end
	end
	local function shuffle()
		for _, t in tiles do
			t.idx = math.random(1, #COLORS)
			t.part.Color = COLORS[t.idx].color
			t.part.Transparency = 0
			t.part.CanCollide = true
		end
	end
	shuffle()
	-- lift everyone onto the dance floor
	for _, plr in ctx:Participants() do
		local char = plr.Character
		if char then
			char:PivotTo(char:GetPivot() + Vector3.new(0, LIFT + 2, 0))
		end
	end
	ctx:Delay(1.5, function()
		ctx:AddHazard(lava, { damage = 100, cooldown = 0.3 })
	end)

	task.spawn(function()
		task.wait(2)
		while ctx.active do
			local pick = math.random(1, #COLORS)
			local c = COLORS[pick]
			local think = math.max(4 - 2.2 * ctx:Progress(), 1.6)
			ctx:Fx("Banner", { text = "🪩 GET ON " .. c.name .. "! 🪩", color = c.color, time = think })
			task.wait(think)
			if not ctx.active then
				break
			end
			for _, t in tiles do
				if t.idx ~= pick then
					t.part.Transparency = 0.9
					t.part.CanCollide = false
				end
			end
			task.wait(2.5)
			if not ctx.active then
				break
			end
			shuffle()
			task.wait(1)
		end
	end)
end
