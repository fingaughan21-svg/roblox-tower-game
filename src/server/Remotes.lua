-- Creates the RemoteEvents/RemoteFunctions the client talks to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local folder = Instance.new("Folder")
folder.Name = "Remotes"

local gameEvent = Instance.new("RemoteEvent")
gameEvent.Name = "GameEvent" -- server -> client: (eventName, payload)
gameEvent.Parent = folder

local request = Instance.new("RemoteFunction")
request.Name = "Request" -- client -> server: (action, arg) -> result table
request.Parent = folder

local clientFx = Instance.new("RemoteEvent")
clientFx.Name = "ClientReady" -- client -> server once UI is loaded
clientFx.Parent = folder

folder.Parent = ReplicatedStorage

Remotes.GameEvent = gameEvent
Remotes.Request = request
Remotes.ClientReady = clientFx

local handlers: { [string]: (Player, any) -> any } = {}

-- Startup errors are collected here and shown to players, so a problem is
-- visible in-game instead of silently breaking buttons.
Remotes.StartupErrors = {} :: { string }

function Remotes.Safe(label: string, fn: () -> ()): boolean
	local ok, err = pcall(fn)
	if not ok then
		local msg = label .. ": " .. tostring(err)
		table.insert(Remotes.StartupErrors, msg)
		warn("[Startup] FAILED " .. msg)
	end
	return ok
end

function Remotes.Handle(action: string, fn: (Player, any) -> any)
	handlers[action] = fn
end

request.OnServerInvoke = function(player: Player, action: any, arg: any)
	if typeof(action) ~= "string" then
		return { ok = false, msg = "Bad request" }
	end
	local fn = handlers[action]
	if not fn then
		if #Remotes.StartupErrors > 0 then
			return { ok = false, msg = "Server error - " .. Remotes.StartupErrors[1] }
		end
		return { ok = false, msg = "Server is still starting, try again in a moment!" }
	end
	local ok, result = pcall(fn, player, arg)
	if not ok then
		warn("[Remotes] action", action, "failed:", result)
		return { ok = false, msg = "Something went wrong" }
	end
	return result
end

function Remotes.Fire(player: Player, name: string, payload: any?)
	gameEvent:FireClient(player, name, payload)
end

function Remotes.FireAll(name: string, payload: any?)
	gameEvent:FireAllClients(name, payload)
end

function Remotes.Notify(player: Player, text: string, color: Color3?)
	gameEvent:FireClient(player, "Notify", { text = text, color = color })
end

return Remotes
