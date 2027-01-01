-- Gloved hands in front of the camera, posed from what the runner is doing.
local Hands = {}
Hands.__index = Hands

local SLEEVE = Color3.fromRGB(34, 34, 52)
local GLOVE = Color3.fromRGB(64, 64, 84)
local BAND = Color3.fromRGB(38, 208, 255)

local function piece(parent, size, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Fabric
	p.Size = size
	p.Color = color
	p.Parent = parent
	return p
end

function Hands.new()
	local model = Instance.new("Model")
	model.Name = "Hands"
	local self = setmetatable({ model = model, arms = {}, phase = 0 }, Hands)
	for _, side in { -1, 1 } do
		local band = piece(model, Vector3.new(0.46, 0.46, 0.12), BAND)
		band.Material = Enum.Material.Neon
		table.insert(self.arms, {
			side = side,
			sleeve = piece(model, Vector3.new(0.42, 0.42, 1.5), SLEEVE),
			band = band,
			glove = piece(model, Vector3.new(0.4, 0.3, 0.55), GLOVE),
			offset = CFrame.new(side, -3, -1),
		})
	end
	model.Parent = workspace.CurrentCamera
	return self
end

-- Where the wrist is relative to the camera. side: -1 left, 1 right.
local function pose(motor, side, phase)
	local state, t = motor.state, motor.stateTime
	local swing = math.sin(phase + (if side > 0 then math.pi else 0))
	if state == "Ground" then
		local a = math.clamp(motor:speed() / 40, 0, 1)
		return CFrame.new(side * (0.95 - 0.2 * a), -1.35 + 0.35 * a * math.max(swing, 0), -1.3 - 0.55 * a * swing)
			* CFrame.Angles(0.3 + 0.5 * a * math.max(swing, 0), side * 0.25, 0)
	elseif state == "Slide" then
		return CFrame.new(side * 1.25, if side > 0 then -0.9 else -1.3, -1.2) * CFrame.Angles(0.2, -side * 0.4, side * 0.3)
	elseif state == "WallRun" then
		if side == motor.wallSide then
			return CFrame.new(side * 1.25, -0.25 + 0.1 * swing, -1.5) * CFrame.Angles(0.7, -side * 0.7, 0)
		end
		return CFrame.new(side * 1.05, -1.1 + 0.2 * swing, -1.3 - 0.3 * swing) * CFrame.Angles(0.4, side * 0.2, 0)
	elseif state == "Climb" then
		local reach = math.sin(t * 14 + (if side > 0 then math.pi else 0))
		return CFrame.new(side * 0.65, 0.1 + 0.45 * reach, -1.35) * CFrame.Angles(1.1, 0, 0)
	elseif state == "Mantle" then
		local a = math.clamp(t / motor.mantle.time, 0, 1)
		return CFrame.new(side * 0.7, 0.2 - 1.5 * a, -1.5) * CFrame.Angles(0.5 - 0.6 * a, side * 0.15, 0)
	elseif state == "Zip" then
		return CFrame.new(side * 0.28, 1, -0.95) * CFrame.Angles(1.3, 0, 0)
	end
	-- Air: arms spread, and windmill a little in a long fall.
	local fall = math.clamp(-motor.vel.Y / 70, 0, 1)
	local flail = math.sin(motor.time * 11 + side) * fall
	return CFrame.new(side * (1.05 + 0.25 * fall), -1 + 0.4 * flail, -1.4) * CFrame.Angles(0.4 + 0.3 * flail, -side * 0.2, 0)
end

function Hands:update(dt, camera, motor)
	self.phase += dt * math.clamp(motor:speed() * 0.34, 0, 14)
	local k = 1 - math.exp(-16 * dt)
	for _, arm in self.arms do
		arm.offset = arm.offset:Lerp(pose(motor, arm.side, self.phase), k)
		local wrist = camera * arm.offset
		arm.glove.CFrame = wrist * CFrame.new(0, 0, -0.25)
		arm.band.CFrame = wrist * CFrame.new(0, 0, 0.08)
		arm.sleeve.CFrame = wrist * CFrame.new(0, 0, 0.85)
	end
end

function Hands:show(visible)
	self.model.Parent = if visible then workspace.CurrentCamera else nil
end

return Hands
