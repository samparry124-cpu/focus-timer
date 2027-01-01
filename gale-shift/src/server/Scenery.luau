-- Turns course data into parts and builds the neon city around them.
-- Everything is made from plain parts: no uploaded or free models, so no outside scripts.
local Lighting = game:GetService("Lighting")

local Scenery = {}

local C = {
	tower = Color3.fromRGB(30, 30, 46),
	roof = Color3.fromRGB(74, 76, 104),
	slab = Color3.fromRGB(70, 66, 100),
	barrier = Color3.fromRGB(50, 54, 74),
	guide = Color3.fromRGB(226, 110, 52), -- kept for surfaces the runner can use
	lip = Color3.fromRGB(255, 146, 70),
	mint = Color3.fromRGB(96, 255, 206),
	street = Color3.fromRGB(14, 14, 26),
}
local CITY = {
	Color3.fromRGB(20, 20, 34),
	Color3.fromRGB(28, 24, 44),
	Color3.fromRGB(18, 28, 42),
	Color3.fromRGB(34, 26, 40),
}
local NEON = {
	Color3.fromRGB(255, 48, 140),
	Color3.fromRGB(38, 208, 255),
	Color3.fromRGB(150, 84, 255),
	Color3.fromRGB(64, 255, 190),
	Color3.fromRGB(255, 72, 72),
}
local WINDOWS = {
	Color3.fromRGB(150, 120, 84),
	Color3.fromRGB(70, 116, 140),
	Color3.fromRGB(112, 78, 140),
}
-- Shops and brands of this city. All made up.
local SIGNS = {
	"MIDNIGHT NOODLE", "RAIN OR SHINE", "VANTA CLINIC", "ORRERY CREDIT", "OPEN 25 HOURS", "SKYDOCK 9",
	"TIN MOTH BAR", "GLASS GARDEN", "SECOND SKIN", "LOW ORBIT TEA", "PIXEL & SONS", "DREAM REPAIR",
}
local TALL_SIGNS = { "夜市", "拉麺", "電気", "茶", "HOTEL", "BAR", "SYNTH", "ARCADE" }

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

local function pick(rng, list)
	return list[rng:NextInteger(1, #list)]
end

-- Course pieces ---------------------------------------------------------

local function tower(parent, box, rng)
	local s, cf = box.size, box.cf
	local top = cf * CFrame.new(0, s.Y / 2, 0)
	part(parent, "Tower", cf * CFrame.new(0, -0.5, 0), Vector3.new(s.X, s.Y - 1, s.Z), C.tower, Enum.Material.Metal)
	part(parent, "Roof", top * CFrame.new(0, -0.5, 0), Vector3.new(s.X, 1, s.Z), C.roof, Enum.Material.Concrete).Reflectance = 0.06
	-- Orange lips mark the edges you jump from and land on.
	for _, side in { -1, 1 } do
		local lip = glow(parent, "Lip", top * CFrame.new(0, -0.25, side * (s.Z / 2 + 0.05)), Vector3.new(s.X, 0.35, 0.1), C.lip)
		-- The same strip on top of the roof, so the edge shows from a run-up.
		glow(parent, "Edge", top * CFrame.new(0, 0.02, side * (s.Z / 2 - 0.35)), Vector3.new(s.X, 0.1, 0.7), C.lip)
		local light = Instance.new("PointLight")
		light.Color = C.lip
		light.Range = 26
		light.Brightness = 1.2
		light.Parent = lip
	end
	local trim = pick(rng, NEON)
	for _, side in { -1, 1 } do
		glow(parent, "Trim", top * CFrame.new(side * (s.X / 2 + 0.05), -0.7, 0), Vector3.new(0.1, 0.25, s.Z), trim)
		for row = 1, math.min(math.floor(s.Y / 9), 6) do
			local len = s.Z * (0.3 + rng:NextNumber() * 0.5)
			local z = (rng:NextNumber() - 0.5) * (s.Z - len)
			glow(
				parent,
				"Windows",
				top * CFrame.new(side * (s.X / 2 + 0.05), -row * 9, z),
				Vector3.new(0.1, 2.2, len),
				pick(rng, WINDOWS)
			)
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
	wind.LightEmission = 0.8
	wind.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.3),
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

local function guide(parent, box)
	part(parent, "Guide", box.cf, box.size, C.guide, Enum.Material.Metal)
	-- Bright bands so a wall reads as runnable from a distance.
	if box.size.Z > 10 then
		for _, side in { -1, 1 } do
			for _, y in { -0.25, 0, 0.25 } do
				glow(
					parent,
					"Band",
					box.cf * CFrame.new(side * (box.size.X / 2 + 0.05), y * box.size.Y, 0),
					Vector3.new(0.1, 0.3, box.size.Z),
					C.lip
				)
			end
		end
	end
end

-- City ------------------------------------------------------------------

-- A lit sign on the face of a building. `cf` faces outwards along its -Z.
local function sign(parent, cf, size, text, color, vertical)
	part(parent, "SignBack", cf * CFrame.new(0, 0, 0.3), size + Vector3.new(0.8, 0.8, 0.2), C.street)
	local board = part(parent, "Sign", cf, size, color:Lerp(C.street, 0.82))
	for _, side in { -1, 1 } do
		glow(
			parent,
			"SignEdge",
			cf * CFrame.new(0, side * size.Y / 2, -0.1),
			Vector3.new(size.X, 0.5, 0.5),
			color
		)
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 10
	gui.LightInfluence = 0
	gui.Brightness = 2
	gui.MaxDistance = 700
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.9, 0.86)
	label.Position = UDim2.fromScale(0.05, 0.07)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.25)
	label.TextScaled = true
	if vertical then
		local letters = {}
		for _, code in utf8.codes(text) do
			table.insert(letters, utf8.char(code))
		end
		text = table.concat(letters, "\n")
	end
	label.Text = text
	label.Parent = gui
	gui.Parent = board
end

-- Slowly turning ring over a rooftop; the client spins anything named Rotor.
local function hologram(parent, pos, radius, color, rng)
	local rotor = Instance.new("Model")
	rotor.Name = "Rotor"
	rotor:SetAttribute("Speed", 0.3 + rng:NextNumber() * 0.5)
	local core = glow(rotor, "Core", CFrame.new(pos) * CFrame.Angles(math.pi / 4, 0, math.pi / 4), Vector3.one * radius * 0.5, color)
	core.Transparency = 0.45
	for i = 0, 7 do
		local seg = glow(
			rotor,
			"Ring",
			CFrame.new(pos) * CFrame.Angles(0, i * math.pi / 4, 0) * CFrame.new(0, 0, radius),
			Vector3.new(radius * 0.6, 1.2, 0.4),
			color
		)
		seg.Transparency = 0.3
	end
	rotor.WorldPivot = CFrame.new(pos)
	rotor.Parent = parent
end

-- toRoute: -1 or 1, the X direction in which the course lies.
local function building(parent, x, z, ground, near, toRoute, rng)
	local w, d = 30 + rng:NextNumber() * 22, 30 + rng:NextNumber() * 22
	local h = if near then 70 + rng:NextNumber() * 150 else 150 + rng:NextNumber() * 260
	local color, neon = pick(rng, CITY), pick(rng, NEON)
	local base = CFrame.new(x, ground, z)
	part(parent, "Block", base * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d), color, if near then Enum.Material.Metal else nil)
	local topW, topH = w * (0.5 + rng:NextNumber() * 0.25), 14 + rng:NextNumber() * 40
	part(parent, "Crown", base * CFrame.new(0, h + topH / 2, 0), Vector3.new(topW, topH, topW), color)

	local face = toRoute * (w / 2 + 0.1)
	-- Strips of lit floors on the face you can see.
	for _ = 1, if near then 5 else 3 do
		local len = d * (0.35 + rng:NextNumber() * 0.5)
		glow(
			parent,
			"Floor",
			base * CFrame.new(face, h * (0.12 + rng:NextNumber() * 0.8), (rng:NextNumber() - 0.5) * (d - len)),
			Vector3.new(0.2, if near then 2 else 3.5, len),
			pick(rng, WINDOWS)
		)
	end
	-- One corner outlined in neon.
	if rng:NextNumber() < 0.6 then
		local corner = if rng:NextNumber() < 0.5 then -1 else 1
		glow(parent, "Edge", base * CFrame.new(face, h / 2, corner * d / 2), Vector3.new(0.7, h, 0.7), neon)
	end
	if rng:NextNumber() < 0.35 then
		glow(parent, "Halo", base * CFrame.new(0, h, 0), Vector3.new(w + 0.8, 0.8, d + 0.8), neon)
	end
	if near then
		local out = CFrame.lookAt(Vector3.zero, Vector3.new(toRoute, 0, 0))
		local roll = rng:NextNumber()
		if roll < 0.35 then
			local y = math.min(h - 14, 60 + rng:NextNumber() * 50)
			sign(parent, base * CFrame.new(face + toRoute, y, 0) * out, Vector3.new(d * 0.85, 11, 0.6), pick(rng, SIGNS), neon)
		elseif roll < 0.65 then
			local y = math.min(h - 22, 62 + rng:NextNumber() * 40)
			sign(parent, base * CFrame.new(face + toRoute, y, d * 0.25) * out, Vector3.new(8, 34, 0.6), pick(rng, TALL_SIGNS), neon, true)
		elseif roll < 0.8 then
			hologram(parent, Vector3.new(x, ground + h + topH + 16, z), 9 + rng:NextNumber() * 6, neon, rng)
		end
	else
		local mast = base * CFrame.new(0, h + topH + 15, 0)
		part(parent, "Mast", mast, Vector3.new(1.2, 30, 1.2), color)
		glow(parent, "Beacon", mast * CFrame.new(0, 15.5, 0), Vector3.new(2, 2, 2), NEON[5])
	end
end

-- Horizontal gap between a point and the course, so nothing is built in the way.
local function clearance(level, x, z)
	local best, side = math.huge, 1
	local function consider(cx, cz, hx, hz)
		local dx, dz = math.max(math.abs(x - cx) - hx, 0), math.max(math.abs(z - cz) - hz, 0)
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist < best then
			best, side = dist, if cx < x then -1 else 1
		end
	end
	for _, b in level.boxes do
		consider(b.cf.Position.X, b.cf.Position.Z, b.size.X / 2, b.size.Z / 2)
	end
	for _, c in level.zips do
		local mid, half = (c.a + c.b) / 2, (c.b - c.a) / 2
		consider(mid.X, mid.Z, math.abs(half.X), math.abs(half.Z))
	end
	return best, side
end

local function city(parent, level, ground)
	local rng = Random.new(level.id * 131)
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, b in level.boxes do
		lo, hi = lo:Min(b.cf.Position - b.size / 2), hi:Max(b.cf.Position + b.size / 2)
	end
	for x = lo.X - 330, hi.X + 330, 74 do
		for z = lo.Z - 330, hi.Z + 330, 74 do
			local px, pz = x + (rng:NextNumber() - 0.5) * 20, z + (rng:NextNumber() - 0.5) * 20
			local gap, side = clearance(level, px, pz)
			-- 62 leaves a canyon wide enough for the flying traffic.
			if gap > 62 and gap < 330 then
				building(parent, px, pz, ground, gap < 150, side, rng)
			end
		end
	end
	-- Light trails of the streets far below.
	for i = 1, 14 do
		local z = lo.Z + (hi.Z - lo.Z) * (i - 0.5) / 14
		glow(
			parent,
			"Street",
			CFrame.new((lo.X + hi.X) / 2, ground + 0.2, z),
			Vector3.new(hi.X - lo.X + 500, 0.3, 1.2),
			if i % 2 == 0 then NEON[1] else NEON[2]
		).Transparency = 0.35
	end
end

local function course(root, level, ground)
	local folder = Instance.new("Folder")
	folder.Name = level.name
	local rng = Random.new(level.id * 97)
	for _, box in level.boxes do
		if box.kind == "tower" then
			tower(folder, box, rng)
		elseif box.kind == "updraft" then
			updraft(folder, box)
		elseif box.kind == "guide" then
			guide(folder, box)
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
			for _, side in { -1, 1 } do
				glow(
					folder,
					"Lip",
					box.cf * CFrame.new(0, box.size.Y / 2 - 0.2, side * (box.size.Z / 2 + 0.05)),
					Vector3.new(box.size.X, 0.3, 0.1),
					C.lip
				)
			end
		end
	end
	for _, z in level.zips do
		local mid, len = (z.a + z.b) / 2, (z.b - z.a).Magnitude
		glow(folder, "Cable", CFrame.lookAt(mid, z.b), Vector3.new(0.25, 0.25, len), C.lip)
		for _, e in { z.a, z.b } do
			part(folder, "Pylon", CFrame.new(e + Vector3.new(0, 1, 0)), Vector3.new(5, 0.6, 0.6), C.guide)
		end
	end
	city(folder, level, ground)
	folder.Parent = root
end

local function effect(class, props)
	local e = Instance.new(class)
	for k, v in props do
		e[k] = v
	end
	e.Parent = Lighting
end

local function sky()
	Lighting.ClockTime = 0.5
	Lighting.Brightness = 1.6
	Lighting.ExposureCompensation = 0.35
	Lighting.Ambient = Color3.fromRGB(88, 76, 124)
	Lighting.OutdoorAmbient = Color3.fromRGB(104, 92, 150)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 1
	effect("Atmosphere", {
		Density = 0.36,
		Offset = 0,
		Color = Color3.fromRGB(120, 70, 160),
		Decay = Color3.fromRGB(30, 60, 120),
		Glare = 0,
		Haze = 2.2,
	})
	effect("BloomEffect", { Intensity = 0.8, Size = 26, Threshold = 1.1 })
	effect("ColorCorrectionEffect", { Contrast = 0.12, Saturation = 0.18 })
end

function Scenery.build(levels)
	sky()
	local root = Instance.new("Folder")
	root.Name = "Courses"
	for _, level in ipairs(levels) do
		course(root, level, level.origin.Y + levels.StreetLevel)
		-- Parts are at most 2048 studs wide, so each course gets its own ground.
		for z = 0, 1 do
			part(
				root,
				"Ground",
				CFrame.new(level.origin + Vector3.new(0, levels.StreetLevel - 1, 700 - z * 2000)),
				Vector3.new(1500, 2, 2000),
				C.street
			).Reflectance = 0.25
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
