-- Where the runner is looking. The game turns the camera itself, so moving the mouse
-- always looks around: no button to hold, and nothing to fight with Roblox's camera.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Look = { yaw = 0, pitch = 0, sensitivity = 1 }

local MOUSE = math.rad(0.45) -- per pixel
local TOUCH = math.rad(0.6)
local STICK = 3.6 -- radians a second at full tilt
local STEEPEST = math.rad(82)
local TURN_TIME = 0.16

local turnLeft = 0
local stick = Vector2.new(0, 0)
local dragged = Vector2.new(0, 0)
local finger

local function rotate(x, y)
	Look.yaw = (Look.yaw - x * Look.sensitivity) % (2 * math.pi)
	Look.pitch = math.clamp(Look.pitch - y * Look.sensitivity, -STEEPEST, STEEPEST)
end

function Look.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		-- One finger on the right-hand side looks; the left is the thumbstick's.
		if input.UserInputType == Enum.UserInputType.Touch and not processed and not finger then
			if input.Position.X > workspace.CurrentCamera.ViewportSize.X * 0.4 then
				finger = input
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == finger then
			dragged += Vector2.new(input.Delta.X, input.Delta.Y)
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == finger then
			finger = nil
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(0, 0)
		end
	end)
end

-- Face a horizontal direction.
function Look.face(dir)
	Look.yaw, Look.pitch, turnLeft = math.atan2(-dir.X, -dir.Z), 0, 0
end

-- Quick turn.
function Look.turn()
	if turnLeft <= 0 then
		turnLeft = math.pi
	end
end

function Look.forward()
	return Vector3.new(-math.sin(Look.yaw), 0, -math.cos(Look.yaw))
end

function Look.rotation()
	return CFrame.Angles(0, Look.yaw, 0) * CFrame.Angles(Look.pitch, 0, 0)
end

-- Every frame: holds the mouse during a run and lets it go for menus.
function Look.update(dt, active)
	local camera = workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable -- Roblox puts it back on respawn
	end
	local held = active and not GuiService.MenuIsOpen
	UserInputService.MouseBehavior = if held then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = not held
	if held then
		local mouse = UserInputService:GetMouseDelta()
		rotate(mouse.X * MOUSE + dragged.X * TOUCH, mouse.Y * MOUSE + dragged.Y * TOUCH)
		local tilt = stick.Magnitude
		if tilt > 0.15 then
			-- Squared, for fine aim near the centre.
			rotate(stick.X * tilt * STICK * dt, -stick.Y * tilt * STICK * dt)
		end
		if turnLeft > 0 then
			local a = math.min(turnLeft, math.pi * dt / TURN_TIME)
			turnLeft -= a
			Look.yaw += a
		end
	end
	dragged = Vector2.new(0, 0)
end

return Look
