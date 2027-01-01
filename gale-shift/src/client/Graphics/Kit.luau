-- Small helpers every scenery module builds with. Parts are decoration only:
-- collision comes from the course data, never from these.
local Kit = {}

Kit.Colors = {
	guide = Color3.fromRGB(255, 128, 44), -- only ever used on things the runner can use
	guideDark = Color3.fromRGB(92, 44, 26),
	air = Color3.fromRGB(96, 255, 206),
	metal = Color3.fromRGB(58, 62, 80),
	dark = Color3.fromRGB(20, 21, 32),
	concrete = Color3.fromRGB(74, 78, 98),
	glass = Color3.fromRGB(16, 24, 42),
	white = Color3.fromRGB(226, 238, 255),
	paint = Color3.fromRGB(246, 244, 232), -- lines painted on floors
	red = Color3.fromRGB(255, 46, 58),
}
Kit.Neon = {
	Color3.fromRGB(255, 42, 138),
	Color3.fromRGB(30, 200, 255),
	Color3.fromRGB(146, 78, 255),
	Color3.fromRGB(52, 255, 186),
	Color3.fromRGB(255, 70, 90),
}
Kit.Windows = {
	Color3.fromRGB(214, 158, 92),
	Color3.fromRGB(190, 126, 66),
	Color3.fromRGB(108, 164, 196),
	Color3.fromRGB(72, 116, 158),
	Color3.fromRGB(162, 96, 176),
}

-- Long builds give the frame back every few hundred parts. `stop` is set when
-- the player has already moved on to another course.
local made = 0
Kit.stop = nil
Kit.batch = 300

local function count()
	made += 1
	if made >= Kit.batch then
		made = 0
		task.wait()
		if Kit.stop and Kit.stop() then
			error("build cancelled", 0)
		end
	end
end

local function base(class, parent, name, cf, size, color, material, transparency)
	count()
	local p = Instance.new(class)
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	-- Small trim costs shadow time and adds nothing to the picture.
	p.CastShadow = material ~= Enum.Material.Neon and size.X * size.Y * size.Z > 400
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency or 0
	p.Size = size
	p.CFrame = cf
	return p
end

function Kit.part(parent, name, cf, size, color, material, transparency)
	local p = base("Part", parent, name, cf, size, color, material, transparency)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function Kit.glow(parent, name, cf, size, color, transparency)
	return Kit.part(parent, name, cf, size, color, Enum.Material.Neon, transparency)
end

-- Cylinder along the frame's X axis.
function Kit.tube(parent, name, cf, radius, length, color, material, transparency)
	local p = base("Part", parent, name, cf, Vector3.new(length, radius * 2, radius * 2), color, material, transparency)
	p.Shape = Enum.PartType.Cylinder
	p.Parent = parent
	return p
end

-- Upright cylinder.
function Kit.column(parent, name, cf, radius, height, color, material, transparency)
	return Kit.tube(parent, name, cf * CFrame.Angles(0, 0, math.pi / 2), radius, height, color, material, transparency)
end

function Kit.wedge(parent, name, cf, size, color, material, transparency)
	local p = base("WedgePart", parent, name, cf, size, color, material, transparency)
	p.Parent = parent
	return p
end

function Kit.light(parent, class, color, range, brightness, props)
	local l = Instance.new(class)
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	for k, v in props or {} do
		l[k] = v
	end
	l.Parent = parent
	return l
end

-- Soft shaft of light between two points fixed to `part` (offsets in its space).
function Kit.shaft(part, from, to, width0, width1, color, transparency)
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = from, to
	a.Parent, b.Parent = part, part
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Width0, beam.Width1 = width0, width1
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = part
	return beam
end

function Kit.pick(rng, list)
	return list[rng:NextInteger(1, #list)]
end

function Kit.chance(rng, p)
	return rng:NextNumber() < p
end

function Kit.between(rng, a, b)
	return a + (b - a) * rng:NextNumber()
end

-- Frame at `pos` whose front (-Z) looks along `dir`.
function Kit.facing(pos, dir)
	return CFrame.lookAt(pos, pos + dir)
end

function Kit.folder(name, parent)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

return Kit
