-- What the solid objects on the city's roofs and in its rooms look like. Each one
-- fills the box the runner collides with, so nothing is harder or softer than it looks.
local Kit = require(script.Parent.Kit)

local Furniture = {}

local M = Enum.Material
local C = Kit.Colors
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WOOD, LEAF, STEEL, CREAM = rgb(112, 76, 54), { rgb(46, 104, 66), rgb(66, 132, 78), rgb(36, 86, 74) }, rgb(96, 104, 124), rgb(176, 168, 158)
local CLOTH = { rgb(108, 52, 78), rgb(46, 84, 108), rgb(74, 62, 118), rgb(58, 96, 84) }
local GOODS = { rgb(168, 72, 82), rgb(70, 128, 150), rgb(188, 158, 92), rgb(92, 82, 142), rgb(86, 138, 104) }

-- o.block / o.lit / o.trim(x, y, z, w, h, d, ...) place a piece with x and z measured
-- from the middle, y from the floor. The front of the object is -Z. `trim` is fine
-- detail, left out on low graphics.
local draw = {}

function draw.hut(o)
	local w, h, d = o.w, o.h, o.d
	o.block(0, h / 2, 0, w, h, d, o.style.wall, M.Concrete)
	o.trim(0, h - 0.3, 0, w + 0.3, 0.6, d + 0.3, C.metal, M.Metal)
	o.block(0, 3.4, -d / 2 - 0.04, 3.4, 6.8, 0.1, C.metal, M.Metal)
	o.lit(0, 7.4, -d / 2 - 0.1, 3.4, 0.3, 0.2, o.neon)
	o.trim(w * 0.3, 5, -d / 2 - 0.05, 1.8, 1.8, 0.1, C.dark)
	o.trim(-w / 2 - 0.05, h * 0.5, 0, 0.1, h * 0.4, d * 0.5, C.dark)
end

function draw.cooler(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, STEEL, M.Metal)
	o.disc(0, o.h, 0, math.min(o.w, o.d) * 0.4, 0.1, C.dark)
	o.trim(0, o.h + 0.06, 0, math.min(o.w, o.d) * 0.8, 0.06, 0.14, C.metal)
	o.trim(0, o.h + 0.06, 0, 0.14, 0.06, math.min(o.w, o.d) * 0.8, C.metal)
	for i = -1, 1 do
		o.trim(0, o.h * (0.5 + i * 0.2), -o.d / 2 - 0.03, o.w * 0.8, 0.14, 0.06, C.dark)
	end
end

local function plants(o, top, n)
	for i = 1, n do
		local s = Kit.between(o.rng, 1, 1.9)
		local x = (i - (n + 1) / 2) * o.w / (n + 0.4)
		o.trim(x, top + s * 0.3, Kit.between(o.rng, -0.2, 0.2) * o.d, s, s * 0.9, s, Kit.pick(o.rng, LEAF), M.Grass)
	end
end

function draw.planter(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, WOOD, M.WoodPlanks)
	o.block(0, o.h, 0, o.w - 0.6, 0.12, o.d - 0.6, LEAF[3], M.Grass)
	plants(o, o.h, math.floor(o.w / 2))
	o.lit(0, 0.25, -o.d / 2 - 0.05, o.w * 0.9, 0.15, 0.1, Kit.Neon[4])
end

function draw.bench(o)
	o.block(0, o.h - 0.25, 0, o.w, 0.5, o.d, WOOD, M.WoodPlanks)
	for _, s in { -1, 1 } do
		o.block(s * o.w * 0.38, (o.h - 0.5) / 2, 0, 0.6, o.h - 0.5, o.d * 0.9, C.metal, M.Metal)
	end
end

function draw.crates(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, rgb(66, 82, 96), M.CorrodedMetal)
	for _, s in { -1, 1 } do
		o.trim(0, o.h / 2, s * o.d * 0.3, o.w + 0.1, o.h + 0.1, 0.3, C.dark, M.Metal)
	end
	o.lit(0, o.h * 0.8, -o.d / 2 - 0.03, o.w * 0.4, 0.2, 0.06, o.neon)
end

function draw.solar(o)
	o.block(0, o.h * 0.4, 0, o.w * 0.94, o.h * 0.8, o.d * 0.9, C.metal, M.Metal)
	local glass = o.block(0, o.h - 0.15, 0, o.w, 0.3, o.d, rgb(26, 44, 92), M.Glass)
	glass.Reflectance = 0.2
	for i = -2, 2 do
		o.trim(i * o.w / 5, o.h + 0.02, 0, 0.1, 0.05, o.d, C.metal)
	end
end

function draw.sofa(o)
	local cloth = Kit.pick(o.rng, CLOTH)
	o.block(0, 0.75, 0, o.w, 1.5, o.d, cloth, M.Fabric)
	o.block(0, o.h / 2, o.d * 0.36, o.w, o.h, o.d * 0.28, cloth, M.Fabric)
	for _, s in { -1, 1 } do
		o.block(s * (o.w / 2 - 0.4), 1.1, 0, 0.8, 2.2, o.d, cloth:Lerp(C.dark, 0.25), M.Fabric)
		o.trim(s * o.w * 0.2, 1.7, -0.3, o.w * 0.36, 0.5, o.d * 0.6, cloth:Lerp(C.white, 0.15), M.Fabric)
	end
end

function draw.table(o)
	o.block(0, o.h - 0.15, 0, o.w, 0.3, o.d, WOOD, M.Wood)
	o.block(0, (o.h - 0.3) / 2, 0, o.w * 0.3, o.h - 0.3, o.d * 0.3, C.metal, M.Metal)
	o.disc(o.w * 0.25, o.h + 0.2, 0, 0.25, 0.4, CREAM)
	o.trim(-o.w * 0.2, o.h + 0.06, 0, 1.2, 0.12, 0.9, C.dark)
	o.lit(-o.w * 0.2, o.h + 0.14, 0, 1, 0.03, 0.7, Kit.Neon[2])
end

function draw.stall(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, WOOD:Lerp(C.dark, 0.2), M.WoodPlanks)
	o.lit(0, o.h * 0.5, -o.d / 2 - 0.06, o.w * 0.94, 0.25, 0.12, o.neon)
	for i = -2, 2 do
		o.trim(i * o.w * 0.19, o.h + 0.25, 0, o.w * 0.15, 0.5, o.d * 0.7, Kit.pick(o.rng, GOODS))
	end
end

function draw.tank(o)
	local r = math.min(o.w, o.d) / 2
	o.block(0, 1, 0, o.w, 2, o.d, C.metal, M.Metal)
	o.disc(0, o.h / 2 + 1, 0, r, o.h - 2, rgb(104, 96, 104), M.CorrodedMetal)
	for _, y in { 0.35, 0.65, 0.95 } do
		o.disc(0, o.h * y, 0, r + 0.12, 0.3, C.metal, M.Metal)
	end
	o.lit(0, o.h * 0.6, -r - 0.05, 1.6, 2.4, 0.2, o.neon)
end

function draw.container(o)
	local paint = Kit.pick(o.rng, { rgb(122, 48, 58), rgb(40, 88, 112), rgb(64, 100, 78), rgb(92, 72, 126) })
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, paint, M.CorrodedMetal)
	for _, s in { -1, 1 } do
		for i = -2, 2 do
			o.trim(i * o.w * 0.2, o.h / 2, s * (o.d / 2 + 0.05), 0.5, o.h * 0.9, 0.12, paint:Lerp(C.dark, 0.35), M.Metal)
		end
		o.trim(s * (o.w / 2 - 0.25), o.h / 2, 0, 0.6, o.h + 0.1, o.d + 0.15, C.metal, M.Metal)
	end
	o.lit(-o.w * 0.3, o.h * 0.75, -o.d / 2 - 0.13, 1.6, 0.5, 0.06, o.neon)
end

-- Indoors ----------------------------------------------------------------
function draw.counter(o)
	o.block(0, o.h / 2, 0, o.w, o.h - 0.4, o.d * 0.9, o.style.wall, M.SmoothPlastic)
	o.block(0, o.h - 0.15, 0, o.w, 0.3, o.d, WOOD, M.Wood)
	o.lit(0, o.h - 0.45, -o.d / 2, o.w, 0.15, 0.1, C.guide)
	o.lit(0, o.h - 0.45, o.d / 2, o.w, 0.15, 0.1, C.guide)
end

function draw.wardrobe(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, WOOD, M.Wood)
	for i = -1, 1 do
		o.trim(i * o.w * 0.33, o.h / 2, -o.d / 2 - 0.04, o.w * 0.31, o.h * 0.94, 0.08, WOOD:Lerp(C.white, 0.12), M.Wood)
		o.trim(i * o.w * 0.33 + o.w * 0.12, o.h / 2, -o.d / 2 - 0.12, 0.12, 0.9, 0.12, C.metal)
	end
end

function draw.kitchen(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, CREAM:Lerp(C.metal, 0.4))
	o.block(0, o.h - 0.1, 0, o.w, 0.2, o.d + 0.1, C.dark, M.Marble)
	for i = -1, 1 do
		o.trim(i * o.w * 0.32, o.h * 0.45, -o.d / 2 - 0.04, o.w * 0.3, o.h * 0.75, 0.08, CREAM)
	end
	o.disc(-o.w * 0.25, o.h + 0.4, 0, 0.6, 0.8, STEEL, M.Metal)
	o.disc(o.w * 0.2, o.h + 0.05, 0, 0.7, 0.1, Kit.Neon[5], M.Neon)
	o.lit(0, 7, o.d / 2 - 0.2, o.w * 0.9, 0.2, 0.3, Kit.Windows[1])
end

function draw.bed(o)
	local cloth = Kit.pick(o.rng, CLOTH)
	o.block(0, o.h * 0.3, 0, o.w, o.h * 0.6, o.d, WOOD, M.Wood)
	o.block(0, o.h * 0.8, 0, o.w - 0.3, o.h * 0.4, o.d - 0.3, CREAM, M.Fabric)
	o.block(-o.w * 0.15, o.h * 0.82, 0, o.w * 0.66, o.h * 0.42, o.d - 0.1, cloth, M.Fabric)
	o.trim(o.w * 0.36, o.h, 0, o.w * 0.18, 0.4, o.d * 0.7, C.white, M.Fabric)
end

function draw.lockers(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, rgb(54, 86, 104), M.Metal)
	for i = 0, 4 do
		local x = (i - 2) * o.w / 5
		o.trim(x, o.h / 2, -o.d / 2 - 0.04, o.w / 5 - 0.2, o.h * 0.94, 0.08, rgb(70, 108, 128), M.Metal)
		o.lit(x + o.w * 0.06, o.h * 0.6, -o.d / 2 - 0.1, 0.2, 0.2, 0.1, if i % 2 == 0 then Kit.Neon[4] else C.red)
	end
end

function draw.screens(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, C.metal, M.Metal)
	for i = -1, 1 do
		o.block(i * o.w * 0.31, o.h + 1.7, o.d * 0.2, o.w * 0.28, 2.3, 0.3, C.dark)
		o.lit(i * o.w * 0.31, o.h + 1.7, o.d * 0.2 - 0.18, o.w * 0.25, 2, 0.06, Kit.Neon[(i + 2) % 3 + 1]:Lerp(C.dark, 0.35))
	end
	o.trim(0, o.h + 0.1, -o.d * 0.2, o.w * 0.5, 0.15, 0.9, C.dark)
end

local function goods(o, rows, n)
	for row = 1, rows do
		local y = (row - 0.5) * o.h / rows
		o.block(0, row * o.h / rows - 0.12, 0, o.w, 0.24, o.d, C.metal, M.Metal)
		for i = 1, n do
			if Kit.chance(o.rng, 0.75) then
				local tall = Kit.between(o.rng, 0.35, 0.75) * o.h / rows
				o.trim((i - (n + 1) / 2) * o.w / (n + 0.2), y - o.h / rows / 2 + tall / 2, -0.1, o.w / (n + 1.5), tall, o.d * 0.7, Kit.pick(o.rng, GOODS))
			end
		end
	end
end

function draw.shelves(o)
	o.block(0, o.h / 2, o.d / 2 - 0.1, o.w, o.h, 0.2, C.dark)
	for _, s in { -1, 1 } do
		o.block(s * (o.w / 2 - 0.1), o.h / 2, 0, 0.2, o.h, o.d, C.metal, M.Metal)
	end
	goods(o, 4, 5)
end

function draw.cabinet(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, STEEL, M.Metal)
	for i = -1, 1 do
		for _, y in { 0.28, 0.72 } do
			o.trim(i * o.w * 0.32, o.h * y, -o.d / 2 - 0.04, o.w * 0.3, o.h * 0.4, 0.08, STEEL:Lerp(C.white, 0.15), M.Metal)
		end
	end
	plants(o, o.h, 2)
end

function draw.desk(o)
	o.block(0, o.h - 0.15, 0, o.w, 0.3, o.d, WOOD, M.Wood)
	for _, s in { -1, 1 } do
		o.block(s * (o.w / 2 - 0.9), (o.h - 0.3) / 2, 0, 1.8, o.h - 0.3, o.d * 0.9, STEEL, M.Metal)
	end
	o.block(0, o.h * 0.5, o.d * 0.4, o.w * 0.6, o.h * 0.7, 0.2, STEEL, M.Metal)
	o.block(0.4, o.h + 1.2, o.d * 0.2, 3, 1.8, 0.2, C.dark)
	o.lit(0.4, o.h + 1.2, o.d * 0.2 - 0.12, 2.8, 1.6, 0.05, Kit.pick(o.rng, Kit.Windows))
	o.trim(0.4, o.h + 0.05, -o.d * 0.15, 2, 0.1, 0.8, C.dark)
end

function draw.painting(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, rgb(206, 204, 214))
	o.block(0, o.h * 0.56, -o.d / 2 - 0.05, o.w * 0.72, o.h * 0.6, 0.12, C.dark)
	for i = 1, 5 do
		local w, h = Kit.between(o.rng, 1, 4), Kit.between(o.rng, 0.6, 2.6)
		o.lit(Kit.between(o.rng, -0.2, 0.2) * o.w, o.h * 0.56 + Kit.between(o.rng, -0.14, 0.14) * o.h, -o.d / 2 - 0.12 - i * 0.01, w, h, 0.04, Kit.pick(o.rng, Kit.Neon):Lerp(C.dark, 0.3))
	end
end

function draw.plinth(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, rgb(214, 212, 220), M.Marble)
	local c = Kit.pick(o.rng, Kit.Neon)
	o.disc(0, o.h + 0.8, 0, 0.5, 1.6, C.metal, M.Metal)
	local top = o.lit(0, o.h + 2.2, 0, 1.3, 1.3, 1.3, c)
	top.CFrame *= CFrame.Angles(0.6, 0.7, 0.3)
end

function draw.trellis(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d * 0.5, LEAF[3], M.Grass)
	o.block(0, 0.8, 0, o.w, 1.6, o.d, WOOD, M.WoodPlanks)
	for _ = 1, 12 do
		o.trim(Kit.between(o.rng, -0.45, 0.45) * o.w, Kit.between(o.rng, 2, o.h - 0.8), -o.d * 0.3, Kit.between(o.rng, 1, 2.2), Kit.between(o.rng, 1, 2), 0.8, Kit.pick(o.rng, LEAF), M.Grass)
	end
	o.lit(0, o.h - 0.2, -o.d * 0.4, o.w, 0.2, 0.3, rgb(214, 120, 255))
end

function draw.washers(o)
	local n = math.floor(o.w / 2.3)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, CREAM:Lerp(C.metal, 0.3))
	for i = 1, n do
		local x = (i - (n + 1) / 2) * o.w / n
		for _, s in { -1, 1 } do
			o.tube(x, o.h * 0.45, s * (o.d / 2 + 0.03), 0.8, 0.12, C.metal)
			o.tube(x, o.h * 0.45, s * (o.d / 2 + 0.07), 0.6, 0.12, rgb(40, 84, 120), M.Glass)
			o.trim(x, o.h * 0.86, s * (o.d / 2 + 0.03), 1.4, 0.3, 0.08, Kit.Neon[2], M.Neon)
		end
	end
end

function draw.rack(o)
	o.block(0, o.h / 2, 0, o.w, o.h, o.d, C.dark, M.Metal)
	for i = 0, 2 do
		local x = (i - 1) * o.w / 3
		o.trim(x, o.h / 2, -o.d / 2 - 0.03, o.w / 3 - 0.3, o.h * 0.95, 0.08, C.metal, M.Metal)
		for row = 1, 6 do
			o.lit(x + Kit.between(o.rng, -0.1, 0.1) * o.w, row * o.h / 7, -o.d / 2 - 0.1, Kit.between(o.rng, 0.4, 1.4), 0.14, 0.06, if Kit.chance(o.rng, 0.8) then Kit.Neon[2] else Kit.Neon[4])
		end
	end
end

function draw.workbench(o)
	o.block(0, o.h - 0.2, 0, o.w, 0.4, o.d, WOOD, M.WoodPlanks)
	o.block(0, (o.h - 0.4) / 2, 0, o.w * 0.9, o.h - 0.4, o.d * 0.7, rgb(118, 50, 54), M.Metal)
	for i = -2, 2 do
		o.trim(i * o.w * 0.18, o.h + 0.2, Kit.between(o.rng, -0.2, 0.2) * o.d, Kit.between(o.rng, 0.4, 1.1), 0.4, Kit.between(o.rng, 0.4, 1.1), STEEL, M.Metal)
	end
end

function draw.engine(o)
	o.block(0, 0.4, 0, o.w, 0.8, o.d, C.metal, M.DiamondPlate)
	o.block(0, o.h * 0.5, 0, o.w * 0.8, o.h * 0.7, o.d * 0.75, STEEL, M.Metal)
	o.tube(0, o.h * 0.6, 0, o.h * 0.36, o.d, C.metal, M.Metal)
	o.block(0, o.h - 0.3, 0, o.w * 0.9, 0.6, o.d * 0.5, C.metal, M.Metal)
	o.tube(0, o.h * 0.6, -o.d / 2, o.h * 0.22, 0.1, Kit.Neon[3], M.Neon)
end

function draw.cabinets(o)
	local n = math.max(math.floor(o.w / 2.6), 1)
	for i = 1, n do
		local x, c = (i - (n + 1) / 2) * o.w / n, Kit.Neon[i % #Kit.Neon + 1]
		local w = o.w / n - 0.2
		o.block(x, o.h / 2, o.d * 0.1, w, o.h, o.d * 0.8, C.dark:Lerp(c, 0.18))
		o.block(x, o.h * 0.22, 0, w, o.h * 0.44, o.d, C.dark:Lerp(c, 0.1))
		o.lit(x, o.h * 0.62, -o.d * 0.31, w * 0.8, o.h * 0.24, 0.1, c:Lerp(C.dark, 0.35))
		o.lit(x, o.h * 0.9, -o.d * 0.31, w * 0.9, o.h * 0.1, 0.1, c)
		o.trim(x, o.h * 0.45, -o.d * 0.4, w * 0.5, 0.15, 0.3, C.white)
	end
end

function draw.booth(o)
	local cloth = Kit.pick(o.rng, CLOTH)
	for _, s in { -1, 1 } do
		o.block(s * (o.w / 2 - 0.9), 0.8, 0, 1.8, 1.6, o.d, cloth, M.Fabric)
		o.block(s * (o.w / 2 - 0.3), o.h / 2, 0, 0.6, o.h, o.d, cloth, M.Fabric)
	end
	o.block(0, o.h - 0.5, 0, o.w * 0.4, 0.3, o.d * 0.9, WOOD, M.Wood)
	o.block(0, (o.h - 0.6) / 2, 0, 0.6, o.h - 0.6, 0.6, C.metal, M.Metal)
	for _, z in { -0.2, 0.25 } do
		o.disc(0, o.h - 0.15, z * o.d, 0.5, 0.4, Kit.pick(o.rng, GOODS))
	end
end

-- Draws the object that fills `box`, with its front towards `centre`.
function Furniture.build(ctx, box, style, centre)
	local s, cf = box.size, box.cf
	local to = centre - cf.Position
	local wide = s.X >= s.Z
	local turn = if wide then (if to.Z < 0 then 0 else math.pi) else (if to.X < 0 then math.pi / 2 else -math.pi / 2)
	local foot = cf * CFrame.new(0, -s.Y / 2, 0) * CFrame.Angles(0, turn, 0)
	local o = { w = if wide then s.X else s.Z, h = s.Y, d = if wide then s.Z else s.X, rng = ctx.rng, style = style, neon = Kit.pick(ctx.rng, style.neon) }
	local function at(x, y, z)
		return foot * CFrame.new(x, y, z)
	end
	function o.block(x, y, z, w, h, d, color, material)
		return Kit.part(ctx.base, "Item", at(x, y, z), Vector3.new(w, h, d), color, material)
	end
	function o.trim(x, y, z, w, h, d, color, material)
		return Kit.part(ctx.detail, "ItemTrim", at(x, y, z), Vector3.new(w, h, d), color, material)
	end
	function o.lit(x, y, z, w, h, d, color)
		return Kit.glow(ctx.base, "ItemGlow", at(x, y, z), Vector3.new(w, h, d), color)
	end
	-- Upright and lying-forward cylinders.
	function o.disc(x, y, z, r, h, color, material)
		return Kit.column(ctx.base, "Item", at(x, y, z), r, h, color, material)
	end
	function o.tube(x, y, z, r, len, color, material)
		return Kit.tube(ctx.base, "Item", at(x, y, z) * CFrame.Angles(0, math.pi / 2, 0), r, len, color, material)
	end
	(draw[box.look] or draw.crates)(o)
end

Furniture.draw = draw
return Furniture
