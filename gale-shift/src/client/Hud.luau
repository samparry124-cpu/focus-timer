-- Course menu, in-run display and results.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Flow = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Flow"))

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

local gui, play, flowBox, flowScale, flowMove, flowScore, flowBar, splitText, countdown, banner, prompt, card, cardTitle, cardText, timer, speedFill, staminaFill, progress, hint, dot, fade, cover
local hintToken, splitToken, cardToken = 0, 0, 0

function Hud.start(onRace, onUse)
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
	-- Darkened edges keep the display readable against bright signs.
	for _, v in { { 0, 0, 1, 0.16, 90 }, { 0, 0.8, 1, 0.2, -90 }, { 0, 0, 0.12, 1, 0 }, { 0.88, 0, 0.12, 1, 180 } } do
		local edge = make("Frame", {
			Position = UDim2.fromScale(v[1], v[2]),
			Size = UDim2.fromScale(v[3], v[4]),
			BackgroundColor3 = INK,
			BorderSizePixel = 0,
			ZIndex = 0,
		}, play)
		make("UIGradient", {
			Rotation = v[5],
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		}, edge)
	end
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

	-- Flow: what the chain is worth, how long is left to extend it, and the last move.
	flowBox = make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -36, 0.42, 0),
		Size = UDim2.fromOffset(210, 92),
		BackgroundTransparency = 1,
	}, play)
	local right = { TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.7 }
	flowScale = label(flowBox, "", 38, MINT, { Font = Enum.Font.Michroma, Size = UDim2.new(1, 0, 0, 40) })
	flowMove = label(flowBox, "", 17, TEXT, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 20) })
	flowScore = label(flowBox, "", 14, DIM, { Position = UDim2.fromOffset(0, 72), Size = UDim2.new(1, 0, 0, 18) })
	for _, l in { flowScale, flowMove, flowScore } do
		for k, v in right do
			l[k] = v
		end
	end
	flowBar = make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 66),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = MINT,
		BorderSizePixel = 0,
	}, flowBox)
	splitText = label(play, "", 20, MINT, {
		Position = UDim2.new(0.5, 0, 0, 112),
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(300, 24),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.6,
	})
	countdown = label(play, "", 84, TEXT, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.36),
		Size = UDim2.fromOffset(500, 100),
		Font = Enum.Font.Michroma,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextStrokeTransparency = 0.6,
	})
	-- Race invitation, over the run and the menu alike.
	banner = make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(430, 34),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		Font = Enum.Font.GothamBold,
		TextColor3 = TEXT,
		TextSize = 15,
		Text = "",
		Visible = false,
		ZIndex = 8,
	}, gui)
	corner(banner, 8)
	make("UIStroke", { Color = COPPER, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, banner)
	banner.Activated:Connect(onRace)

	-- What can be done here. Tapping it does the same as the key.
	prompt = make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.62),
		Size = UDim2.fromOffset(360, 38),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.15,
		Font = Enum.Font.GothamBold,
		TextColor3 = TEXT,
		TextSize = 16,
		Text = "",
		Visible = false,
	}, play)
	corner(prompt, 8)
	make("UIStroke", { Color = CYAN, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, prompt)
	prompt.Activated:Connect(onUse)

	-- A trial's result, shown while the runner carries on.
	card = make("Frame", {
		Position = UDim2.new(0, 36, 0.28, 0),
		Size = UDim2.fromOffset(300, 210),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Visible = false,
	}, play)
	corner(card, 10)
	cardTitle = label(card, "", 20, TEXT, { Position = UDim2.fromOffset(18, 12), Size = UDim2.new(1, -36, 0, 26) })
	cardText = label(card, "", 15, DIM, {
		Position = UDim2.fromOffset(18, 44),
		Size = UDim2.new(1, -36, 1, -54),
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		LineHeight = 1.15,
	})

	fade = make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10,
	}, gui)
	cover = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		Font = Enum.Font.Michroma,
		Text = "",
		TextColor3 = CYAN,
		TextSize = 24,
		Visible = false,
		ZIndex = 11,
	}, gui)
end

-- Full-screen cover while a city is being built; nil takes it away.
function Hud.loading(text)
	cover.Visible = text ~= nil
	cover.Text = text or ""
end

function Hud.show(visible)
	play.Visible = visible
end

-- No time means no clock on screen.
function Hud.update(t, motor, flow)
	local chained = flow.chain > 0
	flowBox.Visible = chained or flow.score > 0
	flowScale.Text = if chained then string.format("x%.1f", flow:multiplier()) else ""
	flowScale.TextColor3 = MINT:Lerp(PINK, (flow:multiplier() - 1) / 3)
	flowBar.Size = UDim2.new(math.clamp(flow.left / Flow.Window, 0, 1), 0, 0, 3)
	flowBar.BackgroundColor3 = flowScale.TextColor3
	flowMove.Visible = chained
	flowScore.Text = flow.score .. " flow"
	local speed = motor:speed()
	staminaFill.Size = UDim2.fromScale(motor.stamina, 1)
	-- Pink while sprint is locked out after running dry.
	staminaFill.BackgroundColor3 = if motor.exhausted then PINK else CYAN
	timer.Text = if t then Hud.format(t) else ""
	local a = math.clamp(speed / 55, 0, 1)
	speedFill.Size = UDim2.fromScale(a, 1)
	speedFill.BackgroundColor3 = MINT:Lerp(COPPER, math.clamp((speed - 30) / 20, 0, 1))
end

function Hud.move(points, name)
	flowMove.Text = string.format("%s  +%d", name, points)
end

-- Ahead of or behind the ghost at a checkpoint.
function Hud.split(delta)
	splitToken += 1
	local token = splitToken
	splitText.Text = if delta then string.format("%+.2f", delta) else ""
	splitText.TextColor3 = if delta and delta <= 0 then MINT else PINK
	task.delay(2.5, function()
		if token == splitToken then
			splitText.Text = ""
		end
	end)
end

function Hud.countdown(text)
	countdown.Text = text or ""
end

function Hud.banner(text)
	banner.Visible = text ~= nil
	banner.Text = text or ""
end

function Hud.prompt(text)
	prompt.Visible = text ~= nil
	prompt.Text = text or ""
end

function Hud.card(title, text, color)
	cardToken += 1
	local token = cardToken
	card.Visible = title ~= nil
	cardTitle.Text, cardText.Text = title or "", text or ""
	cardTitle.TextColor3 = color or TEXT
	task.delay(12, function()
		if token == cardToken then
			card.Visible = false
		end
	end)
end

function Hud.progress(text)
	progress.Text = text
end

-- New runners see the key next to each move; gamepads and touch have their own names.
local KEYS = { JUMP = "JUMP (Space)", SPRINT = "SPRINT (Shift)", SLIDE = "SLIDE (Ctrl or C)", TURN = "TURN (Q)" }
local PAD = { JUMP = "JUMP (A)", SPRINT = "SPRINT (L2)", SLIDE = "SLIDE (B)", TURN = "TURN (X)" }
Hud.teach = false

function Hud.hint(text)
	if Hud.teach and text then
		local last = UserInputService:GetLastInputType()
		local names = if last.Name:find("Gamepad") then PAD elseif UserInputService.KeyboardEnabled then KEYS else {}
		text = text:gsub("%u%u%u%u+", names)
	end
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

Hud.Colors = { ink = INK, panel = PANEL, text = TEXT, dim = DIM, mint = MINT, copper = COPPER, cyan = CYAN, pink = PINK, medal = MEDAL }
Hud.make, Hud.label, Hud.corner = make, label, corner
return Hud
