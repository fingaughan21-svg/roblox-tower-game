-- Floor 20: the final boss - several disasters at once!
local Disasters = script.Parent

return function(ctx)
	ctx.intensity = 0.5
	require(Disasters.LavaFloor)(ctx)
	require(Disasters.Meteors)(ctx)
	require(Disasters.Lightning)(ctx)
	ctx:Fx("Weather", { kind = "Mega" }) -- after the others so this weather wins
	ctx:Delay(ctx.duration * 0.4, function()
		ctx:Fx("Banner", { text = "💀 THE BEES ARE BACK! 💀", color = Color3.fromRGB(255, 210, 0) })
		require(Disasters.Bees)(ctx)
	end)
end
