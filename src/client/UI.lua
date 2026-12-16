-- Tiny UI kit: chunky dungeon-styled widgets (wood, iron, parchment, gold)
-- with bouncy animations so it still feels playful.
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local UI = {}

UI.Font = Enum.Font.FredokaOne -- readable body text
UI.TitleFont = Enum.Font.Fantasy -- carved/medieval headings
UI.Colors = {
	Gold = Color3.fromRGB(230, 175, 55),
	Pink = Color3.fromRGB(175, 55, 105), -- ruby
	Blue = Color3.fromRGB(55, 105, 175), -- sapphire
	Green = Color3.fromRGB(60, 140, 70), -- emerald
	Purple = Color3.fromRGB(115, 65, 150), -- amethyst
	Red = Color3.fromRGB(170, 45, 40), -- crimson
	Dark = Color3.fromRGB(32, 24, 18),
	Panel = Color3.fromRGB(70, 50, 34), -- dark wood
	Wood = Color3.fromRGB(110, 75, 45),
	Iron = Color3.fromRGB(28, 24, 22),
	Parchment = Color3.fromRGB(236, 216, 170),
	Ink = Color3.fromRGB(60, 35, 20),
}

function UI.new(className: string, props: { [string]: any }, children: { Instance }?): any
	local inst = Instance.new(className)
	local parent = props.Parent
	props.Parent = nil
	for k, v in props do
		(inst :: any)[k] = v
	end
	if children then
		for _, c in children do
			c.Parent = inst
		end
	end
	inst.Parent = parent
	return inst
end

function UI.Corner(radius: number?): UICorner
	return UI.new("UICorner", { CornerRadius = UDim.new(0, radius or 14) })
end

function UI.Stroke(color: Color3?, thickness: number?): UIStroke
	return UI.new("UIStroke", { Color = color or Color3.new(0, 0, 0), Thickness = thickness or 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function UI.Gradient(a: Color3, b: Color3, rotation: number?): UIGradient
	return UI.new("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rotation or 90 })
end

function UI.Label(props: { [string]: any }): TextLabel
	local defaults = {
		BackgroundTransparency = 1,
		Font = UI.Font,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
	}
	for k, v in defaults do
		if props[k] == nil then
			props[k] = v
		end
	end
	local label = UI.new("TextLabel", props)
	UI.new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Parent = label })
	return label
end

function UI.Tween(inst: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

-- quick pop sound (built-in so it always works)
local click = UI.new("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.4, Parent = SoundService })
function UI.Click(pitch: number?)
	click.PlaybackSpeed = pitch or 1.2
	SoundService:PlayLocalSound(click)
end

-- A chunky button with gradient, stroke and a squish animation.
function UI.Button(props: { text: string, color: Color3, size: UDim2, position: UDim2?, parent: Instance?, anchor: Vector2?, onClick: () -> () }): TextButton
	local btn = UI.new("TextButton", {
		Size = props.size,
		Position = props.position or UDim2.new(),
		AnchorPoint = props.anchor or Vector2.zero,
		BackgroundColor3 = Color3.new(1, 1, 1),
		Text = "",
		AutoButtonColor = false,
		Parent = props.parent,
	})
	UI.Corner(8).Parent = btn
	UI.Stroke(UI.Colors.Iron, 3).Parent = btn
	UI.Gradient(props.color:Lerp(Color3.new(1, 1, 1), 0.25), props.color:Lerp(Color3.new(0, 0, 0), 0.2)).Parent = btn
	local label = UI.Label({ Name = "Label", Size = UDim2.fromScale(0.9, 0.8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = props.text, Parent = btn })
	local _ = label
	local scale = UI.new("UIScale", { Parent = btn })
	btn.MouseEnter:Connect(function()
		UI.Tween(scale, 0.12, { Scale = 1.07 })
	end)
	btn.MouseLeave:Connect(function()
		UI.Tween(scale, 0.12, { Scale = 1 })
	end)
	btn.MouseButton1Down:Connect(function()
		UI.Tween(scale, 0.06, { Scale = 0.92 })
	end)
	btn.MouseButton1Up:Connect(function()
		UI.Tween(scale, 0.15, { Scale = 1.07 }, Enum.EasingStyle.Back)
	end)
	btn.Activated:Connect(function()
		UI.Click()
		props.onClick()
	end)
	return btn
end

function UI.SetText(btn: TextButton, text: string)
	local label = btn:FindFirstChild("Label") :: TextLabel?
	if label then
		label.Text = text
	end
end

-- Window with a title bar and a close button. Returns (window, contentFrame).
function UI.Window(parent: Instance, title: string, color: Color3, size: UDim2): (Frame, Frame)
	local win = UI.new("Frame", {
		Name = title,
		Size = size,
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = UI.Colors.Panel,
		Visible = false,
		ZIndex = 5,
		Parent = parent,
	})
	UI.Corner(10).Parent = win
	UI.Stroke(UI.Colors.Iron, 6).Parent = win
	UI.Gradient(Color3.fromRGB(105, 74, 48), Color3.fromRGB(58, 40, 26)).Parent = win
	local trim = UI.new("Frame", { Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), BackgroundTransparency = 1, Parent = win })
	UI.Corner(8).Parent = trim
	UI.Stroke(UI.Colors.Gold, 2).Parent = trim
	UI.new("UIScale", { Name = "PopScale", Parent = win })
	UI.new("UISizeConstraint", { MaxSize = Vector2.new(760, 560), Parent = win })
	local bar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = color, Parent = win })
	UI.Corner(10).Parent = bar
	UI.Gradient(color:Lerp(Color3.new(1, 1, 1), 0.15), color:Lerp(Color3.new(0, 0, 0), 0.35)).Parent = bar
	UI.Stroke(UI.Colors.Iron, 3).Parent = bar
	UI.Label({ Size = UDim2.new(1, -120, 0.8, 0), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Text = title, Font = UI.TitleFont, TextColor3 = Color3.fromRGB(255, 225, 140), Parent = bar })
	UI.Button({
		text = "X",
		color = UI.Colors.Red,
		size = UDim2.fromOffset(46, 46),
		position = UDim2.new(1, -8, 0, 5),
		anchor = Vector2.new(1, 0),
		parent = win,
		onClick = function()
			UI.Close(win)
		end,
	})
	local content = UI.new("Frame", { Name = "Content", BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 66), Size = UDim2.new(1, -28, 1, -80), Parent = win })
	return win, content
end

local openWindow: Frame? = nil
function UI.Open(win: Frame)
	if openWindow and openWindow ~= win then
		openWindow.Visible = false
	end
	openWindow = win
	local scale = win:FindFirstChild("PopScale") :: UIScale
	scale.Scale = 0.6
	win.Visible = true
	UI.Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end

function UI.Close(win: Frame)
	local scale = win:FindFirstChild("PopScale") :: UIScale
	local tw = UI.Tween(scale, 0.15, { Scale = 0.6 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tw.Completed:Once(function()
		win.Visible = false
	end)
	if openWindow == win then
		openWindow = nil
	end
end

function UI.Toggle(win: Frame)
	if win.Visible then
		UI.Close(win)
	else
		UI.Open(win)
	end
end

function UI.Comma(n: number): string
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if formatted:sub(1, 1) == "," then
		formatted = formatted:sub(2)
	end
	return formatted
end

return UI
