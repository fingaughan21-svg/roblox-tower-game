-- The in-game HUD: coins, tower progress, round banner, buttons, popups.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)

local player = Players.LocalPlayer
local Hud = {}

local gui: ScreenGui
local ROOF = Config.FloorCount + 1

----------------------------------------------------------------------
-- confetti + floating text
----------------------------------------------------------------------
function Hud.Confetti(amount: number?)
	for _ = 1, amount or 60 do
		local c = UI.new("Frame", {
			Size = UDim2.fromOffset(math.random(8, 16), math.random(10, 20)),
			Position = UDim2.new(math.random(), 0, -0.05, 0),
			BackgroundColor3 = Color3.fromHSV(math.random(), 0.9, 1),
			BorderSizePixel = 0,
			Rotation = math.random(0, 360),
			ZIndex = 20,
			Parent = gui,
		})
		local t = 1.6 + math.random() * 1.4
		UI.Tween(c, t, { Position = UDim2.new(c.Position.X.Scale + (math.random() - 0.5) * 0.3, 0, 1.1, 0), Rotation = c.Rotation + math.random(-540, 540) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(t, function()
			c:Destroy()
		end)
	end
end

function Hud.Floater(text: string, color: Color3, position: UDim2?)
	local label = UI.Label({
		Size = UDim2.fromOffset(220, 50),
		Position = position or UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Text = text,
		TextColor3 = color,
		ZIndex = 15,
		Parent = gui,
	})
	UI.Tween(label, 1.2, { Position = label.Position - UDim2.fromOffset(0, 80), TextTransparency = 1 })
	task.delay(1.2, function()
		label:Destroy()
	end)
end

----------------------------------------------------------------------
function Hud.Init(screen: ScreenGui, shop: any)
	gui = screen

	------------------------------------------------------------------
	-- currency pills (top-left)
	------------------------------------------------------------------
	local function pill(y: number, emoji: string, color: Color3): (Frame, TextLabel)
		local f = UI.new("Frame", { Size = UDim2.fromOffset(210, 50), Position = UDim2.fromOffset(14, y), BackgroundColor3 = Color3.new(1, 1, 1), Parent = gui })
		UI.Corner(25).Parent = f
		UI.Stroke(Color3.fromRGB(20, 10, 40), 3).Parent = f
		UI.Gradient(color:Lerp(Color3.new(1, 1, 1), 0.2), color:Lerp(Color3.new(0, 0, 0), 0.3)).Parent = f
		UI.new("UIScale", { Parent = f })
		UI.Label({ Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(4, 3), Text = emoji, Parent = f })
		local value = UI.Label({ Size = UDim2.new(1, -60, 0.75, 0), Position = UDim2.new(0, 52, 0.125, 0), Text = "0", TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
		return f, value
	end
	local coinPill, coinLabel = pill(14, "🪙", UI.Colors.Gold)
	local _, winsLabel = pill(70, "🏆", UI.Colors.Purple)
	local shieldPill, shieldLabel = pill(126, "🛡️", UI.Colors.Blue)
	shieldPill.Visible = false

	local shownCoins = 0
	local targetCoins = 0
	RunService.RenderStepped:Connect(function(dt)
		if shownCoins ~= targetCoins then
			local diff = targetCoins - shownCoins
			local step = math.max(math.abs(diff) * dt * 8, 1)
			shownCoins = math.abs(diff) <= step and targetCoins or shownCoins + math.sign(diff) * step
			coinLabel.Text = UI.Comma(shownCoins)
		end
	end)

	------------------------------------------------------------------
	-- tower progress bar (left)
	------------------------------------------------------------------
	local bar = UI.new("Frame", { Size = UDim2.new(0, 30, 0.45, 0), Position = UDim2.new(0, 30, 0.58, 0), AnchorPoint = Vector2.new(0, 0.5), BackgroundColor3 = Color3.fromRGB(20, 15, 40), Parent = gui })
	UI.Corner(15).Parent = bar
	UI.Stroke(Color3.fromRGB(255, 255, 255), 2).Parent = bar
	local fill = UI.new("Frame", { Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), Parent = bar })
	UI.Corner(15).Parent = fill
	UI.Gradient(Color3.fromRGB(255, 60, 60), Color3.fromRGB(60, 255, 120), -90).Parent = fill
	for i = 1, Config.FloorCount do
		UI.new("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.fromScale(0, 1 - i / ROOF), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = bar })
	end
	UI.Label({ Size = UDim2.fromOffset(90, 28), Position = UDim2.new(0.5, 0, 0, -6), AnchorPoint = Vector2.new(0.5, 1), Text = "🚁 ROOF", Parent = bar })
	UI.Label({ Size = UDim2.fromOffset(90, 24), Position = UDim2.new(0.5, 0, 1, 6), AnchorPoint = Vector2.new(0.5, 0), Text = "LOBBY", Parent = bar })
	local marker = UI.new("ImageLabel", { Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 6, 1, 0), BackgroundColor3 = UI.Colors.Gold, Parent = bar })
	UI.Corner(22).Parent = marker
	UI.Stroke(Color3.new(1, 1, 1), 3).Parent = marker
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			marker.Image = img
		end
	end)
	local floorTag = UI.Label({ Size = UDim2.fromOffset(110, 26), Position = UDim2.new(1, 54, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = marker })

	local function updateProgress()
		local f = Net.State.floor
		local data = Net.State.data
		local shown = f
		if f == 0 and data then
			shown = math.max((data.Checkpoint or 1) - 1, 0)
		end
		local frac = shown / ROOF
		UI.Tween(fill, 0.6, { Size = UDim2.fromScale(1, frac) }, Enum.EasingStyle.Back)
		UI.Tween(marker, 0.6, { Position = UDim2.new(1, 6, 1 - frac, 0) }, Enum.EasingStyle.Back)
		if f == 0 then
			floorTag.Text = data and ("Saved: F" .. (data.Checkpoint or 1)) or ""
		elseif f >= ROOF then
			floorTag.Text = "ROOF!"
		else
			floorTag.Text = "Floor " .. f
		end
	end

	------------------------------------------------------------------
	-- round banner (top centre)
	------------------------------------------------------------------
	local banner = UI.new("Frame", { Size = UDim2.fromOffset(520, 96), Position = UDim2.new(0.5, 0, 0, 8), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1), Visible = false, Parent = gui })
	UI.Corner(18).Parent = banner
	UI.Stroke(Color3.fromRGB(20, 10, 40), 4).Parent = banner
	local bannerGrad = UI.Gradient(Color3.fromRGB(80, 60, 160), Color3.fromRGB(40, 25, 90))
	bannerGrad.Parent = banner
	local bannerTitle = UI.Label({ Size = UDim2.new(1, -120, 0.5, 0), Position = UDim2.fromOffset(14, 6), Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = banner })
	local bannerSub = UI.Label({ Size = UDim2.new(1, -120, 0.3, 0), Position = UDim2.new(0, 14, 0.58, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 240, 160), Parent = banner })
	local timerCircle = UI.new("Frame", { Size = UDim2.fromOffset(84, 84), Position = UDim2.new(1, -8, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(20, 10, 40), Parent = banner })
	UI.Corner(42).Parent = timerCircle
	UI.Stroke(Color3.new(1, 1, 1), 3).Parent = timerCircle
	local timerLabel = UI.Label({ Size = UDim2.fromScale(0.8, 0.7), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = "", Parent = timerCircle })
	local timerScale = UI.new("UIScale", { Parent = timerCircle })

	-- big centre text (countdowns, disaster names, colour calls)
	local bigText = UI.Label({ Size = UDim2.fromScale(0.8, 0.14), Position = UDim2.fromScale(0.5, 0.32), AnchorPoint = Vector2.new(0.5, 0.5), Text = "", Visible = false, ZIndex = 12, Parent = gui })
	local bigScale = UI.new("UIScale", { Parent = bigText })
	local bigToken = 0
	function Hud.BigText(text: string, color: Color3?, time: number?)
		bigToken += 1
		local token = bigToken
		bigText.Text = text
		bigText.TextColor3 = color or Color3.new(1, 1, 1)
		bigText.TextTransparency = 0
		bigText.Visible = true
		bigScale.Scale = 2.2
		UI.Tween(bigScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(time or 1.6, function()
			if token == bigToken then
				UI.Tween(bigText, 0.3, { TextTransparency = 1 })
				task.wait(0.3)
				if token == bigToken then
					bigText.Visible = false
				end
			end
		end)
	end

	Net.On("Round", function(p)
		local info = Config.Disasters[p.floor]
		if Net.State.floor ~= p.floor or not info then
			return
		end
		banner.Visible = true
		bannerGrad.Color = ColorSequence.new(info.color:Lerp(Color3.new(0, 0, 0), 0.25), info.color:Lerp(Color3.new(0, 0, 0), 0.65))
		if p.phase == "intermission" then
			bannerTitle.Text = string.format("FLOOR %d: %s %s", p.floor, info.emoji, info.name)
			bannerSub.Text = "Get ready! " .. info.tip
			if p.time <= 3 then
				Hud.BigText(tostring(p.time), Color3.fromRGB(255, 230, 0), 0.8)
				UI.Click(1 + (4 - p.time) * 0.15)
			end
		else
			bannerTitle.Text = string.format("%s %s!", info.emoji, info.name)
			bannerSub.Text = string.format("SURVIVE!  (%d still alive)", p.alive or 0)
		end
		timerLabel.Text = tostring(p.time)
		timerLabel.TextColor3 = (p.phase == "disaster" and p.time <= 5) and Color3.fromRGB(255, 80, 80) or Color3.new(1, 1, 1)
		timerScale.Scale = 1.25
		UI.Tween(timerScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	Net.On("DisasterStart", function(p)
		local info = Config.Disasters[p.floor]
		if info then
			Hud.BigText(info.emoji .. " " .. info.name .. "! " .. info.emoji, info.color, 2.2)
		end
	end)
	Net.On("Fx", function(p)
		if p.name == "Banner" then
			Hud.BigText(p.data.text, p.data.color, p.data.time or 1.8)
		elseif p.name == "CoinPickup" then
			Hud.Floater("+🪙", UI.Colors.Gold, UDim2.fromScale(0.5, 0.6))
		end
	end)

	------------------------------------------------------------------
	-- side buttons (right)
	------------------------------------------------------------------
	local side = UI.new("Frame", { Size = UDim2.fromOffset(130, 300), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundTransparency = 1, Parent = gui })
	UI.new("UIListLayout", { Padding = UDim.new(0, 10), Parent = side })
	local dailyBtn
	for _, def in {
		{ "🛒 SHOP", UI.Colors.Green, shop.OpenShop },
		{ "💎 STORE", UI.Colors.Pink, shop.OpenStore },
		{ "🎁 DAILY", UI.Colors.Blue, shop.OpenDaily },
		{ "🎟️ CODES", UI.Colors.Purple, shop.OpenCodes },
	} do
		local b = UI.Button({ text = def[1], color = def[2], size = UDim2.fromOffset(130, 56), parent = side, onClick = def[3] })
		if def[1] == "🎁 DAILY" then
			dailyBtn = b
		end
	end
	-- "!" badge when the daily reward is ready
	local badge = UI.Label({ Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0, -8, 0, -8), BackgroundTransparency = 0, BackgroundColor3 = UI.Colors.Red, Text = "!", Visible = false, Parent = dailyBtn })
	UI.Corner(15).Parent = badge

	------------------------------------------------------------------
	-- bottom: PLAY button (lobby) / LOBBY + SKIP + SHIELD (tower)
	------------------------------------------------------------------
	local playBtn = UI.Button({
		text = "▶ PLAY",
		color = UI.Colors.Green,
		size = UDim2.fromOffset(280, 80),
		position = UDim2.new(0.5, 0, 1, -24),
		anchor = Vector2.new(0.5, 1),
		parent = gui,
		onClick = function()
			Net.Request("EnterTower")
		end,
	})
	local playScale = playBtn:FindFirstChildOfClass("UIScale") :: UIScale
	task.spawn(function()
		-- attention-grabbing pulse
		while true do
			if playBtn.Visible then
				UI.Tween(playScale, 0.5, { Scale = 1.08 }, Enum.EasingStyle.Sine)
				task.wait(0.5)
				UI.Tween(playScale, 0.5, { Scale = 1 }, Enum.EasingStyle.Sine)
			end
			task.wait(0.5)
		end
	end)

	local towerBar = UI.new("Frame", { Size = UDim2.fromOffset(470, 60), Position = UDim2.new(0.5, 0, 1, -20), AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Visible = false, Parent = gui })
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), Parent = towerBar })
	UI.Button({ text = "🏠 LOBBY", color = UI.Colors.Red, size = UDim2.fromOffset(140, 56), parent = towerBar, onClick = function()
		Net.Request("ReturnLobby")
	end })
	UI.Button({ text = "⏭️ SKIP", color = UI.Colors.Gold, size = UDim2.fromOffset(140, 56), parent = towerBar, onClick = function()
		Net.Request("Purchase", "SkipFloor")
	end })
	UI.Button({ text = "🛡️ SHIELD", color = UI.Colors.Blue, size = UDim2.fromOffset(150, 56), parent = towerBar, onClick = function()
		Net.Request("Purchase", "Shield")
	end })

	local function updateLocation()
		local f = Net.State.floor
		playBtn.Visible = f == 0
		towerBar.Visible = f > 0 and f < ROOF
		if f == 0 or f >= ROOF then
			banner.Visible = false
		end
		local data = Net.State.data
		if data then
			local cp = data.Checkpoint or 1
			UI.SetText(playBtn, cp > 1 and ("▶ PLAY  (Floor " .. math.min(cp, ROOF) .. ")") or "▶ PLAY")
		end
		updateProgress()
	end
	Net.On("Location", function(p)
		updateLocation()
		if p.floor >= ROOF then
			Hud.BigText("🎉 THE ROOF! Use the RADIO! 📻", Color3.fromRGB(120, 255, 120), 3)
			Hud.Confetti(80)
		end
	end)

	local function updateData()
		local data = Net.State.data
		if not data then
			return
		end
		targetCoins = data.Coins
		winsLabel.Text = UI.Comma(data.Wins)
		shieldPill.Visible = (data.Shields or 0) > 0
		shieldLabel.Text = "x" .. tostring(data.Shields or 0)
		badge.Visible = (data.ServerTime or 0) - (data.LastDaily or 0) >= Config.DailyCooldown
		updateLocation()
	end
	Net.On("Data", updateData)

	Net.On("CoinsGained", function(amount)
		if amount > 0 then
			local scale = coinPill:FindFirstChildOfClass("UIScale") :: UIScale
			scale.Scale = 1.25
			UI.Tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
			Hud.Floater("+" .. UI.Comma(amount) .. " 🪙", UI.Colors.Gold, UDim2.fromOffset(240, 40))
		end
	end)

	------------------------------------------------------------------
	-- notifications
	------------------------------------------------------------------
	local notes = UI.new("Frame", { Size = UDim2.fromOffset(520, 300), Position = UDim2.new(0.5, 0, 0, 112), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Parent = gui })
	UI.new("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = notes })
	Net.On("Notify", function(p)
		local note = UI.Label({ Size = UDim2.fromOffset(500, 34), Text = p.text, TextColor3 = p.color or Color3.new(1, 1, 1), BackgroundTransparency = 0.35, BackgroundColor3 = Color3.fromRGB(20, 10, 40), Parent = notes })
		UI.Corner(10).Parent = note
		task.delay(3.5, function()
			UI.Tween(note, 0.4, { TextTransparency = 1, BackgroundTransparency = 1 })
			task.wait(0.4)
			note:Destroy()
		end)
	end)
	Net.On("Celebrate", function(p)
		Hud.BigText(p.text, UI.Colors.Gold, 2.5)
		Hud.Confetti(100)
	end)

	------------------------------------------------------------------
	-- floor cleared popup
	------------------------------------------------------------------
	Net.On("FloorCleared", function(p)
		local nextInfo = Config.Disasters[p.nextFloor]
		Hud.BigText("✅ FLOOR " .. p.floor .. " CLEARED!", UI.Colors.Green, 2.2)
		Hud.Confetti(50)
		if p.coins > 0 then
			Hud.Floater("+" .. p.coins .. " 🪙", UI.Colors.Gold, UDim2.fromScale(0.5, 0.42))
		end
		task.delay(2.4, function()
			if nextInfo then
				Hud.BigText("NEXT: " .. nextInfo.emoji .. " " .. nextInfo.name, nextInfo.color, 2)
			end
		end)
	end)

	------------------------------------------------------------------
	-- death screen
	------------------------------------------------------------------
	local death = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(120, 0, 0), BackgroundTransparency = 0.5, Visible = false, ZIndex = 8, Parent = gui })
	local deathTitle = UI.Label({ Size = UDim2.fromScale(0.8, 0.12), Position = UDim2.fromScale(0.5, 0.3), AnchorPoint = Vector2.new(0.5, 0.5), Text = "", ZIndex = 9, Parent = death })
	UI.Label({ Size = UDim2.fromScale(0.6, 0.06), Position = UDim2.fromScale(0.5, 0.42), AnchorPoint = Vector2.new(0.5, 0.5), Text = "Respawning on your floor... try again!", ZIndex = 9, Parent = death })
	local reviveBtn = UI.Button({
		text = "💖 REVIVE HERE",
		color = UI.Colors.Pink,
		size = UDim2.fromOffset(260, 70),
		position = UDim2.fromScale(0.5, 0.56),
		anchor = Vector2.new(0.5, 0.5),
		parent = death,
		onClick = function()
			Net.Request("Purchase", "Revive")
		end,
	})
	reviveBtn.ZIndex = 9
	local skipBtn = UI.Button({
		text = "⏭️ SKIP THIS FLOOR",
		color = UI.Colors.Gold,
		size = UDim2.fromOffset(260, 56),
		position = UDim2.fromScale(0.5, 0.68),
		anchor = Vector2.new(0.5, 0.5),
		parent = death,
		onClick = function()
			Net.Request("Purchase", "SkipFloor")
			death.Visible = false
		end,
	})
	skipBtn.ZIndex = 9
	Net.On("Died", function(p)
		deathTitle.Text = "💀 " .. p.message
		reviveBtn.Visible = p.canRevive
		death.Visible = true
		task.delay(Players.RespawnTime + 4, function()
			death.Visible = false
		end)
	end)
	player.CharacterAdded:Connect(function()
		task.delay(0.6, function()
			death.Visible = false
		end)
	end)

	------------------------------------------------------------------
	-- escape celebration
	------------------------------------------------------------------
	Net.On("Escaped", function(p)
		Hud.BigText("🚁 RESCUED! YOU ESCAPED! 🚁", UI.Colors.Gold, 4)
		Hud.Confetti(150)
		task.delay(1.5, function()
			Hud.Floater("+" .. UI.Comma(p.coins) .. " 🪙", UI.Colors.Gold, UDim2.fromScale(0.5, 0.45))
			Hud.Floater("🏆 Wins: " .. p.wins, UI.Colors.Purple, UDim2.fromScale(0.5, 0.52))
		end)
		task.delay(4.5, function()
			Hud.BigText("Climb again for more coins & glory!", Color3.fromRGB(120, 255, 200), 3)
			Hud.Confetti(60)
		end)
	end)

	updateLocation()
end

return Hud
