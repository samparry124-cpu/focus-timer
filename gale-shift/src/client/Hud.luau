-- Course menu, in-run display and results.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Hud = {}

local INK = Color3.fromRGB(10, 10, 22)
local PANEL = Color3.fromRGB(30, 28, 54)
local TEXT = Color3.fromRGB(236, 242, 255)
local DIM = Color3.fromRGB(190, 180, 212)
local COPPER = Color3.fromRGB(255, 146, 70)
local MINT = Color3.fromRGB(96, 255, 206)
local CYAN = Color3.fromRGB(38, 208, 255)
local PINK = Color3.fromRGB(255, 48, 140)
local MEDAL = {
	gold = Color3.fromRGB(255, 208, 92),
	silver = Color3.fromRGB(206, 212, 228),
	bronze = Color3.fromRGB(206, 138, 92),
}

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do
		o[k] = v
	end
	o.Parent = parent
	return o
end

local function label(parent, text, size, color, props)
	local o = make("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = text,
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
	for k, v in props or {} do
		o[k] = v
	end
	return o
end

local function corner(parent, r)
	make("UICorner", { CornerRadius = UDim.new(0, r) }, parent)
end

function Hud.format(t)
	return string.format("%d:%05.2f", t // 60, t % 60)
end

function Hud.medal(level, t)
	local m = level.medals
	return if t <= m.gold then "gold" elseif t <= m.silver then "silver" elseif t <= m.bronze then "bronze" else nil
end

local gui, menu, play, heading, detail, timer, speedFill, staminaFill, progress, hint, dot, fade
local cards = {}
local hintToken = 0

function Hud.start(levels, onPick, onSway)
	gui = make("ScreenGui", { Name = "GaleShift", ResetOnSpawn = false, IgnoreGuiInset = true }, Players.LocalPlayer:WaitForChild("PlayerGui"))

	-- In-run display
	play = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, gui)
	timer = label(play, "0:00.00", 30, TEXT, {
		Position = UDim2.new(0.5, 0, 0, 52),
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(200, 34),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.7,
	})
	progress = label(play, "", 15, MINT, {
		Position = UDim2.new(0.5, 0, 0, 88),
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(400, 20),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.7,
	})
	local bar = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -26),
		Size = UDim2.fromOffset(220, 5),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
	}, play)
	corner(bar, 3)
	speedFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = MINT, BorderSizePixel = 0 }, bar)
	corner(speedFill, 3)
	local stamina = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -40),
		Size = UDim2.fromOffset(320, 12),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, play)
	corner(stamina, 6)
	make("UIStroke", { Color = CYAN, Transparency = 0.6 }, stamina)
	staminaFill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CYAN, BorderSizePixel = 0 }, stamina)
	corner(staminaFill, 6)
	label(play, "STAMINA", 12, DIM, {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -55),
		Size = UDim2.fromOffset(320, 14),
	})
	hint = label(play, "", 19, TEXT, {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.72, 0),
		Size = UDim2.new(0.8, 0, 0, 48),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.5,
		TextTransparency = 1,
	})
	dot = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = TEXT,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, play)
	corner(dot, 2)

	-- Menu. Modal frees the mouse while it is open.
	menu = make("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.25,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		Modal = true,
	}, gui)
	local box = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(780, 430),
		BackgroundTransparency = 1,
	}, menu)
	local scale = make("UIScale", {}, box)
	local function fit()
		local s = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min(s.X / 830, s.Y / 470), 0.4, 1.5)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	heading = label(box, "GALE SHIFT", 50, TEXT, { Size = UDim2.new(1, 0, 0, 54) })
	detail = label(box, "", 18, DIM, { Position = UDim2.fromOffset(2, 58), Size = UDim2.new(1, 0, 0, 24) })

	for i, level in ipairs(levels) do
		local card = make("TextButton", {
			Position = UDim2.fromOffset((i - 1) * 265, 106),
			Size = UDim2.fromOffset(250, 210),
			BackgroundColor3 = PANEL,
			Text = "",
		}, box)
		corner(card, 12)
		make("Frame", {
			Position = UDim2.fromOffset(18, 20),
			Size = UDim2.fromOffset(34, 4),
			BackgroundColor3 = COPPER,
			BorderSizePixel = 0,
		}, card)
		label(card, level.name, 24, TEXT, { Position = UDim2.fromOffset(18, 34), Size = UDim2.fromOffset(214, 28) })
		label(card, level.blurb, 15, DIM, {
			Font = Enum.Font.Gotham,
			Position = UDim2.fromOffset(18, 66),
			Size = UDim2.fromOffset(214, 40),
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local best = label(card, "No time yet", 18, DIM, { Position = UDim2.fromOffset(18, 126), Size = UDim2.fromOffset(214, 24) })
		label(card, "Gold  " .. Hud.format(level.medals.gold), 14, MEDAL.gold, {
			Position = UDim2.fromOffset(18, 162),
			Size = UDim2.fromOffset(214, 20),
		})
		card.Activated:Connect(function()
			onPick(level.id)
		end)
		cards[level.id] = { button = card, best = best, level = level }
	end

	label(box, "WASD move    SHIFT sprint    SPACE jump, climb    CTRL or C slide, roll    Q turn round", 15, TEXT, {
		Position = UDim2.fromOffset(2, 336),
		Size = UDim2.new(1, 0, 0, 20),
	})
	label(box, "R last checkpoint    T restart course    M menu    Gamepad: L2 sprint, A jump, B slide, X turn", 15, DIM, {
		Position = UDim2.fromOffset(2, 360),
		Size = UDim2.new(1, 0, 0, 20),
	})
	local sway = make("TextButton", {
		Position = UDim2.fromOffset(0, 394),
		Size = UDim2.fromOffset(190, 32),
		BackgroundColor3 = PANEL,
		Font = Enum.Font.GothamBold,
		Text = "Camera sway: on",
		TextColor3 = TEXT,
		TextSize = 15,
	}, box)
	corner(sway, 8)
	local on = true
	sway.Activated:Connect(function()
		on = not on
		sway.Text = "Camera sway: " .. (if on then "on" else "off")
		onSway(on)
	end)

	fade = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10,
	}, gui)
end

function Hud.setBests(bests)
	for id, card in cards do
		local t = bests[tostring(id)]
		if t then
			local medal = Hud.medal(card.level, t)
			card.best.Text = "Best  " .. Hud.format(t) .. (if medal then "  " .. medal else "")
			card.best.TextColor3 = if medal then MEDAL[medal] else TEXT
		end
	end
end

function Hud.showMenu(title, text, color)
	heading.Text = title or "GALE SHIFT"
	detail.Text = text or "A storm is coming in. Pick a shift and outrun it over the neon."
	detail.TextColor3 = color or DIM
	menu.Visible, play.Visible = true, false
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = cards[1].button
	end
end

function Hud.hideMenu()
	menu.Visible, play.Visible = false, true
	GuiService.SelectedObject = nil
end

function Hud.update(t, motor)
	local speed = motor:speed()
	staminaFill.Size = UDim2.fromScale(motor.stamina, 1)
	-- Pink while sprint is locked out after running dry.
	staminaFill.BackgroundColor3 = if motor.exhausted then PINK else CYAN
	timer.Text = Hud.format(t)
	local a = math.clamp(speed / 55, 0, 1)
	speedFill.Size = UDim2.fromScale(a, 1)
	speedFill.BackgroundColor3 = MINT:Lerp(COPPER, math.clamp((speed - 30) / 20, 0, 1))
end

function Hud.progress(text)
	progress.Text = text
end

function Hud.hint(text)
	hintToken += 1
	local token = hintToken
	hint.Text = text or ""
	TweenService:Create(hint, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
	task.delay(5, function()
		if token == hintToken then
			TweenService:Create(hint, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		end
	end)
end

function Hud.blink()
	fade.BackgroundTransparency = 0
	TweenService:Create(fade, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
end

Hud.Colors = { mint = MINT, copper = COPPER, medal = MEDAL }
return Hud
