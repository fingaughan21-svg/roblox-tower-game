-- Client networking helpers + shared client state.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local gameEvent = remotes:WaitForChild("GameEvent") :: RemoteEvent
local request = remotes:WaitForChild("Request") :: RemoteFunction

local Net = {}

Net.State = {
	data = nil :: any, -- last snapshot from the server
	floor = 0, -- 0 = lobby, 1..20 floors, 21 = roof
}

local listeners: { [string]: { (any) -> () } } = {}

function Net.On(name: string, fn: (any) -> ())
	listeners[name] = listeners[name] or {}
	table.insert(listeners[name], fn)
end

function Net.Emit(name: string, payload: any)
	local list = listeners[name]
	if not list then
		return
	end
	for _, fn in list do
		task.spawn(fn, payload)
	end
end

gameEvent.OnClientEvent:Connect(function(name: string, payload: any)
	if name == "Data" then
		Net.State.data = payload
	elseif name == "Location" then
		Net.State.floor = payload.floor
	end
	Net.Emit(name, payload)
end)

function Net.Request(action: string, arg: any?): any
	local ok, result = pcall(function()
		return request:InvokeServer(action, arg)
	end)
	if not ok then
		return { ok = false, msg = "Connection problem, try again!" }
	end
	if result and result.msg then
		Net.Emit("Notify", { text = result.msg, color = result.ok and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 120, 120) })
	end
	return result or {}
end

return Net
