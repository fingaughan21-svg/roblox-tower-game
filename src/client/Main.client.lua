-- Client entry point: builds the UI and hooks up effects.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(script.Parent.Net)
local UI = require(script.Parent.UI)
local Shop = require(script.Parent.Shop)
local Hud = require(script.Parent.Hud)
local Effects = require(script.Parent.Effects)

local player = Players.LocalPlayer

local screen = UI.new("ScreenGui", {
	Name = "DisasterTowerUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})

local shop = Shop.Init(screen)
Hud.Init(screen, shop)
Effects.Init(screen, shop)

-- first data load
local data = Net.Request("GetData")
if data and data.Coins then
	Net.State.data = data
	Net.Emit("Data", data)
	Net.Emit("Location", { floor = 0 })
	task.delay(1, function()
		Hud.BigText("SURVIVE DISASTER TOWER!", UI.Colors.Gold, 3)
		Hud.Confetti(60)
	end)
	-- bring players back every day: pop the daily window if a reward is waiting
	if data.ServerTime - data.LastDaily >= Config.DailyCooldown then
		task.delay(4, shop.OpenDaily)
	end
end
