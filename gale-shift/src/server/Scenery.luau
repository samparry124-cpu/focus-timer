-- Turns course data into parts, and adds the sea, sky, turbines and skyline.
local Lighting = game:GetService("Lighting")

local Scenery = {}

local C = {
	tower = Color3.fromRGB(62, 58, 92),
	roof = Color3.fromRGB(104, 98, 138),
	slab = Color3.fromRGB(88, 82, 122),
	barrier = Color3.fromRGB(46, 130, 128),
	guide = Color3.fromRGB(214, 128, 66),
	lip = Color3.fromRGB(255, 168, 92),
	window = Color3.fromRGB(255, 206, 140),
	mint = Color3.fromRGB(132, 240, 208),
	sea = Color3.fromRGB(28, 44, 78),
	turbine = Color3.fromRGB(196, 190, 214),
	far = Color3.fromRGB(70, 62, 104),
}

local function part(parent, name, cf, size, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function glow(parent, name, cf, size, color)
	local p = part(parent, name, cf, size, color, Enum.Material.Neon)
	p.CastShadow = false
	return p
end

local function tower(parent, box, rng)
	local s, cf = box.size, box.cf
	local top = cf * CFrame.new(0, s.Y / 2, 0)
	part(parent, "Tower", cf * CFrame.new(0, -0.5, 0), Vector3.new(s.X, s.Y - 1, s.Z), C.tower, Enum.Material.Concrete)
	part(parent, "Roof", top * CFrame.new(0, -0.5, 0), Vector3.new(s.X, 1, s.Z), C.roof)
	-- Copper lips mark the edges you jump from and land on.
	for _, side in { -1, 1 } do
		glow(parent, "Lip", top * CFrame.new(0, -0.25, side * (s.Z / 2 + 0.05)), Vector3.new(s.X, 0.3, 0.1), C.lip)
	end
	-- Lit windows on the two sides.
	for _, side in { -1, 1 } do
		for row = 1, math.min(math.floor(s.Y / 9), 7) do
			for z = -s.Z / 2 + 4, s.Z / 2 - 4, 7 do
				if rng:NextNumber() < 0.4 then
					glow(
						parent,
						"Window",
						top * CFrame.new(side * (s.X / 2 + 0.05), -row * 9, z),
						Vector3.new(0.1, 2.5, 3.5),
						C.window
					)
				end
			end
		end
	end
end

local function updraft(parent, box)
	local base = box.cf * CFrame.new(0, -box.size.Y / 2, 0)
	local column = glow(parent, "Updraft", box.cf, box.size, C.mint)
	column.Transparency = 0.93
	local vent = part(parent, "Vent", base, Vector3.new(box.size.X, 2, box.size.Z), C.barrier, Enum.Material.DiamondPlate)
	local wind = Instance.new("ParticleEmitter")
	wind.Color = ColorSequence.new(C.mint)
	wind.LightEmission = 0.6
	wind.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	wind.Size = NumberSequence.new(0.5)
	wind.Squash = NumberSequence.new(2)
	wind.Speed = NumberRange.new(45, 60)
	wind.Lifetime = NumberRange.new(box.size.Y / 55)
	wind.Rate = 90
	wind.EmissionDirection = Enum.NormalId.Top
	wind.Parent = vent
end

local function turbine(parent, pos, scale, rng)
	local hub = CFrame.new(pos + Vector3.new(0, 90 * scale, 0))
	part(
		parent,
		"Mast",
		CFrame.new(pos + Vector3.new(0, 45 * scale, 4 * scale)),
		Vector3.new(4, 90, 4) * scale,
		C.turbine
	)
	part(parent, "Nacelle", hub * CFrame.new(0, 0, 3 * scale), Vector3.new(6, 6, 12) * scale, C.turbine)
	local rotor = Instance.new("Model")
	rotor.Name = "Rotor"
	rotor:SetAttribute("Speed", 0.5 + rng:NextNumber() * 0.5)
	local nose = part(rotor, "Nose", hub * CFrame.new(0, 0, -4 * scale), Vector3.new(5, 5, 3) * scale, C.guide)
	for i = 0, 2 do
		local cf = nose.CFrame * CFrame.Angles(0, 0, i * math.pi * 2 / 3) * CFrame.new(0, 24 * scale, 0)
		part(rotor, "Blade", cf, Vector3.new(4, 46, 0.8) * scale, C.turbine)
	end
	rotor.PrimaryPart = nose
	rotor.Parent = parent
end

local function course(root, level)
	local folder = Instance.new("Folder")
	folder.Name = level.name
	local rng = Random.new(level.id * 97)
	for _, box in level.boxes do
		if box.kind == "tower" then
			tower(folder, box, rng)
		elseif box.kind == "updraft" then
			updraft(folder, box)
		elseif box.kind == "guide" then
			part(folder, "Guide", box.cf, box.size, C.guide, Enum.Material.Metal)
		elseif box.kind == "barrier" then
			part(folder, "Pipe", box.cf, box.size, C.barrier, Enum.Material.Metal)
			glow(
				folder,
				"PipeEdge",
				box.cf * CFrame.new(0, -box.size.Y / 2 + 0.2, box.size.Z / 2 + 0.05),
				Vector3.new(box.size.X, 0.4, 0.1),
				C.lip
			)
		else
			part(folder, "Slab", box.cf, box.size, C.slab, Enum.Material.Metal)
		end
	end
	for _, z in level.zips do
		local mid, len = (z.a + z.b) / 2, (z.b - z.a).Magnitude
		glow(folder, "Cable", CFrame.lookAt(mid, z.b), Vector3.new(0.25, 0.25, len), C.lip)
		for _, e in { z.a, z.b } do
			part(folder, "Pylon", CFrame.new(e + Vector3.new(0, 1, 0)), Vector3.new(5, 0.6, 0.6), C.guide)
		end
	end

	-- Turbines and skyline on both sides of the route, clear of it.
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, box in level.boxes do
		lo, hi = lo:Min(box.cf.Position), hi:Max(box.cf.Position)
	end
	local sea = level.origin.Y - 74
	for z = lo.Z - 150, hi.Z + 100, 130 do
		for _, side in { -1, 1 } do
			local edge = if side < 0 then lo.X else hi.X
			turbine(
				folder,
				Vector3.new(edge + side * (110 + rng:NextNumber() * 90), sea, z + rng:NextNumber() * 50),
				0.9 + rng:NextNumber() * 0.7,
				rng
			)
			for _ = 1, 3 do
				local w, h = 24 + rng:NextNumber() * 40, 40 + rng:NextNumber() * 110
				part(
					folder,
					"Skyline",
					CFrame.new(edge + side * (260 + rng:NextNumber() * 200), sea + h / 2, z + rng:NextNumber() * 120),
					Vector3.new(w, h, w),
					C.far
				)
			end
		end
	end
	folder.Parent = root
end

local function sky()
	Lighting.ClockTime = 18.1
	Lighting.GeographicLatitude = 20
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(92, 80, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 112, 158)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	local air = Instance.new("Atmosphere")
	air.Density = 0.32
	air.Offset = 0.2
	air.Color = Color3.fromRGB(236, 168, 150)
	air.Decay = Color3.fromRGB(88, 70, 130)
	air.Glare = 0.4
	air.Haze = 1.8
	air.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.5
	bloom.Size = 20
	bloom.Threshold = 1.4
	bloom.Parent = Lighting
end

function Scenery.build(levels)
	sky()
	local root = Instance.new("Folder")
	root.Name = "Courses"
	for _, level in ipairs(levels) do
		course(root, level)
		-- Parts are at most 2048 studs wide, so each course gets its own stretch of sea.
		for z = 0, 1 do
			part(
				root,
				"Sea",
				CFrame.new(level.origin + Vector3.new(0, levels.SeaLevel - 2, 700 - z * 2000)),
				Vector3.new(1500, 2, 2000),
				C.sea,
				Enum.Material.Glass
			).Reflectance = 0.15
		end
	end
	-- Somewhere for characters to appear before the client takes over.
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.CFrame = CFrame.new(levels[1].origin)
	spawn.Parent = root
	root.Parent = workspace
end

return Scenery
