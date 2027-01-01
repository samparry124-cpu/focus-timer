-- Flying traffic in the canyon, a few survey drones and one slow airship.
local Kit = require(script.Parent.Kit)
local Signs = require(script.Parent.Signs)

local Traffic = {}

local CARS, DRONES = 46, 5
local LENGTH = 1500 -- how far a lane runs before a car starts over
local M = Enum.Material
local PAINT = {
	Color3.fromRGB(44, 48, 66),
	Color3.fromRGB(96, 36, 58),
	Color3.fromRGB(34, 74, 92),
	Color3.fromRGB(120, 124, 138),
	Color3.fromRGB(64, 44, 92),
}

local folder
local movers = {} -- { offsets }, one per vehicle
local parts, frames, owner = {}, {}, {}
local cars, drones = {}, {}

local function vehicle(list)
	local id = #movers + 1
	movers[id] = list
	for _, item in list do
		table.insert(parts, item[1])
		table.insert(frames, CFrame.identity)
		table.insert(owner, { id = id, offset = item[2] })
	end
	return id
end

local function car(rng, i)
	local paint, neon = Kit.pick(rng, PAINT), Kit.pick(rng, Kit.Neon)
	local here = CFrame.new(0, -900, 0)
	local van = Kit.chance(rng, 0.25)
	local long = if van then 13 else 11
	local list = {
		{ Kit.part(folder, "Hull", here, Vector3.new(5, 1.3, long), paint, M.Metal), CFrame.new() },
		{ Kit.wedge(folder, "Nose", here, Vector3.new(4.6, 1.1, 3.4), paint, M.Metal), CFrame.new(0, 0, -long / 2 - 1.6) },
		{ Kit.wedge(folder, "Windscreen", here, Vector3.new(3.8, 1.5, 3), Kit.Colors.glass, M.Glass), CFrame.new(0, 1.35, -long * 0.2) },
		{ Kit.part(folder, "Cabin", here, Vector3.new(3.8, 1.5, if van then 7 else 4), if van then paint else Kit.Colors.glass, if van then M.Metal else M.Glass), CFrame.new(0, 1.35, if van then 3.3 else 1.8) },
		{ Kit.part(folder, "Engine", here, Vector3.new(1.3, 1, 4), Kit.Colors.metal, M.Metal), CFrame.new(-3, -0.3, long * 0.28) },
		{ Kit.part(folder, "Engine", here, Vector3.new(1.3, 1, 4), Kit.Colors.metal, M.Metal), CFrame.new(3, -0.3, long * 0.28) },
		{ Kit.glow(folder, "Under", here, Vector3.new(3.4, 0.2, long * 0.8), neon), CFrame.new(0, -0.75, 0) },
		{ Kit.glow(folder, "Heads", here, Vector3.new(4.2, 0.3, 0.3), Kit.Colors.white), CFrame.new(0, -0.35, -long / 2 - 3.2) },
		{ Kit.glow(folder, "Tail", here, Vector3.new(5.1, 0.35, 0.3), Kit.Colors.red), CFrame.new(0, 0.2, long / 2 + 0.1) },
		{ Kit.glow(folder, "Trail", here, Vector3.new(0.5, 0.25, 16), Kit.Colors.red, 0.75), CFrame.new(-2, 0.2, long / 2 + 8) },
		{ Kit.glow(folder, "Trail", here, Vector3.new(0.5, 0.25, 16), Kit.Colors.red, 0.75), CFrame.new(2, 0.2, long / 2 + 8) },
	}
	Kit.shaft(list[8][1], Vector3.zero, Vector3.new(0, -2, -38), 3, 13, Kit.Colors.white, 0.72)
	local side = if i % 2 == 0 then 1 else -1
	local low = i % 5 < 2
	table.insert(cars, {
		id = vehicle(list),
		-- Oncoming on the left, away on the right, clear of the roofs and walls.
		dir = side,
		cross = i % 4 < 2, -- which avenue it takes in the open city
		x = side * (if low then Kit.between(rng, 24, 40) else Kit.between(rng, 29, 44)),
		y = if low then Kit.between(rng, -64, -52) else -34 + rng:NextInteger(0, 5) * 15,
		at = rng:NextNumber() * LENGTH,
		speed = Kit.between(rng, 50, 115),
		phase = rng:NextNumber() * 6,
	})
end

local function drone(rng, i)
	local here = CFrame.new(0, -900, 0)
	local list = {
		{ Kit.part(folder, "Drone", here, Vector3.new(2, 0.8, 2), Kit.Colors.metal, M.Metal), CFrame.new() },
		{ Kit.glow(folder, "Eye", here, Vector3.new(0.7, 0.4, 0.2), Kit.Neon[2]), CFrame.new(0, -0.1, -1.05) },
	}
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			table.insert(list, { Kit.tube(folder, "Rotor", here, 0.8, 0.12, Kit.Colors.dark, M.Metal), CFrame.new(x * 1.6, 0.3, z * 1.6) * CFrame.Angles(0, 0, math.pi / 2) })
		end
	end
	Kit.shaft(list[1][1], Vector3.zero, Vector3.new(0, -26, -8), 0.6, 9, Kit.Neon[2], 0.7)
	table.insert(drones, { id = vehicle(list), side = if i % 2 == 0 then 1 else -1, phase = rng:NextNumber() * 20 })
end

function Traffic.start(rng)
	folder = Kit.folder("Traffic", workspace)
	for i = 1, CARS do
		car(rng, i)
	end
	for i = 1, DRONES do
		drone(rng, i)
	end
end

-- The airship belongs to a course, so its screens are built and removed with it.
function Traffic.airship(ctx, level)
	local o = level.origin
	local hull = CFrame.new(o + Vector3.new(-40, 190, -260))
	local steel = Color3.fromRGB(70, 76, 98)
	local pieces = {}
	local function add(p)
		table.insert(pieces, { part = p, offset = hull:ToObjectSpace(p.CFrame) })
	end
	local long = CFrame.Angles(0, math.pi / 2, 0)
	for _, def in { { 15, 70, 0 }, { 12.5, 92, 0 }, { 8.5, 110, 0 } } do
		add(Kit.tube(ctx.base, "Hull", hull * long, def[1], def[2], steel, M.Metal))
	end
	add(Kit.part(ctx.base, "Gondola", hull * CFrame.new(0, -17, -8), Vector3.new(8, 5, 26), Kit.Colors.metal, M.Metal))
	add(Kit.glow(ctx.base, "Lit", hull * CFrame.new(0, -17, -8), Vector3.new(8.2, 1.6, 22), Kit.Windows[1]))
	for _, s in { -1, 1 } do
		add(Kit.part(ctx.base, "Fin", hull * CFrame.new(s * 13, 0, 48), Vector3.new(16, 1, 14), steel, M.Metal))
		add(Kit.part(ctx.base, "Fin", hull * CFrame.new(0, s * 13, 48), Vector3.new(1, 16, 14), steel, M.Metal))
		add(Kit.glow(ctx.base, "Strip", hull * CFrame.new(s * 15.2, 0, 0), Vector3.new(0.4, 0.8, 68), Kit.Neon[1]))
		local first = #ctx.base:GetChildren()
		local firstDetail = #ctx.detail:GetChildren()
		Signs.screen(ctx, Kit.facing((hull * CFrame.new(s * 16.5, 3, 0)).Position, Vector3.new(s, 0, 0)), 50, 17, Kit.Neon[2], Kit.Neon[1])
		for k, list in { ctx.base:GetChildren(), ctx.detail:GetChildren() } do
			for i = (if k == 1 then first else firstDetail) + 1, #list do
				if list[i]:IsA("BasePart") then
					add(list[i])
				end
			end
		end
	end
	ctx.animate(function(t)
		local a = t * 0.03
		local at = CFrame.new(o + Vector3.new(math.sin(a) * 60, 185 + math.sin(t * 0.2) * 4, -260 - math.cos(a) * 220)) * CFrame.Angles(0, -a + math.pi / 2, 0)
		for _, p in pieces do
			p.part.CFrame = at * p.offset
		end
	end)
end

-- In the open city the cars keep to the two avenues, below the lowest roof.
local function avenue(c, t, origin)
	local along = (if c.dir > 0 then 750 - c.at else c.at - 750)
	local side = c.dir * (7 + c.x * c.dir % 8)
	local cf = CFrame.new(side, origin.Y - 60 + c.y % 31 + math.sin(t * 1.1 + c.phase) * 0.6, along)
	return CFrame.new(origin.X, 0, origin.Z) * CFrame.Angles(0, if c.cross then math.pi / 2 else 0, 0) * cf
end

function Traffic.update(t, dt, eye, origin, city)
	local poses = {}
	local start = origin.Z + 250
	for _, c in cars do
		c.at = (c.at + c.speed * dt) % LENGTH
		local z = if c.dir > 0 then start - c.at else start - LENGTH + c.at
		local sway = math.sin(t * 0.8 + c.phase)
		local cf = if city then avenue(c, t, origin) else CFrame.new(origin.X + c.x + sway * 0.8, origin.Y + c.y + math.sin(t * 1.1 + c.phase) * 0.6, z)
		poses[c.id] = cf * CFrame.Angles(0, if c.dir < 0 then math.pi else 0, 0) * CFrame.Angles(0, 0, -sway * 0.05)
	end
	for i, d in drones do
		-- They keep pace with the runner, off to the side and above.
		local a = t * 0.25 + d.phase
		local at = Vector3.new(
			(if city then eye.X else origin.X) + d.side * (24 + 5 * math.sin(a * 1.7)),
			(if city then eye.Y else origin.Y) + 32 + 7 * math.sin(a * 1.3 + i),
			eye.Z - 50 - i * 18 + 22 * math.sin(a)
		)
		poses[d.id] = CFrame.new(at) * CFrame.Angles(0, math.sin(a) * 1.2, math.sin(t * 2 + i) * 0.06)
	end
	for i, o in owner do
		frames[i] = poses[o.id] * o.offset
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return Traffic
