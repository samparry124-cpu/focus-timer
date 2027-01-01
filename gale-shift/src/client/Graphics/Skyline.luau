-- The city around a course: detailed blocks along the route, simpler towers
-- behind them, bridges overhead, streets below and one landmark at the end.
local Kit = require(script.Parent.Kit)
local Signs = require(script.Parent.Signs)

local Skyline = {}

local M = Enum.Material
local WALLS = {
	{ Color3.fromRGB(60, 64, 86), M.Concrete },
	{ Color3.fromRGB(50, 56, 82), M.Metal },
	{ Color3.fromRGB(76, 62, 88), M.Concrete },
	{ Color3.fromRGB(48, 70, 88), M.Metal },
	{ Color3.fromRGB(84, 68, 72), M.Brick },
	{ Color3.fromRGB(62, 62, 84), M.CorrodedMetal },
}

-- One side of a building. `cf` is the middle of its foot, facing out along -Z.
-- Lit strips are laid over dark glass in whole bays; fins then cut them into windows.
function Skyline.facade(ctx, cf, w, h, wall, near, from)
	local rng = ctx.rng
	from = from or 8
	local storey = if near then 6.5 else 11
	local bays = math.max(math.floor(w / (if near then 4.2 else 7)), 2)
	local bay = w * 0.94 / bays
	local left = -w * 0.47
	local warm = Kit.chance(rng, 0.6)
	local density = Kit.between(rng, 0.9, 1.8)

	local glass = Kit.part(ctx.base, "Glass", cf * CFrame.new(0, (h + from) / 2 - 1, -0.1), Vector3.new(w * 0.94, h - from - 2, 0.3), Kit.Colors.glass, M.Glass)
	glass.Reflectance = 0.12
	for y = from + storey / 2, h - storey, storey do
		local runs = math.floor(density * (if near then 1 else 0.7) + rng:NextNumber())
		for _ = 1, runs do
			local first = rng:NextInteger(0, bays - 1)
			local n = rng:NextInteger(1, math.max(math.min(bays - first, 7), 1))
			local color = if warm and Kit.chance(rng, 0.75) then Kit.Windows[rng:NextInteger(1, 2)] else Kit.pick(rng, Kit.Windows)
			Kit.glow(
				ctx.base,
				"Lit",
				cf * CFrame.new(left + (first + n / 2) * bay, y, -0.28),
				Vector3.new(n * bay - 0.3, storey * 0.5, 0.16),
				color:Lerp(Kit.Colors.dark, Kit.between(rng, 0, 0.5))
			)
		end
	end
	if near then
		for i = 0, bays do
			local deep = if i % 3 == 0 then 1.3 else 0.7
			Kit.part(ctx.detail, "Fin", cf * CFrame.new(left + i * bay, (h + from) / 2, -deep / 2), Vector3.new(if i % 3 == 0 then 0.9 else 0.4, h - from, deep), wall[1], wall[2])
		end
		for y = from, h, storey * 3 do
			Kit.part(ctx.detail, "Ledge", cf * CFrame.new(0, y, -0.8), Vector3.new(w + 0.8, 0.7, 1.7), wall[1]:Lerp(Kit.Colors.metal, 0.4), wall[2])
		end
	end
end

-- Stacked living units bolted to a wall, each with its own window and clutter.
local function pods(ctx, cf, w, h)
	local rng = ctx.rng
	for _ = 1, math.floor(h / 9) do
		local pw, ph, pd = Kit.between(rng, 6, 10), Kit.between(rng, 5, 7), Kit.between(rng, 2, 4.5)
		local at = cf * CFrame.new(Kit.between(rng, -w / 2 + pw / 2, w / 2 - pw / 2), Kit.between(rng, 20, h - 8), -pd / 2)
		Kit.part(ctx.base, "Pod", at, Vector3.new(pw, ph, pd), Kit.pick(rng, WALLS)[1]:Lerp(Kit.Colors.metal, 0.3), M.CorrodedMetal)
		Kit.glow(ctx.base, "Lit", at * CFrame.new(-pw * 0.15, 0.4, -pd / 2 - 0.05), Vector3.new(pw * 0.5, ph * 0.5, 0.15), Kit.pick(rng, Kit.Windows))
		Kit.part(ctx.detail, "Cooler", at * CFrame.new(pw * 0.33, -ph * 0.2, -pd / 2 - 0.6), Vector3.new(1.8, 1.6, 1.2), Kit.Colors.metal, M.Metal)
		Kit.part(ctx.detail, "Awning", at * CFrame.new(0, ph / 2, -pd / 2 - 0.8) * CFrame.Angles(0.3, 0, 0), Vector3.new(pw, 0.2, 2.2), Kit.pick(rng, Kit.Neon):Lerp(Kit.Colors.dark, 0.6), M.Metal)
	end
end

local function rooftop(ctx, top, w, d, wall)
	local rng = ctx.rng
	for _ = 1, 3 do
		local s = Kit.between(rng, 4, 9)
		Kit.part(ctx.detail, "Plant", top * CFrame.new(Kit.between(rng, -w, w) * 0.32, s / 3, Kit.between(rng, -d, d) * 0.32), Vector3.new(s, s * 0.66, s * 1.2), wall[1], M.Metal)
	end
	for i = 1, rng:NextInteger(1, 3) do
		local tall = Kit.between(rng, 14, 38)
		local mast = top * CFrame.new(Kit.between(rng, -w, w) * 0.3, tall / 2, Kit.between(rng, -d, d) * 0.3)
		Kit.part(ctx.base, "Mast", mast, Vector3.new(0.7, tall, 0.7), Kit.Colors.metal, M.Metal)
		if i == 1 then
			local lamp = Kit.glow(ctx.base, "Lamp", mast * CFrame.new(0, tall / 2 + 0.6, 0), Vector3.new(1.4, 1.4, 1.4), Kit.Colors.red)
			local phase = rng:NextNumber() * 3
			ctx.animate(function(t)
				lamp.Transparency = if (t + phase) % 2 < 1.2 then 0 else 0.85
			end)
		end
	end
	if Kit.chance(rng, 0.35) then
		-- Water tank on legs.
		local r = Kit.between(rng, 3, 5)
		local at = top * CFrame.new(-w * 0.2, 4 + r, d * 0.2)
		Kit.column(ctx.detail, "Tank", at, r, r * 2, Kit.Colors.metal, M.CorrodedMetal)
		Kit.part(ctx.detail, "Legs", at * CFrame.new(0, -r - 2, 0), Vector3.new(r, 4, r), Kit.Colors.dark, M.Metal)
	end
end

-- toRoute: -1 or 1, the X direction in which the course lies.
local function building(ctx, x, z, ground, near, toRoute)
	local rng = ctx.rng
	local w, d = Kit.between(rng, 32, 52), Kit.between(rng, 32, 52)
	local h = if near then Kit.between(rng, 84, 230) else Kit.between(rng, 170, 420)
	local wall, neon = Kit.pick(rng, WALLS), Kit.pick(rng, Kit.Neon)
	local foot = CFrame.new(x, ground, z)

	if not near and Kit.chance(rng, 0.15) then
		-- Round tower with rings of light.
		Kit.column(ctx.base, "Block", foot * CFrame.new(0, h / 2, 0), w / 2, h, wall[1], M.Metal)
		for y = 30, h, Kit.between(rng, 16, 30) do
			Kit.column(ctx.base, "Lit", foot * CFrame.new(0, y, 0), w / 2 + 0.3, 1.6, Kit.pick(rng, Kit.Windows), M.Neon)
		end
		Kit.column(ctx.base, "Crown", foot * CFrame.new(0, h + 1, 0), w / 2 + 1, 2, neon, M.Neon)
		rooftop(ctx, foot * CFrame.new(0, h, 0), w, d, wall)
		return
	end

	-- Main block, then one or two narrower ones on top.
	local bottom = h * (if near then Kit.between(rng, 0.7, 1) else Kit.between(rng, 0.5, 0.8))
	local y, tw, td = 0, w, d
	local levels = { bottom }
	if h - bottom > 16 then
		table.insert(levels, h - bottom)
	end
	for i, part in levels do
		local at = foot * CFrame.new(0, y, 0)
		Kit.part(ctx.base, "Block", at * CFrame.new(0, part / 2, 0), Vector3.new(tw, part, td), wall[1], wall[2])
		-- The side towards the route, and the side that faces an approaching runner.
		local side = Kit.facing((at * CFrame.new(toRoute * tw / 2, 0, 0)).Position, Vector3.new(toRoute, 0, 0))
		local front = Kit.facing((at * CFrame.new(0, 0, td / 2)).Position, Vector3.new(0, 0, 1))
		Skyline.facade(ctx, side, td, part, wall, near, if i == 1 then 10 else 2)
		Skyline.facade(ctx, front, tw, part, wall, near and Kit.chance(rng, 0.6), if i == 1 then 10 else 2)
		if Kit.chance(rng, 0.5) then
			Kit.glow(ctx.base, "Halo", at * CFrame.new(0, part, 0), Vector3.new(tw + 1, 0.6, td + 1), neon)
		end
		y += part
		tw *= 0.68
		td *= 0.68
	end
	rooftop(ctx, foot * CFrame.new(0, y, 0), tw, td, wall)
	if Kit.chance(rng, 0.45) then
		Kit.glow(ctx.base, "Edge", foot * CFrame.new(toRoute * (w / 2 + 0.3), bottom / 2, d / 2 + 0.3), Vector3.new(0.7, bottom, 0.7), neon)
	end
	if not near then
		return
	end

	local out = Vector3.new(toRoute, 0, 0)
	local function onFace(height, along, off)
		return Kit.facing(Vector3.new(x + toRoute * (w / 2 + off), ground + height, z + along), out)
	end
	local eyeLevel = math.min(bottom - 16, Kit.between(rng, 74, 112))
	local roll = rng:NextNumber()
	if roll < 0.3 then
		Signs.wide(ctx, onFace(eyeLevel, 0, 2), d * 0.86, Kit.between(rng, 9, 13), neon)
	elseif roll < 0.5 then
		Signs.screen(ctx, onFace(eyeLevel + 4, 0, 2), d * 0.9, d * 0.55, neon, Kit.pick(rng, Kit.Neon))
	elseif roll < 0.72 then
		pods(ctx, onFace(0, 0, 0), d, bottom)
	elseif roll < 0.8 and bottom == h then
		Signs.moth(ctx, CFrame.new(x, ground + h + 26, z), 34, neon, Kit.pick(rng, Kit.Neon))
	elseif roll < 0.88 then
		Signs.rings(ctx, Vector3.new(x, ground + h + 22, z), 13, neon, Kit.pick(rng, Kit.Neon))
	end
	-- Blade signs stick out into the canyon and face the runner.
	if Kit.chance(rng, 0.6) then
		local tall = Kit.between(rng, 20, 34)
		local at = Vector3.new(x + toRoute * (w / 2 + tall * 0.12 + 1.5), ground + math.min(bottom - tall / 2 - 2, Kit.between(rng, 72, 104)), z + d * 0.4)
		Signs.blade(ctx, Kit.facing(at, Vector3.new(0, 0, 1)), tall, Kit.pick(rng, Kit.Neon))
	end
end

-- Lit walkway high across the canyon, held up at both ends.
local function bridge(ctx, x, z, half, y, ground)
	local rng = ctx.rng
	local wall, neon = Kit.pick(rng, WALLS), Kit.pick(rng, Kit.Neon)
	local mid = CFrame.new(x, y, z)
	local len = half * 2
	Kit.part(ctx.base, "Bridge", mid, Vector3.new(len, 11, 13), wall[1], M.Metal)
	for _, s in { -1, 1 } do
		local glass = Kit.part(ctx.base, "Glass", mid * CFrame.new(0, 1, s * 6.5), Vector3.new(len, 5, 0.3), Kit.Colors.glass, M.Glass)
		glass.Reflectance = 0.1
		Kit.glow(ctx.base, "Tube", mid * CFrame.new(0, -5.6, s * 6), Vector3.new(len, 0.5, 0.5), neon)
		for i = -5, 5 do
			if Kit.chance(rng, 0.65) then
				Kit.glow(ctx.base, "Lit", mid * CFrame.new(i * len / 11, 1, s * 6.7), Vector3.new(len / 11 - 1.2, 3.4, 0.2), Kit.pick(rng, Kit.Windows))
			end
			Kit.part(ctx.detail, "Rib", mid * CFrame.new((i + 0.5) * len / 11, 0, s * 6.8), Vector3.new(0.8, 11.4, 0.9), Kit.Colors.metal, M.Metal)
		end
		local pier = CFrame.new(x + s * (half + 12), ground, z)
		local h = y - ground + 40
		Kit.part(ctx.base, "Block", pier * CFrame.new(0, h / 2, 0), Vector3.new(26, h, 30), wall[1], wall[2])
		Skyline.facade(ctx, Kit.facing((pier * CFrame.new(0, 0, 15)).Position, Vector3.new(0, 0, 1)), 26, h, wall, true, 10)
	end
	Signs.wide(ctx, Kit.facing(Vector3.new(x, y - 0.5, z + 8), Vector3.new(0, 0, 1)), 34, 9, neon)
end

-- Sagging power lines between the blocks.
local function wires(ctx, x, z, half, y)
	local rng = ctx.rng
	local skew, sag = Kit.between(rng, -14, 14), Kit.between(rng, 5, 11)
	for k = 0, 1 do
		local last
		for i = 0, 8 do
			local a = i / 8 * 2 - 1
			local p = Vector3.new(x + a * half, y + k * 2 - sag * (1 - a * a), z + a * skew + k * 1.5)
			if last then
				Kit.part(ctx.detail, "Wire", CFrame.lookAt((p + last) / 2, p), Vector3.new(0.18, 0.18, (p - last).Magnitude), Kit.Colors.dark)
				if k == 0 and i % 2 == 0 then
					Kit.glow(ctx.detail, "Lantern", CFrame.new(p - Vector3.new(0, 1, 0)), Vector3.new(0.9, 1.3, 0.9), Kit.pick(rng, Kit.Windows))
				end
			end
			last = p
		end
	end
end

-- Stepped arcology closing the view at the end of the course.
local function landmark(ctx, x, z, ground)
	local y, w = ground, 210
	local neon = Kit.Neon[1]
	for i = 1, 5 do
		local h = 150 - i * 12
		local at = CFrame.new(x, y, z)
		Kit.part(ctx.base, "Block", at * CFrame.new(0, h / 2, 0), Vector3.new(w, h, w * 0.7), WALLS[2][1], M.Metal)
		for row = 10, h - 8, 11 do
			local n = w * Kit.between(ctx.rng, 0.35, 0.9)
			Kit.glow(ctx.base, "Lit", at * CFrame.new(Kit.between(ctx.rng, -1, 1) * (w - n) / 2, row, w * 0.35 + 0.2), Vector3.new(n, 3.4, 0.3), Kit.pick(ctx.rng, Kit.Windows))
		end
		for _, s in { -1, 1 } do
			Kit.part(ctx.base, "Buttress", at * CFrame.new(s * w * 0.3, h / 2, w * 0.36), Vector3.new(7, h, 8), Kit.Colors.metal, M.Metal)
		end
		Kit.glow(ctx.base, "Halo", at * CFrame.new(0, h, 0), Vector3.new(w + 4, 2, w * 0.7 + 4), if i % 2 == 0 then Kit.Neon[2] else neon)
		y += h
		w *= 0.74
	end
	-- Two searchlights sweep the clouds from the top.
	for _, s in { -1, 1 } do
		local head = Kit.glow(ctx.base, "Search", CFrame.new(x + s * 20, y + 4, z), Vector3.new(6, 3, 6), Kit.Colors.white)
		Kit.shaft(head, Vector3.zero, Vector3.new(0, 420, 0), 6, 60, Kit.Colors.white, 0.6)
		local home = head.CFrame
		ctx.animate(function(t)
			head.CFrame = home * CFrame.Angles(0.5 * math.sin(t * 0.21 + s), 0, s * 0.35 + 0.4 * math.sin(t * 0.17))
		end)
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

Skyline.landmark = landmark

function Skyline.build(ctx, level, ground)
	local rng = ctx.rng
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, b in level.boxes do
		lo, hi = lo:Min(b.cf.Position - b.size / 2), hi:Max(b.cf.Position + b.size / 2)
	end
	local cx = level.origin.X

	-- Wet street far below, with a haze layer that hides where towers meet it.
	for z = 0, 1 do
		local street = Kit.part(ctx.base, "Street", CFrame.new(cx, ground - 1, 700 - z * 2000), Vector3.new(2000, 2, 2000), Color3.fromRGB(15, 16, 27), M.Asphalt)
		street.CastShadow = false
	end
	local midZ, lenZ = (lo.Z + hi.Z) / 2, hi.Z - lo.Z + 700
	for i, def in { { 10, 0.86, Kit.Neon[3] }, { 20, 0.92, Kit.Neon[1] }, { 30, 0.95, Kit.Neon[2] } } do
		Kit.glow(ctx.base, "Haze", CFrame.new(cx + i, ground + def[1], midZ), Vector3.new(900, 0.2, math.min(lenZ, 2000)), def[3]:Lerp(Kit.Colors.dark, 0.6), def[2])
	end

	for x = lo.X - 330, hi.X + 330, 74 do
		for z = lo.Z - 330, hi.Z + 330, 74 do
			local px, pz = x + Kit.between(rng, -9, 9), z + Kit.between(rng, -9, 9)
			local gap, side = clearance(level, px, pz)
			-- 64 leaves a canyon wide enough for the flying traffic.
			if gap > 64 and gap < 300 then
				building(ctx, px, pz, ground, gap < 125, side)
			end
		end
	end
	local step = 150
	for z = hi.Z - 110, lo.Z + 40, -step do
		bridge(ctx, cx, z + Kit.between(rng, -25, 25), 76, level.origin.Y + Kit.between(rng, 84, 108), ground)
	end
	for z = hi.Z - 40, lo.Z + 20, -62 do
		wires(ctx, cx, z, 72, level.origin.Y + Kit.between(rng, 62, 78))
	end
	landmark(ctx, cx, lo.Z - 470, ground)
end

return Skyline
