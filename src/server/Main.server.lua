-- Entry point for the server. Builds the map and starts every system.
local Remotes = require(script.Parent.Remotes)
local WorldBuilder = require(script.Parent.WorldBuilder)
local PlayerData = require(script.Parent.PlayerData)
local Monetization = require(script.Parent.Monetization)
local TowerManager = require(script.Parent.TowerManager)
local Leaderboard = require(script.Parent.Leaderboard)

-- Each system starts on its own: if one fails, the others still work and the
-- error is printed in Output (and shown in-game when a button is pressed).
Remotes.Safe("WorldBuilder", WorldBuilder.Build)
Remotes.Safe("PlayerData", PlayerData.Init)
Remotes.Safe("Monetization", Monetization.Init)
Remotes.Safe("TowerManager", TowerManager.Init)
Remotes.Safe("Leaderboard", Leaderboard.Init)

if #Remotes.StartupErrors == 0 then
	print("[Survive Disaster Tower] server ready!")
else
	warn("[Survive Disaster Tower] started with " .. #Remotes.StartupErrors .. " error(s) - see [Startup] lines above")
end
