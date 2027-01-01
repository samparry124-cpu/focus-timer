-- Dresses the collision boxes of a course. Anything solid here fills its box,
-- and nothing decorative sticks up where the runner could hit it.
local Kit = require(script.Parent.Kit)
local Skyline = require(script.Parent.Skyline)

local Course = {}

local M = Enum.Material
local C = Kit.Colors
local ROOF = { Color3.fromRGB(62, 66, 86), M.Concrete }

local function chevron(parent, cf, size, color, transparency)
	-- Lies flat on `cf` as two bars meeting at a tip that points along -Z.
	for _, s in { -1, 1 } do
		Kit.glow(parent, "Chevron", cf * CFrame.new(s * size * 0.3, 0, 0) * CFrame.Angles(0, -s * 0.8, 0), Vector3.new(size * 0.86, 0.08, size * 0.2), color, transparency)
	end
end

-- Flat puddle made of overlapping discs of dark glass.
local function puddle(ctx, at, r)
	local rng = ctx.rng
	for i = 1, 3 do
		local rr = r * Kit.between(rng, 0.5, 1)
		local p = Kit.column(
			ctx.detail,
			"Puddle",
			at * CFrame.new(Kit.between(rng, -r, r) * 0.6, 0.015 + i * 0.006, Kit.between(rng, -r, r) * 0.6),
			rr,
			0.03,
			Color3.fromRGB(48, 56, 82),
			M.Glass,
			0.4
		)
		p.Reflectance = 0.3
	end
	-- A breath of colour, as if a sign were mirrored in the water.
	Kit.column(ctx.detail, "Sheen", at * CFrame.new(0, 0.05, 0), r * 0.4, 0.02, Kit.pick(rng, Kit.Neon), M.Neon, 0.94)
end

local function lamp(ctx, top, x, z, side, color)
	-- Bolted to the outside of the tower, leaning in over the edge.
	local pole = top * CFrame.new(x + side * 0.5, 3.5, z)
	Kit.part(ctx.base, "Pole", pole, Vector3.new(0.4, 13, 0.4), C.metal, M.Metal)
	Kit.part(ctx.base, "Arm", pole * CFrame.new(-side * 1, 6.4, 0), Vector3.new(2.4, 0.3, 0.3), C.metal, M.Metal)
	local head = Kit.glow(ctx.base, "LampHead", pole * CFrame.new(-side * 2, 6.2, 0), Vector3.new(1.4, 0.2, 0.7), color)
	Kit.light(head, "SpotLight", color, 34, 5, { Face = Enum.NormalId.Bottom, Angle = 110 })
	Kit.shaft(head, Vector3.zero, Vector3.new(0, -9.5, 0), 1, 9, color, 0.82)
end

local function roofDeck(ctx, box, index)
	local rng, s = ctx.rng, box.size
	local top = box.cf * CFrame.new(0, s.Y / 2, 0)
	local foot = box.cf * CFrame.new(0, -s.Y / 2, 0)
	local wall = { Color3.fromRGB(58, 62, 86), M.Concrete }
	Kit.part(ctx.base, "Tower", box.cf * CFrame.new(0, -0.5, 0), s - Vector3.new(0, 1, 0), wall[1], wall[2])
	Kit.part(ctx.base, "Roof", top * CFrame.new(0, -0.5, 0), Vector3.new(s.X, 1, s.Z), ROOF[1], ROOF[2])

	-- All four walls get windows; the top two studs stay clear for the edge trim.
	for _, side in { -1, 1 } do
		Skyline.facade(ctx, Kit.facing((foot * CFrame.new(0, 0, side * s.Z / 2)).Position, Vector3.new(0, 0, side)), s.X, s.Y - 3, wall, side > 0, 16)
		Skyline.facade(ctx, Kit.facing((foot * CFrame.new(side * s.X / 2, 0, 0)).Position, Vector3.new(side, 0, 0)), s.Z, s.Y - 3, wall, false, 16)
	end

	-- Orange marks the edges you jump from and land on, on top and on the face.
	for _, side in { -1, 1 } do
		local lip = Kit.glow(ctx.base, "Lip", top * CFrame.new(0, -0.3, side * (s.Z / 2 + 0.1)), Vector3.new(s.X, 0.5, 0.2), C.guide)
		Kit.glow(ctx.base, "Lip", top * CFrame.new(0, 0.02, side * (s.Z / 2 - 0.3)), Vector3.new(s.X, 0.1, 0.6), C.guide)
		Kit.light(lip, "PointLight", C.guide, 22, 1.4)
		-- Worn hazard blocks behind the line.
		for x = -s.X / 2 + 1.5, s.X / 2 - 1.5, 3 do
			Kit.part(ctx.detail, "Hazard", top * CFrame.new(x, 0.012, side * (s.Z / 2 - 1.5)) * CFrame.Angles(0, 0.6, 0), Vector3.new(0.8, 0.03, 1.5), C.guideDark)
		end
	end
	for _, side in { -1, 1 } do
		Kit.glow(ctx.base, "Trim", top * CFrame.new(side * (s.X / 2 + 0.1), -0.6, 0), Vector3.new(0.2, 0.3, s.Z), Kit.Neon[index % #Kit.Neon + 1])
		-- Cable trays and pipes hang off the sides.
		Kit.tube(ctx.detail, "Pipe", top * CFrame.new(side * (s.X / 2 + 0.7), -2.4, 0) * CFrame.Angles(0, math.pi / 2, 0), 0.5, s.Z * 0.9, C.metal, M.CorrodedMetal)
		Kit.tube(ctx.detail, "Pipe", top * CFrame.new(side * (s.X / 2 + 0.6), -3.6, 0) * CFrame.Angles(0, math.pi / 2, 0), 0.3, s.Z * 0.7, C.guideDark, M.Metal)
	end

	-- Roof panels: thin seams, drains and standing water.
	for z = -s.Z / 2 + 8, s.Z / 2 - 8, 8 do
		Kit.part(ctx.detail, "Seam", top * CFrame.new(0, 0.005, z), Vector3.new(s.X, 0.03, 0.12), C.dark)
	end
	for x = -s.X / 2 + 8, s.X / 2 - 8, 8 do
		Kit.part(ctx.detail, "Seam", top * CFrame.new(x, 0.005, 0), Vector3.new(0.12, 0.03, s.Z), C.dark)
	end
	for _ = 1, math.floor(s.X * s.Z / 260) do
		puddle(ctx, top * CFrame.new(Kit.between(rng, -0.4, 0.4) * s.X, 0, Kit.between(rng, -0.42, 0.42) * s.Z), Kit.between(rng, 1.5, 3.6))
	end
	Kit.part(ctx.detail, "Grate", top * CFrame.new(-s.X * 0.28, 0.01, s.Z * 0.1), Vector3.new(3, 0.06, 5), C.metal, M.DiamondPlate)

	-- Roof number, painted large like a landing pad.
	local pad = Kit.part(ctx.detail, "Pad", top * CFrame.new(0, 0.01, 0), Vector3.new(12, 0.04, 12), ROOF[1], ROOF[2], 1)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.MaxDistance = 160
	local number = Instance.new("TextLabel")
	number.BackgroundTransparency = 1
	number.Size = UDim2.fromScale(1, 1)
	number.Font = Enum.Font.GothamBlack
	number.TextScaled = true
	number.TextTransparency = 0.55
	number.TextColor3 = C.white
	number.Text = string.format("%02d", index)
	number.Parent = gui
	gui.Parent = pad

	local tint = if index % 2 == 0 then Color3.fromRGB(150, 206, 255) else Color3.fromRGB(255, 176, 214)
	lamp(ctx, top, s.X / 2, s.Z * 0.28, 1, tint)
	lamp(ctx, top, -s.X / 2, -s.Z * 0.28, -1, tint)
end

-- Rooftop machinery. It is solid, low enough to vault, and fills its box.
local function prop(ctx, box, index)
	local s, cf = box.size, box.cf
	local kind = index % 3
	if kind == 0 then
		Kit.part(ctx.base, "Cooler", cf, s, Color3.fromRGB(96, 102, 120), M.Metal)
		Kit.column(ctx.base, "FanWell", cf * CFrame.new(0, s.Y / 2, 0), math.min(s.X, s.Z) * 0.4, 0.1, C.dark)
		for i = 0, 2 do
			Kit.part(ctx.detail, "FanGuard", cf * CFrame.new(0, s.Y / 2 + 0.06, 0) * CFrame.Angles(0, i * math.pi / 3, 0), Vector3.new(0.12, 0.06, math.min(s.X, s.Z) * 0.8), C.metal, M.Metal)
		end
		for i = -2, 2 do
			Kit.part(ctx.detail, "Louvre", cf * CFrame.new(0, i * s.Y * 0.15, s.Z / 2 + 0.03), Vector3.new(s.X * 0.8, 0.12, 0.06), C.dark)
		end
	elseif kind == 1 then
		Kit.part(ctx.base, "Skylight", cf * CFrame.new(0, -0.2, 0), s - Vector3.new(0, 0.4, 0), C.metal, M.Metal)
		local glow = Kit.glow(ctx.base, "Lit", cf * CFrame.new(0, s.Y / 2 - 0.2, 0), Vector3.new(s.X * 0.86, 0.4, s.Z * 0.86), Kit.Windows[1])
		Kit.light(glow, "PointLight", Kit.Windows[1], 16, 1.2)
		for i = -1, 1 do
			Kit.part(ctx.detail, "Bar", cf * CFrame.new(0, s.Y / 2, i * s.Z * 0.28), Vector3.new(s.X, 0.2, 0.25), C.metal, M.Metal)
		end
	else
		Kit.part(ctx.base, "Crate", cf, s, Color3.fromRGB(52, 70, 84), M.CorrodedMetal)
		for _, side in { -1, 1 } do
			Kit.part(ctx.detail, "Strap", cf * CFrame.new(0, 0, side * s.Z * 0.3), Vector3.new(s.X + 0.1, s.Y + 0.1, 0.3), C.dark, M.Metal)
		end
		Kit.glow(ctx.detail, "Status", cf * CFrame.new(0, s.Y * 0.3, s.Z / 2 + 0.03), Vector3.new(s.X * 0.4, 0.2, 0.06), Kit.Neon[2])
	end
end

local function runWall(ctx, box)
	local s, cf = box.size, box.cf
	Kit.part(ctx.base, "Wall", cf, s, C.guideDark, M.Metal)
	for _, side in { -1, 1 } do
		local face = cf * CFrame.new(side * s.X / 2, 0, 0)
		-- Steel panels with a gap of light between them.
		for _, y in { -0.5, -0.17, 0.17, 0.5 } do
			Kit.glow(ctx.base, "Band", face * CFrame.new(side * 0.06, y * (s.Y - 0.8), 0), Vector3.new(0.12, 0.35, s.Z), C.guide)
		end
		for z = -s.Z / 2 + 3, s.Z / 2 - 3, 6 do
			Kit.part(ctx.detail, "Rivets", face * CFrame.new(side * 0.05, 0, z + 3), Vector3.new(0.1, s.Y, 0.18), C.dark, M.Metal)
			-- Arrows run the way the course goes (-Z).
			for _, half in { -1, 1 } do
				Kit.glow(ctx.base, "Arrow", face * CFrame.new(side * 0.06, half * 0.62, z) * CFrame.Angles(-half * 0.75, 0, 0), Vector3.new(0.12, 0.3, 2), C.guide)
			end
		end
	end
	local light = Kit.part(ctx.base, "WallLight", cf, Vector3.new(0.2, 0.2, 0.2), C.dark, nil, 1)
	Kit.light(light, "PointLight", C.guide, 26, 1.5)
	for _, e in { -1, 1 } do
		Kit.part(ctx.base, "Strut", cf * CFrame.new(0, -s.Y / 2 - 20, e * s.Z * 0.35), Vector3.new(1.4, 40, 1.4), C.metal, M.Metal)
	end
end

local function rail(ctx, box)
	local s, cf = box.size, box.cf
	Kit.part(ctx.base, "Rail", cf, s, C.metal, M.Metal)
	Kit.glow(ctx.base, "RailTop", cf * CFrame.new(0, s.Y / 2 - 0.12, 0), s * Vector3.new(1, 0, 1) + Vector3.new(0.04, 0.3, 0.04), C.guide)
	for x = -s.X / 2 + 1.5, s.X / 2 - 1.5, 3 do
		Kit.part(ctx.detail, "Stripe", cf * CFrame.new(x, -0.2, s.Z / 2 + 0.03) * CFrame.Angles(0, 0, 0.6), Vector3.new(0.7, s.Y * 0.8, 0.06), C.guideDark)
	end
end

local function duct(ctx, box)
	local s, cf = box.size, box.cf
	local r = s.Z / 2
	for _, y in { -s.Y / 2 + r, s.Y / 2 - r } do
		Kit.tube(ctx.base, "Duct", cf * CFrame.new(0, y, 0), r, s.X, Color3.fromRGB(86, 94, 114), M.Metal)
		for x = -s.X / 2 + 2, s.X / 2, 5 do
			Kit.tube(ctx.detail, "Flange", cf * CFrame.new(x, y, 0), r + 0.15, 0.5, C.metal, M.CorrodedMetal)
		end
	end
	Kit.part(ctx.base, "Backing", cf, Vector3.new(s.X, s.Y - 2, 1), C.dark, M.Metal)
	-- A light line under it shows there is room to slide.
	local line = Kit.glow(ctx.base, "Under", cf * CFrame.new(0, -s.Y / 2 + 0.1, 0), Vector3.new(s.X, 0.2, 0.6), C.guide)
	Kit.light(line, "SurfaceLight", C.guide, 12, 3, { Face = Enum.NormalId.Bottom, Angle = 140 })
	for _, side in { -1, 1 } do
		Kit.part(ctx.base, "Post", cf * CFrame.new(side * (s.X / 2 + 0.6), -3, 0), Vector3.new(1.2, s.Y + 8, 2), C.metal, M.Metal)
	end
end

local function slab(ctx, box, ramp)
	local s, cf = box.size, box.cf
	Kit.part(ctx.base, "Slab", cf, s, if ramp then ROOF[1] else C.metal, if ramp then ROOF[2] else M.DiamondPlate)
	local top = cf * CFrame.new(0, s.Y / 2, 0)
	for _, side in { -1, 1 } do
		Kit.glow(ctx.base, "SlabEdge", top * CFrame.new(side * (s.X / 2 + 0.06), -0.2, 0), Vector3.new(0.12, 0.3, s.Z), C.guide)
		if not ramp then
			Kit.glow(ctx.base, "SlabEdge", top * CFrame.new(0, -0.2, side * (s.Z / 2 + 0.06)), Vector3.new(s.X, 0.3, 0.12), C.guide)
		end
	end
	if ramp then
		for z = -s.Z / 2 + 6, s.Z / 2 - 6, 8 do
			chevron(ctx.base, top * CFrame.new(0, 0.02, z), 5, C.guide, 0.2)
		end
		-- Thin sheet of running water.
		local water = Kit.part(ctx.detail, "Water", top * CFrame.new(0, 0.01, 0), Vector3.new(s.X * 0.96, 0.03, s.Z), Color3.fromRGB(40, 56, 84), M.Glass, 0.45)
		water.Reflectance = 0.25
	end
end

local function fan(ctx, box)
	local s = box.size
	local at = box.cf * CFrame.new(0, -s.Y / 2, 0)
	local r = math.min(s.X, s.Z) / 2
	Kit.part(ctx.base, "FanFrame", at * CFrame.new(0, -2, 0), Vector3.new(s.X, 3, s.Z), C.metal, M.DiamondPlate)
	local rim = Kit.column(ctx.base, "FanRim", at * CFrame.new(0, -0.3, 0), r, 0.5, C.air, M.Neon)
	Kit.column(ctx.base, "FanWell", at * CFrame.new(0, 0, 0), r - 0.5, 0.3, C.dark)
	Kit.light(rim, "PointLight", C.air, 50, 2.5)
	local blades = {}
	for i = 0, 5 do
		blades[i + 1] = Kit.part(ctx.base, "Blade", at, Vector3.new(r - 1, 0.25, 2.4), Color3.fromRGB(104, 112, 134), M.Metal)
	end
	local hub = Kit.column(ctx.base, "Hub", at * CFrame.new(0, 0.7, 0), 1.4, 1, C.air, M.Neon)
	Kit.shaft(hub, Vector3.zero, Vector3.new(s.Y, 0, 0), r * 1.6, r * 1.9, C.air, 0.8)
	ctx.animate(function(t)
		for i, b in blades do
			b.CFrame = at * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, t * 7 + i * math.pi / 3, 0) * CFrame.new((r - 1) / 2 + 0.6, 0, 0) * CFrame.Angles(0.4, 0, 0)
		end
	end)
	table.insert(ctx.drafts, box)
end

local function cable(ctx, zip)
	local mid, len = (zip.a + zip.b) / 2, (zip.b - zip.a).Magnitude
	Kit.glow(ctx.base, "Cable", CFrame.lookAt(mid, zip.b), Vector3.new(0.22, 0.22, len), C.guide)
	local dir = (zip.b - zip.a).Unit
	for _, e in { zip.a, zip.b } do
		local gate = CFrame.lookAt(e, e + Vector3.new(dir.X, 0, dir.Z))
		-- Frame well outside the line the runner hangs on.
		Kit.part(ctx.base, "GateTop", gate * CFrame.new(0, 1.2, 0), Vector3.new(13, 0.8, 0.8), C.metal, M.Metal)
		for _, s in { -1, 1 } do
			Kit.part(ctx.base, "GateLeg", gate * CFrame.new(s * 6.5, -8, 0), Vector3.new(0.8, 19, 0.8), C.metal, M.Metal)
			Kit.glow(ctx.detail, "GateLight", gate * CFrame.new(s * 6.5, 0, 0.45), Vector3.new(0.3, 2.4, 0.1), C.guide)
		end
		Kit.tube(ctx.base, "Pulley", gate * CFrame.new(0, 0.5, 0), 0.7, 0.4, C.guide, M.Neon)
	end
	-- Pulses of light run down the cable.
	local pulses = {}
	for i = 1, 5 do
		pulses[i] = Kit.glow(ctx.detail, "Pulse", CFrame.new(zip.a), Vector3.new(0.45, 0.45, 3), C.white)
	end
	ctx.animate(function(t)
		for i, p in pulses do
			local a = (t * 0.35 + i / #pulses) % 1
			local at = zip.a:Lerp(zip.b, a)
			p.CFrame = CFrame.lookAt(at, at + dir)
		end
	end)
end

-- The open city is put together from the same pieces.
Course.puddle, Course.lamp, Course.wall, Course.rail, Course.duct, Course.slab, Course.fan, Course.cable = puddle, lamp, runWall, rail, duct, slab, fan, cable

function Course.build(ctx, level)
	local decks, props = 0, 0
	for _, box in level.boxes do
		if box.kind == "tower" then
			decks += 1
			roofDeck(ctx, box, decks)
		elseif box.kind == "prop" then
			props += 1
			prop(ctx, box, props)
		elseif box.kind == "updraft" then
			fan(ctx, box)
		elseif box.kind == "barrier" then
			duct(ctx, box)
		elseif box.kind == "guide" then
			if box.size.Z > 10 then
				runWall(ctx, box)
			else
				rail(ctx, box)
			end
		else
			slab(ctx, box, box.kind == "ramp")
		end
	end
	for _, zip in level.zips do
		cable(ctx, zip)
	end
end

return Course
