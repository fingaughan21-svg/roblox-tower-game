-- Global "Top Escapers" board in the lobby (OrderedDataStore of wins).
local Players = game:GetService("Players")

local PlayerData = require(script.Parent.PlayerData)
local WorldBuilder = require(script.Parent.WorldBuilder)

local Leaderboard = {}

local nameCache: { [number]: string } = {}
local function nameOf(userId: number): string
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = ok and name or ("Player " .. userId)
	nameCache[userId] = result
	return result
end

local MEDALS = { "🥇", "🥈", "🥉" }
local ROW_COLORS = { Color3.fromRGB(150, 100, 0), Color3.fromRGB(95, 95, 105), Color3.fromRGB(140, 70, 30) }

local function render(entries: { { name: string, wins: number } })
	local list = WorldBuilder.Leaderboard
	if not list then
		return
	end
	for _, c in list:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	for i = 1, 10 do
		local e = entries[i]
		local row = Instance.new("TextLabel")
		row.LayoutOrder = i
		row.Size = UDim2.fromScale(1, 0.09)
		row.BackgroundColor3 = i % 2 == 0 and Color3.fromRGB(225, 203, 155) or Color3.fromRGB(236, 216, 170)
		row.Font = Enum.Font.Fantasy
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = ROW_COLORS[i] or Color3.fromRGB(60, 35, 20)
		row.Text = e and string.format("  %s #%d  %s  -  %d 🏆", MEDALS[i] or "", i, e.name, e.wins) or string.format("  #%d  ---", i)
		row.Parent = list
	end
end

local function refresh()
	local entries = {}
	local store = PlayerData.WinsStore
	if store then
		local ok, pages = pcall(function()
			return store:GetSortedAsync(false, 10)
		end)
		if ok and pages then
			for _, item in pages:GetCurrentPage() do
				table.insert(entries, { name = nameOf(tonumber(item.key) or 0), wins = item.value })
			end
		end
	end
	if #entries == 0 then
		-- fallback (e.g. Studio without API access): show players in this server
		for _, plr in Players:GetPlayers() do
			table.insert(entries, { name = plr.DisplayName, wins = plr:GetAttribute("Wins") or 0 })
		end
		table.sort(entries, function(a, b)
			return a.wins > b.wins
		end)
	end
	render(entries)
end

function Leaderboard.Init()
	task.spawn(function()
		while true do
			pcall(refresh)
			task.wait(60)
		end
	end)
end

return Leaderboard
