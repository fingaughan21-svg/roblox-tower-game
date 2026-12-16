-- Shop windows: coin shop (trails + upgrades), Robux store, daily reward, codes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local UI = require(script.Parent.UI)
local Net = require(script.Parent.Net)

local Shop = {}

local function grid(parent: Instance, cellSize: UDim2): ScrollingFrame
	local scroll = UI.new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = parent,
	})
	UI.new("UIGridLayout", { CellSize = cellSize, CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
	UI.new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), Parent = scroll })
	return scroll
end

local function card(parent: Instance, color: Color3, order: number): Frame
	local c = UI.new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), LayoutOrder = order, Parent = parent })
	UI.Corner(16).Parent = c
	UI.Stroke(Color3.fromRGB(15, 5, 30), 3).Parent = c
	UI.Gradient(color:Lerp(Color3.new(1, 1, 1), 0.15), color:Lerp(Color3.new(0, 0, 0), 0.45)).Parent = c
	return c
end

function Shop.Init(gui: ScreenGui)
	local api = {}

	------------------------------------------------------------------
	-- COIN SHOP
	------------------------------------------------------------------
	local shopWin, shopContent = UI.Window(gui, "🛒 COIN SHOP", UI.Colors.Green, UDim2.fromScale(0.62, 0.7))
	local tabs = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, Parent = shopContent })
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), Parent = tabs })
	local pages = UI.new("Frame", { Size = UDim2.new(1, 0, 1, -58), Position = UDim2.fromOffset(0, 58), BackgroundTransparency = 1, Parent = shopContent })
	local trailPage = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = pages })
	local upgradePage = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = pages })
	UI.Button({ text = "✨ TRAILS", color = UI.Colors.Pink, size = UDim2.fromOffset(170, 46), parent = tabs, onClick = function()
		trailPage.Visible = true
		upgradePage.Visible = false
	end })
	UI.Button({ text = "💪 UPGRADES", color = UI.Colors.Blue, size = UDim2.fromOffset(190, 46), parent = tabs, onClick = function()
		trailPage.Visible = false
		upgradePage.Visible = true
	end })

	-- trails
	local trailGrid = grid(trailPage, UDim2.fromOffset(160, 190))
	local trailButtons = {}
	for i, t in Config.Trails do
		local c = card(trailGrid, t.colors[1], i)
		-- colour preview bar
		local preview = UI.new("Frame", { Size = UDim2.new(0.85, 0, 0, 26), Position = UDim2.new(0.5, 0, 0, 14), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.new(1, 1, 1), Parent = c })
		UI.Corner(13).Parent = preview
		local kps = {}
		for j, col in t.colors do
			table.insert(kps, ColorSequenceKeypoint.new(#t.colors == 1 and 0 or (j - 1) / (#t.colors - 1), col))
		end
		if #kps == 1 then
			table.insert(kps, ColorSequenceKeypoint.new(1, t.colors[1]))
		end
		UI.new("UIGradient", { Color = ColorSequence.new(kps), Parent = preview })
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 34), Position = UDim2.new(0.5, 0, 0, 50), AnchorPoint = Vector2.new(0.5, 0), Text = t.name, Parent = c })
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 26), Position = UDim2.new(0.5, 0, 0, 88), AnchorPoint = Vector2.new(0.5, 0), Text = t.pass and "💎 Game Pass" or ("🪙 " .. UI.Comma(t.price)), TextColor3 = UI.Colors.Gold, Parent = c })
		local btn = UI.Button({
			text = "BUY",
			color = UI.Colors.Green,
			size = UDim2.new(0.85, 0, 0, 44),
			position = UDim2.new(0.5, 0, 1, -12),
			anchor = Vector2.new(0.5, 1),
			parent = c,
			onClick = function()
				local data = Net.State.data
				if not data then
					return
				end
				if data.Trails[t.key] then
					Net.Request("EquipTrail", data.EquippedTrail == t.key and "" or t.key)
				elseif t.pass then
					Net.Request("Purchase", t.pass)
				else
					Net.Request("BuyTrail", t.key)
				end
			end,
		})
		trailButtons[t.key] = btn
	end

	-- upgrades
	local upGrid = grid(upgradePage, UDim2.fromOffset(200, 220))
	local upgradeRefs = {}
	for i, u in Config.Upgrades do
		local c = card(upGrid, UI.Colors.Blue, i)
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 50), Position = UDim2.new(0.5, 0, 0, 8), AnchorPoint = Vector2.new(0.5, 0), Text = u.emoji, Parent = c })
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 30), Position = UDim2.new(0.5, 0, 0, 58), AnchorPoint = Vector2.new(0.5, 0), Text = u.name, Parent = c })
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 22), Position = UDim2.new(0.5, 0, 0, 90), AnchorPoint = Vector2.new(0.5, 0), Text = u.desc, TextColor3 = Color3.fromRGB(200, 230, 255), Parent = c })
		local lvl = UI.Label({ Size = UDim2.new(0.9, 0, 0, 26), Position = UDim2.new(0.5, 0, 0, 116), AnchorPoint = Vector2.new(0.5, 0), Text = "", TextColor3 = UI.Colors.Gold, Parent = c })
		local btn = UI.Button({
			text = "",
			color = UI.Colors.Green,
			size = UDim2.new(0.85, 0, 0, 48),
			position = UDim2.new(0.5, 0, 1, -12),
			anchor = Vector2.new(0.5, 1),
			parent = c,
			onClick = function()
				Net.Request("BuyUpgrade", u.key)
			end,
		})
		upgradeRefs[u.key] = { level = lvl, btn = btn, info = u }
	end

	local function refreshShop()
		local data = Net.State.data
		if not data then
			return
		end
		for key, btn in trailButtons do
			local owned = data.Trails[key]
			if owned then
				UI.SetText(btn, data.EquippedTrail == key and "✅ EQUIPPED" or "EQUIP")
			else
				UI.SetText(btn, "BUY")
			end
		end
		for key, ref in upgradeRefs do
			local level = data.Upgrades[key] or 0
			ref.level.Text = string.rep("★", level) .. string.rep("☆", ref.info.maxLevel - level)
			if level >= ref.info.maxLevel then
				UI.SetText(ref.btn, "MAXED!")
			else
				UI.SetText(ref.btn, "🪙 " .. UI.Comma(Config.UpgradeCost(ref.info, level)))
			end
		end
	end
	Net.On("Data", refreshShop)

	------------------------------------------------------------------
	-- ROBUX STORE
	------------------------------------------------------------------
	local storeWin, storeContent = UI.Window(gui, "💎 STORE", UI.Colors.Pink, UDim2.fromScale(0.66, 0.74))
	local storeGrid = grid(storeContent, UDim2.fromOffset(200, 230))
	local passButtons = {}
	local order = 0
	local function storeCard(item: any, isPass: boolean)
		order += 1
		local c = card(storeGrid, isPass and UI.Colors.Purple or UI.Colors.Pink, order)
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 56), Position = UDim2.new(0.5, 0, 0, 6), AnchorPoint = Vector2.new(0.5, 0), Text = item.emoji, Parent = c })
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 30), Position = UDim2.new(0.5, 0, 0, 62), AnchorPoint = Vector2.new(0.5, 0), Text = item.name, Parent = c })
		UI.Label({ Size = UDim2.new(0.9, 0, 0, 56), Position = UDim2.new(0.5, 0, 0, 94), AnchorPoint = Vector2.new(0.5, 0), Text = item.desc, TextColor3 = Color3.fromRGB(230, 220, 255), TextWrapped = true, Parent = c })
		local btn = UI.Button({
			text = "R$ " .. item.price,
			color = UI.Colors.Green,
			size = UDim2.new(0.85, 0, 0, 48),
			position = UDim2.new(0.5, 0, 1, -12),
			anchor = Vector2.new(0.5, 1),
			parent = c,
			onClick = function()
				Net.Request("Purchase", item.key)
			end,
		})
		if isPass then
			passButtons[item.key] = { btn = btn, price = item.price }
			-- "BEST" ribbon on VIP
			if item.key == "VIP" then
				local ribbon = UI.Label({ Size = UDim2.fromOffset(90, 28), Position = UDim2.new(1, 8, 0, -8), AnchorPoint = Vector2.new(1, 0), BackgroundTransparency = 0, BackgroundColor3 = UI.Colors.Red, Text = "🔥 HOT!", Rotation = 12, Parent = c })
				UI.Corner(8).Parent = ribbon
			end
		end
	end
	for _, pass in Config.GamePasses do
		storeCard(pass, true)
	end
	for _, product in Config.Products do
		storeCard(product, false)
	end
	Net.On("Data", function(data)
		for key, ref in passButtons do
			UI.SetText(ref.btn, data.Passes[key] and "✅ OWNED" or ("R$ " .. ref.price))
		end
	end)

	------------------------------------------------------------------
	-- DAILY REWARD
	------------------------------------------------------------------
	local dailyWin, dailyContent = UI.Window(gui, "🎁 DAILY REWARD", UI.Colors.Blue, UDim2.fromScale(0.6, 0.5))
	local dayRow = UI.new("Frame", { Size = UDim2.new(1, 0, 0.55, 0), BackgroundTransparency = 1, Parent = dailyContent })
	UI.new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), Parent = dayRow })
	local dayCards = {}
	for d, amount in Config.DailyRewards do
		local c = card(dayRow, d == #Config.DailyRewards and UI.Colors.Gold or UI.Colors.Blue, d)
		c.Size = UDim2.new(1 / #Config.DailyRewards, -8, 1, 0)
		UI.Label({ Size = UDim2.fromScale(0.9, 0.28), Position = UDim2.fromScale(0.5, 0.05), AnchorPoint = Vector2.new(0.5, 0), Text = "Day " .. d, Parent = c })
		UI.Label({ Size = UDim2.fromScale(0.9, 0.3), Position = UDim2.fromScale(0.5, 0.36), AnchorPoint = Vector2.new(0.5, 0), Text = d == #Config.DailyRewards and "💰" or "🪙", Parent = c })
		UI.Label({ Size = UDim2.fromScale(0.9, 0.26), Position = UDim2.fromScale(0.5, 0.7), AnchorPoint = Vector2.new(0.5, 0), Text = tostring(amount), TextColor3 = UI.Colors.Gold, Parent = c })
		dayCards[d] = c
	end
	local dailyStatus = UI.Label({ Size = UDim2.new(1, 0, 0.13, 0), Position = UDim2.fromScale(0, 0.6), Text = "", Parent = dailyContent })
	local claimBtn = UI.Button({
		text = "CLAIM!",
		color = UI.Colors.Green,
		size = UDim2.fromOffset(240, 60),
		position = UDim2.fromScale(0.5, 0.98),
		anchor = Vector2.new(0.5, 1),
		parent = dailyContent,
		onClick = function()
			local r = Net.Request("ClaimDaily")
			if r.ok then
				Net.Emit("Celebrate", { text = "🎁 +" .. (r.amount or 0) .. " COINS!" })
			end
		end,
	})
	local function refreshDaily()
		local data = Net.State.data
		if not data then
			return
		end
		local ready = data.ServerTime - data.LastDaily >= Config.DailyCooldown
		local streak = data.DailyStreak
		if data.ServerTime - data.LastDaily > 48 * 3600 then
			streak = 0
		end
		local nextDay = math.min(streak + (ready and 1 or 0), #Config.DailyRewards)
		for d, c in dayCards do
			local stroke = c:FindFirstChildOfClass("UIStroke") :: UIStroke
			stroke.Color = d == nextDay and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(15, 5, 30)
			stroke.Thickness = d == nextDay and 5 or 3
		end
		if ready then
			dailyStatus.Text = "Your reward is ready! Come back every day for bigger prizes!"
			UI.SetText(claimBtn, "CLAIM!")
		else
			local left = Config.DailyCooldown - (data.ServerTime - data.LastDaily)
			dailyStatus.Text = string.format("Next reward in %dh %dm - streak: %d day(s)", left // 3600, (left % 3600) // 60, streak)
			UI.SetText(claimBtn, "COME BACK SOON")
		end
	end
	Net.On("Data", refreshDaily)

	------------------------------------------------------------------
	-- CODES
	------------------------------------------------------------------
	local codesWin, codesContent = UI.Window(gui, "🎟️ CODES", UI.Colors.Purple, UDim2.fromOffset(460, 300))
	UI.Label({ Size = UDim2.new(1, 0, 0, 40), Text = "Enter a code for free coins!", Parent = codesContent })
	local box = UI.new("TextBox", {
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.fromOffset(0, 54),
		BackgroundColor3 = Color3.fromRGB(240, 240, 255),
		Font = UI.Font,
		TextScaled = true,
		PlaceholderText = "Type code here...",
		Text = "",
		TextColor3 = Color3.fromRGB(40, 20, 80),
		ClearTextOnFocus = false,
		Parent = codesContent,
	})
	UI.Corner(12).Parent = box
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10), Parent = box })
	UI.Button({
		text = "REDEEM",
		color = UI.Colors.Green,
		size = UDim2.fromOffset(220, 56),
		position = UDim2.new(0.5, 0, 1, -6),
		anchor = Vector2.new(0.5, 1),
		parent = codesContent,
		onClick = function()
			local r = Net.Request("RedeemCode", box.Text)
			if r.ok then
				box.Text = ""
				Net.Emit("Celebrate", { text = "🎟️ CODE REDEEMED!" })
			end
		end,
	})

	------------------------------------------------------------------
	api.OpenShop = function()
		refreshShop()
		UI.Toggle(shopWin)
	end
	api.OpenStore = function()
		UI.Toggle(storeWin)
	end
	api.OpenDaily = function()
		refreshDaily()
		UI.Toggle(dailyWin)
	end
	api.OpenCodes = function()
		UI.Toggle(codesWin)
	end
	api.dailyWin = dailyWin
	return api
end

return Shop
