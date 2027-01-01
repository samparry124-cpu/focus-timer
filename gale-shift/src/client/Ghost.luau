-- A see-through runner that replays a recorded run on the current course.
local Track = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Track"))

local Ghost = { points = nil }

local COLOR = Color3.fromRGB(150, 225, 255)
local model, parts, origin, heading, stride

local function limb(name, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = COLOR
	p.Transparency = 0.6
	p.Size = size
	p.Parent = model
	return p
end

function Ghost.set(text, courseOrigin)
	Ghost.points = text and Track.decode(text)
	origin, heading, stride = courseOrigin, Vector3.new(0, 0, -1), 0
	Ghost.hide()
end

function Ghost.hide()
	if model then
		model.Parent = nil
	end
end

function Ghost.update(t, dt)
	local at, way = nil, nil
	if Ghost.points then
		at, way = Track.sample(Ghost.points, t)
	end
	if not at then
		Ghost.hide()
		return
	end
	if not model then
		model = Instance.new("Model")
		model.Name = "Ghost"
		parts = {
			body = limb("Body", Vector3.new(1.3, 1.9, 0.7)),
			head = limb("Head", Vector3.new(0.8, 0.8, 0.8)),
			arms = { limb("Arm", Vector3.new(0.35, 1.7, 0.35)), limb("Arm", Vector3.new(0.35, 1.7, 0.35)) },
			legs = { limb("Leg", Vector3.new(0.45, 2, 0.45)), limb("Leg", Vector3.new(0.45, 2, 0.45)) },
		}
	end
	model.Parent = workspace
	local flat = Vector3.new(way.X, 0, way.Z)
	local speed = flat.Magnitude * Track.Rate
	if speed > 2 then
		heading = heading:Lerp(flat.Unit, 1 - math.exp(-12 * dt))
	end
	stride += dt * math.clamp(speed * 0.34, 0, 14)
	local feet = at + origin
	local facing = if heading.Magnitude > 0.01 then heading else Vector3.new(0, 0, -1)
	local base = CFrame.lookAt(feet, feet + facing)
	parts.body.CFrame = base * CFrame.new(0, 2.9, 0) * CFrame.Angles(-0.12, 0, 0)
	parts.head.CFrame = base * CFrame.new(0, 4.3, -0.2)
	local reach = math.clamp(speed / 30, 0, 1)
	for i, side in { -1, 1 } do
		local swing = math.cos(stride) * side * reach
		parts.arms[i].CFrame = base * CFrame.new(side * 0.85, 3.7, 0) * CFrame.Angles(-swing * 0.9, 0, 0) * CFrame.new(0, -0.8, 0)
		parts.legs[i].CFrame = base * CFrame.new(side * 0.35, 2, 0) * CFrame.Angles(swing * 0.9, 0, 0) * CFrame.new(0, -1, 0)
	end
end

return Ghost
