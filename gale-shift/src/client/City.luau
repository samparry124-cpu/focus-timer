-- Moving parts of the city, run on each client: flying traffic, rain and holograms.

local City = {}

local CARS = 44
local LENGTH = 1500 -- how far a lane runs before a car starts over
local BODY = Color3.fromRGB(36, 36, 54)
local GLOWS = {
	Color3.fromRGB(38, 208, 255),
	Color3.fromRGB(255, 48, 140),
	Color3.fromRGB(150, 84, 255),
}

local function piece(parent, size, color, material)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local cars, parts, frames = {}, {}, {}
local rotors = {}
local rain

local OFFSETS = {
	CFrame.new(0, 0, 0),
	CFrame.new(0, 1.2, 0.8),
	CFrame.new(0, 0, -5.1),
	CFrame.new(0, 0.2, 5.1),
	CFrame.new(0, -0.9, 0),
}

-- Lanes run beside the course on both sides, and well below it.
local function newCar(folder, rng, i)
	local group = {
		piece(folder, Vector3.new(4.4, 1.5, 10), BODY, Enum.Material.Metal),
		piece(folder, Vector3.new(3.6, 1.2, 5), Color3.fromRGB(16, 18, 30), Enum.Material.Glass),
		piece(folder, Vector3.new(3.8, 0.4, 0.3), Color3.fromRGB(235, 244, 255), Enum.Material.Neon),
		piece(folder, Vector3.new(4, 0.4, 0.3), Color3.fromRGB(255, 40, 50), Enum.Material.Neon),
		piece(folder, Vector3.new(3, 0.3, 8), GLOWS[rng:NextInteger(1, #GLOWS)], Enum.Material.Neon),
	}
	local side = if i % 2 == 0 then 1 else -1
	local low = i % 4 < 2
	table.insert(cars, {
		-- Oncoming on the left, away on the right.
		dir = side,
		x = side * (if low then 22 + rng:NextNumber() * 20 else 28 + rng:NextNumber() * 16),
		y = if low then -66 + rng:NextNumber() * 8 else -34 + rng:NextInteger(0, 4) * 15,
		at = rng:NextNumber() * LENGTH,
		speed = 50 + rng:NextNumber() * 60,
	})
	for _, p in group do
		table.insert(parts, p)
	end
end

function City.start()
	local rng = Random.new(7)
	local folder = Instance.new("Folder")
	folder.Name = "Traffic"
	for i = 1, CARS do
		newCar(folder, rng, i)
	end
	folder.Parent = workspace

	rain = piece(workspace, Vector3.new(90, 1, 90), BODY, Enum.Material.SmoothPlastic)
	rain.Name = "Rain"
	rain.Transparency = 1
	local drops = Instance.new("ParticleEmitter")
	drops.Color = ColorSequence.new(Color3.fromRGB(176, 200, 255))
	drops.LightEmission = 0.3
	drops.LightInfluence = 0
	drops.Transparency = NumberSequence.new(0.55)
	drops.Size = NumberSequence.new(0.35)
	drops.Squash = NumberSequence.new(3)
	drops.Orientation = Enum.ParticleOrientation.VelocityParallel
	drops.EmissionDirection = Enum.NormalId.Bottom
	drops.Speed = NumberRange.new(95, 115)
	drops.Lifetime = NumberRange.new(0.7)
	drops.Rate = 420
	drops.Parent = rain

	task.spawn(function()
		local courses = workspace:WaitForChild("Courses")
		local function add(d)
			if d.Name == "Rotor" and d:IsA("Model") then
				rotors[d] = d:GetAttribute("Speed") or 0.5
			end
		end
		courses.DescendantAdded:Connect(add)
		for _, d in courses:GetDescendants() do
			add(d)
		end
	end)
end

function City.update(dt, eye, origin)
	-- Keep the rain over the runner, a little ahead of where they are going.
	rain.CFrame = CFrame.new(eye + Vector3.new(0, 38, 0))

	local start = origin.Z + 250
	for i, car in cars do
		car.at = (car.at + car.speed * dt) % LENGTH
		local z = if car.dir > 0 then start - car.at else start - LENGTH + car.at
		local cf = CFrame.new(origin.X + car.x, origin.Y + car.y, z)
		if car.dir < 0 then
			cf *= CFrame.Angles(0, math.pi, 0)
		end
		for k, offset in OFFSETS do
			frames[(i - 1) * #OFFSETS + k] = cf * offset
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	for rotor, speed in rotors do
		local pivot = rotor:GetPivot()
		if (pivot.Position - eye).Magnitude < 450 then
			rotor:PivotTo(pivot * CFrame.Angles(0, speed * dt, 0))
		end
	end
end

return City
