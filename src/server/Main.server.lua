-- Entry point for the server. Builds the map and starts every system.
local Remotes = require(script.Parent.Remotes)
local WorldBuilder = require(script.Parent.WorldBuilder)
local PlayerData = require(script.Parent.PlayerData)
local Monetization = require(script.Parent.Monetization)
local TowerManager = require(script.Parent.TowerManager)
local Leaderboard = require(script.Parent.Leaderboard)

local _ = Remotes
WorldBuilder.Build()
PlayerData.Init()
Monetization.Init()
TowerManager.Init()
Leaderboard.Init()

print("[Survive Disaster Tower] server ready!")
