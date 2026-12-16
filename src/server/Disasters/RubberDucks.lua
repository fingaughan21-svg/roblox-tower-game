-- Floor 7: rubber ducks rain down, blink red... and EXPLODE.
local RunService = game:GetService("RunService")

return function(ctx)
	local function spawnDuck()
		local plr = math.random() < 0.6 and ctx:RandomParticipant()
		local root = plr and ctx:RootOf(plr)
		local pos = root and Vector3.new(root.Position.X + math.random(-6, 6), ctx.y, root.Position.Z + math.random(-6, 6)) or ctx:RandomPoint()
		if not ctx:InArena(pos) then
			pos = ctx:RandomPoint()
		end
		local s = 1 + math.random() * 0.6
		local model = Instance.new("Model")
		model.Name = "Duck"
		model.Parent = ctx.folder
		local yellow = Color3.fromRGB(255, 220, 30)
		local body = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(4, 3.4, 5) * s, Color = yellow, Parent = model })
		local head = ctx:Part({ Shape = Enum.PartType.Ball, Size = Vector3.new(2.8, 2.8, 2.8) * s, Color = yellow, Parent = model })
		local beak = ctx:Part({ Size = Vector3.new(1.4, 0.6, 1.2) * s, Color = Color3.fromRGB(255, 120, 0), Parent = model })
		local yaw = CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
		local base = CFrame.new(pos + Vector3.new(0, 30, 0)) * yaw
		body.CFrame = base * CFrame.new(0, 1.7 * s, 0)
		head.CFrame = base * CFrame.new(0, 4 * s, -1.4 * s)
		beak.CFrame = base * CFrame.new(0, 3.8 * s, -3 * s)
		model.PrimaryPart = body
		-- fall
		local fallStart = os.clock()
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local t = math.min((os.clock() - fallStart) / 0.6, 1)
			if not model.Parent then
				conn:Disconnect()
				return
			end
			model:PivotTo(base:Lerp(CFrame.new(pos) * yaw, t * t) * CFrame.new(0, 1.7 * s, 0))
			if t >= 1 then
				conn:Disconnect()
			end
		end)
		ctx:Warn(pos, 10, 2.8, Color3.fromRGB(255, 200, 0))
		-- blink faster and faster, then boom
		task.spawn(function()
			task.wait(0.7)
			local blinks = 10
			for i = 1, blinks do
				if not ctx.active or not model.Parent then
					return
				end
				local red = i % 2 == 0
				body.Color = red and Color3.fromRGB(255, 30, 30) or yellow
				head.Color = body.Color
				task.wait(0.22 - i * 0.012)
			end
			if ctx.active and model.Parent then
				ctx:Explode(pos + Vector3.new(0, 2, 0), 10, 45, Color3.fromRGB(255, 220, 40))
				model:Destroy()
			end
		end)
	end
	ctx:Every(function()
		return (1.3 - 0.8 * ctx:Progress()) / ctx.intensity
	end, spawnDuck)
end
