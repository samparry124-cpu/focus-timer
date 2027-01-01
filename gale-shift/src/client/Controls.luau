-- Keyboard, gamepad and touch input, gathered into one table per frame.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Controls = { onRespawn = nil, onRestart = nil, onMenu = nil, onRace = nil, onUse = nil }

local KEYS = {
	[Enum.KeyCode.Space] = "jump",
	[Enum.KeyCode.ButtonA] = "jump",
	[Enum.KeyCode.LeftShift] = "sprint",
	[Enum.KeyCode.ButtonL2] = "sprint",
	[Enum.KeyCode.LeftControl] = "crouch",
	[Enum.KeyCode.C] = "crouch",
	[Enum.KeyCode.ButtonB] = "crouch",
	[Enum.KeyCode.Q] = "turn",
	[Enum.KeyCode.ButtonX] = "turn",
	[Enum.KeyCode.R] = "respawn",
	[Enum.KeyCode.ButtonY] = "respawn",
	[Enum.KeyCode.T] = "restart",
	[Enum.KeyCode.DPadUp] = "restart",
	[Enum.KeyCode.M] = "menu",
	[Enum.KeyCode.DPadDown] = "menu",
	[Enum.KeyCode.J] = "race",
	[Enum.KeyCode.DPadRight] = "race",
	[Enum.KeyCode.E] = "use",
	[Enum.KeyCode.ButtonR1] = "use",
}

local held = {} -- [action] = number of keys holding it
local pressed = {}
local sprintOn = false -- touch only, where sprint is a toggle

local function press(action)
	held[action] = (held[action] or 0) + 1
	pressed[action] = true
	local callback = if action == "respawn"
		then Controls.onRespawn
		elseif action == "restart" then Controls.onRestart
		elseif action == "menu" then Controls.onMenu
		elseif action == "race" then Controls.onRace
		elseif action == "use" then Controls.onUse
		else nil
	if callback then
		callback()
	end
end

local function release(action)
	held[action] = math.max((held[action] or 0) - 1, 0)
end

local moveVector = function()
	return Vector3.zero
end

local function touchButtons(playerGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchActions"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5
	local function button(text, action, x, y, size)
		local b = Instance.new("TextButton")
		b.Text = text
		b.Font = Enum.Font.GothamBold
		b.TextSize = 15
		b.TextColor3 = Color3.fromRGB(255, 240, 224)
		b.BackgroundColor3 = Color3.fromRGB(46, 40, 74)
		b.BackgroundTransparency = 0.35
		b.AnchorPoint = Vector2.new(1, 1)
		b.Position = UDim2.new(1, x, 1, y)
		b.Size = UDim2.fromOffset(size, size)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = b
		b.Parent = gui
		b.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch or action == "sprint" then
				return
			end
			press(action)
			-- Follow this finger, so sliding off the button still lets go.
			local conn
			conn = UserInputService.InputEnded:Connect(function(ended)
				if ended == input then
					conn:Disconnect()
					release(action)
				end
			end)
		end)
		return b
	end
	local run = button("SPRINT", "sprint", -140, -116, 72)
	run.Activated:Connect(function()
		sprintOn = not sprintOn
		run.BackgroundColor3 = if sprintOn then Color3.fromRGB(20, 120, 150) else Color3.fromRGB(46, 40, 74)
	end)
	button("JUMP", "jump", -28, -36, 92)
	button("SLIDE", "crouch", -130, -28, 76)
	button("TURN", "turn", -32, -140, 64)
	button("RETRY", "respawn", -32, -214, 56)
	-- Top right, clear of the thumbs.
	local menu = button("MENU", "menu", -16, 0, 52)
	menu.AnchorPoint = Vector2.new(1, 0)
	menu.Position = UDim2.new(1, -16, 0, 60)
	local again = button("RESTART", "restart", 0, 0, 52)
	again.AnchorPoint = Vector2.new(1, 0)
	again.Position = UDim2.new(1, -76, 0, 60)
	again.TextSize = 10
	gui.Parent = playerGui

	-- Roblox's own jump button would sit under ours.
	task.spawn(function()
		local touchGui = playerGui:WaitForChild("TouchGui", 20)
		local jump = touchGui and touchGui:FindFirstChild("JumpButton", true)
		if jump then
			jump.Visible = false
			jump:GetPropertyChangedSignal("Visible"):Connect(function()
				jump.Visible = false
			end)
		end
	end)
	return gui
end

function Controls.start()
	local player = Players.LocalPlayer
	task.spawn(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")
		local controls = require(module):GetControls()
		moveVector = function()
			return controls:GetMoveVector()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local action = KEYS[input.KeyCode]
		-- Roblox's default scripts also bind jump, which marks it as processed.
		if action and not UserInputService:GetFocusedTextBox() and not GuiService.MenuIsOpen then
			if not processed or action == "jump" then
				press(action)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local action = KEYS[input.KeyCode]
		if action then
			release(action)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(held)
	end)
	if UserInputService.TouchEnabled then
		Controls.touchGui = touchButtons(player:WaitForChild("PlayerGui"))
		Controls.touchGui.Enabled = false
	end
end

-- On-screen buttons are only there during a run, so they never cover the menu.
function Controls.show(visible)
	if Controls.touchGui then
		Controls.touchGui.Enabled = visible
	end
end

function Controls.clear()
	table.clear(held)
	table.clear(pressed)
end

-- Movement is relative to where the camera looks. Presses are reported once.
function Controls.read(look)
	local v = moveVector()
	local right = look:Cross(Vector3.yAxis)
	local move = look * -v.Z + right * v.X
	local input = {
		look = look,
		move = if move.Magnitude > 1 then move.Unit else move,
		sprint = sprintOn or (held.sprint or 0) > 0,
		jump = (held.jump or 0) > 0,
		crouch = (held.crouch or 0) > 0,
		jumpPressed = pressed.jump == true,
		crouchPressed = pressed.crouch == true,
		turnPressed = pressed.turn == true,
	}
	table.clear(pressed)
	return input
end

return Controls
