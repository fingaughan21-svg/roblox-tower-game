-- Game passes and developer products (Robux purchases).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local PlayerData = require(script.Parent.PlayerData)

local Monetization = {}

-- Other systems register what a product does: handler(player) -> boolean (granted?)
local productHandlers: { [string]: (Player) -> boolean } = {}

function Monetization.OnProduct(key: string, fn: (Player) -> boolean)
	productHandlers[key] = fn
end

local function passByKey(key: string)
	for _, p in Config.GamePasses do
		if p.key == key then
			return p
		end
	end
	return nil
end

local function productByKey(key: string)
	for _, p in Config.Products do
		if p.key == key then
			return p
		end
	end
	return nil
end

local function productById(id: number)
	for _, p in Config.Products do
		if p.id == id and id ~= 0 then
			return p
		end
	end
	return nil
end

local function grantProduct(player: Player, key: string): boolean
	local info = productByKey(key)
	if not info then
		return false
	end
	if info.coins then
		PlayerData.AddCoins(player, info.coins, false)
		Remotes.Notify(player, "Thanks! +" .. info.coins .. " coins!", Color3.fromRGB(255, 215, 0))
		return true
	end
	local handler = productHandlers[key]
	if handler then
		return handler(player)
	end
	return false
end

function Monetization.Init()
	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local info = productById(receipt.ProductId)
		if not info then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, granted = pcall(grantProduct, player, info.key)
		if ok and granted then
			PlayerData.Save(player)
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for _, pass in Config.GamePasses do
			if pass.id == passId then
				PlayerData.GrantPass(player, pass.key)
				Remotes.Notify(player, "You got " .. pass.name .. "! " .. pass.emoji, Color3.fromRGB(255, 215, 0))
				Remotes.Fire(player, "Celebrate", { text = pass.name .. " UNLOCKED!" })
			end
		end
	end)

	-- Client asks to buy something by key
	Remotes.Handle("Purchase", function(player, key)
		if typeof(key) ~= "string" then
			return { ok = false }
		end
		local pass = passByKey(key)
		if pass then
			if PlayerData.HasPass(player, key) then
				return { ok = false, msg = "You already own this!" }
			end
			if pass.id == 0 then
				if RunService:IsStudio() then
					PlayerData.GrantPass(player, key)
					Remotes.Fire(player, "Celebrate", { text = pass.name .. " UNLOCKED!" })
					return { ok = true, msg = "[Studio test] Granted " .. pass.name }
				end
				return { ok = false, msg = "Coming soon!" }
			end
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
			return { ok = true }
		end
		local product = productByKey(key)
		if product then
			if product.id == 0 then
				if RunService:IsStudio() then
					local granted = grantProduct(player, key)
					return { ok = granted, msg = granted and "[Studio test] Granted " .. product.name or "Can't use that right now" }
				end
				return { ok = false, msg = "Coming soon!" }
			end
			MarketplaceService:PromptProductPurchase(player, product.id)
			return { ok = true }
		end
		return { ok = false, msg = "Unknown item" }
	end)
end

return Monetization
