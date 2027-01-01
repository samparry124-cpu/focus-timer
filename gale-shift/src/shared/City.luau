-- The open city: a grid of buildings over four districts, and every way to get from
-- one to the next. The layout is plain data plus rules, and always comes out the same.
--
-- `nodes` are places to stand (a roof, or the floor of a building you can enter).
-- `links` are runs between them, as waypoints. The guide line follows links, time
-- trials are made of them, and the tests make the bot run every single one.
local City = {}

local ORIGIN = Vector3.new(-5000, 0, 0)
local PITCH, AVENUE = 76, 36 -- building spacing, and the extra width of the two avenues
local STREET = -76
local LANE = 7 -- links leave and arrive this far right of the middle of a side
local STOREY = 15 -- ceiling height inside
local ROOF = STOREY + 2

-- Height of each roof (or floor), north at the top. Neighbours differ by 12 or less
-- (jump, climb or drop) or by 16 or more (up the outside one way, a line the other).
local HEIGHTS = {
	{ 24, 32, 24, 96, 24, 40, 130, 46, 48, 112 },
	{ 64, 24, 57, 28, 20, 40, 60, 78, 104, 44 },
	{ 12, 20, 112, 20, 64, 30, 56, 138, 72, 48 },
	{ 8, 14, 20, 14, 10, 32, 44, 56, 52, 40 },
	{ 4, 72, 12, 48, 6, 90, 30, 56, 118, 28 },
	{ 0, 4, 0, -4, 66, 6, 12, 16, -2, 4 },
	{ -4, 0, 28, 2, -2, 0, 6, 78, 0, 48 },
	{ 52, 8, 84, 4, 0, 42, 0, 17, 0, 6 },
	{ -6, 0, 4, -4, 34, -12, -4, 6, 84, 0 },
	{ -10, 44, 0, -6, -10, 60, 0, 30, 0, -6 },
}
local SKYSCRAPER = 40 -- this far over its lowest neighbour, a building counts as one

City.Districts = {
	stacks = { name = "The Stacks", roofs = { "garden", "hut", "laundry", "coolers" } },
	exchange = { name = "The Exchange", roofs = { "solar", "hut", "coolers", "lounge" } },
	market = { name = "Night Market", roofs = { "stalls", "hut", "garden", "tank" } },
	yard = { name = "Relay Yard", roofs = { "containers", "tank", "coolers", "containers" } },
}

-- Buildings you can run through, as [row][column] = what is inside.
local INSIDE = {
	[1] = { [2] = "apartment", [6] = "office", [9] = "gallery" },
	[2] = { [4] = "greenhouse" },
	[3] = { [1] = "apartment" },
	[4] = { [2] = "hideout", [4] = "laundry", [6] = "hideout", [10] = "office" },
	[7] = { [2] = "hideout", [7] = "hideout", [9] = "servers" },
	[8] = { [4] = "arcade", [9] = "workshop" },
	[9] = { [2] = "noodles", [8] = "servers" },
	[10] = { [4] = "arcade" },
}
-- Walkways instead of a leap, by the two buildings they join.
local BRIDGES = { ["5,5-6,5"] = true, ["6,5-6,6"] = true, ["10,5-10,6"] = true, ["5,1-6,1"] = true, ["5,10-6,10"] = false }

City.id, City.name, City.origin = 10, "The open city", ORIGIN
City.street, City.storey, City.roof = STREET, STOREY, ROOF
City.boxes, City.zips, City.pipes, City.sparks, City.nodes, City.links, City.plots = {}, {}, {}, {}, {}, {}, {}
City.killY = STREET + 14
City.checkpoints = {}

local seed = 90210
local function rand()
	seed = (seed * 1103515245 + 12345) % 2147483648
	return seed / 2147483648
end

local function box(kind, cf, size, look, plot)
	local b = { kind = kind, cf = cf, size = size, solid = kind ~= "updraft", look = look, plot = plot }
	table.insert(City.boxes, b)
	return b
end

-- Plots and nodes --------------------------------------------------------
local function spot(i)
	return (i - 5.5) * PITCH + (if i > 5 then AVENUE / 2 else -AVENUE / 2)
end

local function node(plot, y, upper)
	local n = { id = #City.nodes + 1, plot = plot, pos = Vector3.new(plot.x, y, plot.z), upper = upper, links = {} }
	table.insert(City.nodes, n)
	return n
end

local grid = {}
for r = 1, 10 do
	grid[r] = {}
	for c = 1, 10 do
		local theme = INSIDE[r] and INSIDE[r][c]
		local plot = {
			row = r,
			column = c,
			x = ORIGIN.X + spot(c),
			z = ORIGIN.Z + spot(r),
			y = HEIGHTS[r][c],
			theme = theme,
			hx = if theme then 30 else 28.5 + math.floor(rand() * 3),
			hz = if theme then 30 else 28.5 + math.floor(rand() * 3),
			district = if r <= 5 then (if c <= 5 then "stacks" else "exchange") else (if c <= 5 then "market" else "yard"),
			lanes = {}, -- { upper, from, to }: kept clear of anything in the way
			open = {}, -- sides with a way through
			climbs = {}, -- sides with a way up the outside
			index = (r - 1) * 10 + c,
		}
		plot.node = node(plot, plot.y, false)
		if theme then
			plot.top = node(plot, plot.y + ROOF, true)
		end
		grid[r][c] = plot
		table.insert(City.plots, plot)
		box("tower", CFrame.new(plot.x, (STREET + plot.y) / 2, plot.z), Vector3.new(plot.hx * 2, plot.y - STREET, plot.hz * 2), nil, plot)
	end
end

function City.plotAt(pos)
	local best, far = nil, 52
	for _, p in City.plots do
		local d = math.max(math.abs(pos.X - p.x), math.abs(pos.Z - p.z))
		if d < far then
			best, far = p, d
		end
	end
	return best
end

-- Links ------------------------------------------------------------------
-- Headings as turns from north; a frame's forward is the way the link runs.
local SIDES = {
	north = { dr = -1, dc = 0, turn = 0 },
	west = { dr = 0, dc = -1, turn = math.pi / 2 },
	south = { dr = 1, dc = 0, turn = math.pi },
	east = { dr = 0, dc = 1, turn = -math.pi / 2 },
}
local OPPOSITE = { north = "south", south = "north", east = "west", west = "east" }

local function addLink(a, b, kind, points, seconds)
	local length, last = 0, a.pos
	for _, p in points do
		length += (p.pos - last).Magnitude
		last = p.pos
	end
	local l = { from = a, to = b, kind = kind, points = points, cost = length / 34 + (seconds or 0) }
	table.insert(City.links, l)
	table.insert(a.links, l)
	return l
end

-- A washing line between two roofs, and a link each way along it. `x` is how far right
-- of the middle it leaves, seen from `a`, and `deep` how far in over the roof of `b` it ends.
local function line(a, b, frame, gap, rise, x, deep, side)
	local function at(f, y)
		return frame * Vector3.new(x, y, -f)
	end
	local up = rise > 0
	local z = { a = at(if up then -deep else 0, 9), b = at(gap + (if up then 0 else deep), rise + 9), plot = a.plot }
	z.sag = math.min((z.b - z.a).Magnitude * 0.03, 4)
	table.insert(City.zips, z)
	for _, e in { { a, 0, 0 }, { b, gap, rise } } do
		table.insert(e[1].plot.lanes, { upper = e[1].upper, from = e[1].pos, to = at(e[2], e[3]) })
		table.insert(e[1].plot.lanes, { upper = e[1].upper, from = e[1].pos, to = at(e[2] + (if e[1] == a then -deep else deep), e[3]) })
	end
	local back = frame * CFrame.new(0, rise, -gap) * CFrame.Angles(0, math.pi, 0)
	for _, way in { { a, b, frame, side, x, 0, 1 }, { b, a, back, OPPOSITE[side], -x, gap, -1 } } do
		local from, to, f, s = way[1], way[2], way[6], way[7]
		local y0, y1 = if s > 0 then 0 else rise, if s > 0 then rise else 0
		local climbs = y1 > y0
		-- Jump for the near end, wherever over the roof it hangs.
		local start = if climbs then f - s * (deep + 3) else f - s * 1.3
		local stop = (if s > 0 then gap else 0) + s * (if climbs then 5 else deep + 4)
		local l = addLink(from, to, "line", {
			{ pos = at(start - s * 6, y0), radius = 3 },
			{ pos = at(start, y0), act = "jump", radius = if climbs then 2.5 else nil },
			{ pos = at(stop, y1), radius = 4, wait = "Ground" },
			{ pos = to.pos, radius = 5, wait = "Ground" },
		}, if climbs then 2.5 else -0.3)
		l.edge, l.gap, l.side, l.x, l.zip = way[3], gap, way[4], way[5], z
	end
	return z
end

-- Up the outside of a building: window units, cleaners' platforms and pipes, from just
-- over the edge of one roof to the top of the next. Returns the waypoints and where it ends.
local LEFT, RIGHT = -22, 20 -- where the climb turns round
local COLUMNS = { -12, -2.5, 7 }
local function climb(frame, gap, rise, plot, pipeOnly)
	local points = {}
	local function at(f, x, y)
		return frame * Vector3.new(x, y, -f)
	end
	local function pipe(x, y)
		table.insert(City.pipes, { foot = at(gap - 0.7, x, y), top = frame.Position.Y + rise, n = -frame.LookVector, plot = plot })
	end
	local function foothold(kind, x, y)
		local w, h, d = if kind == "unit" then 6.5 elseif x == LEFT or x == RIGHT then 13 else 16, if kind == "unit" then 3.5 else 1, if kind == "unit" then 4.2 else 5.4
		local b = box(kind, frame * CFrame.new(x, y - h / 2, -(gap - d / 2)), Vector3.new(w, h, d), "route", plot)
		b.top = frame.Position.Y + rise
		if w == 13 then
			-- The hoist frame at the far end stops anyone running off it.
			box("hoist", frame * CFrame.new(x + math.sign(x) * 6.25, y + 4.5, -(gap - d / 2)), Vector3.new(0.5, 9, d), "route", plot)
		end
		table.insert(points, { pos = at(gap - d / 2, x, y), act = "jump", radius = 2, wait = "Ground", step = true })
	end
	if pipeOnly then
		pipe(LANE, -14)
		return points, LANE
	end
	local x, y, way, column = LANE, 2.5, -1, 3
	foothold(if rise > SKYSCRAPER then "cradle" else "unit", x, y)
	while rise - y > 11 do
		y += 7.5
		column += way
		if COLUMNS[column] then
			x = COLUMNS[column]
			foothold("unit", x, y)
		else
			x = if way < 0 then LEFT else RIGHT
			way = -way
			foothold("cradle", x, y)
			if rise - y > 11 and rise - y < 34 then
				pipe(x, y + 1)
				break
			end
		end
	end
	return points, x
end

local function connect(a, b, side)
	local pa, pb = a.plot, b.plot
	local s = SIDES[side]
	local along = s.dr ~= 0
	local reachA, reachB = if along then pa.hz else pa.hx, if along then pb.hz else pb.hx
	local apart = math.abs(if along then pb.z - pa.z else pb.x - pa.x)
	local gap = apart - reachA - reachB
	local turn = CFrame.Angles(0, s.turn, 0)
	local frame = CFrame.new(a.pos) * turn * CFrame.new(0, 0, -reachA)
	local rise = b.pos.Y - a.pos.Y
	local wide = gap > 30
	local name = if pa.index < pb.index
		then string.format("%d,%d-%d,%d", pa.row, pa.column, pb.row, pb.column)
		else string.format("%d,%d-%d,%d", pb.row, pb.column, pa.row, pa.column)

	local function at(f, x, y)
		return frame * Vector3.new(x, y, -f)
	end
	local function put(kind, f0, f1, x0, x1, y0, y1, look)
		return box(kind, frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, -(f0 + f1) / 2), Vector3.new(x1 - x0, y1 - y0, f1 - f0), look, pa)
	end
	local function lanes(x)
		table.insert(pa.lanes, { upper = a.upper, from = a.pos, to = at(0, x, 0) })
		table.insert(pb.lanes, { upper = b.upper, from = b.pos, to = at(gap, x, rise) })
	end
	local function finish(kind, points, seconds)
		table.insert(points, { pos = b.pos, radius = 5, wait = "Ground" })
		local l = addLink(a, b, kind, points, seconds)
		l.edge, l.gap, l.side, l.x = frame, gap, side, if kind == "walkway" then 0 else LANE
		return l
	end
	if not a.upper then
		pa.open[side] = true
	end
	if not b.upper then
		pb.open[OPPOSITE[side]] = true
	end

	if (BRIDGES[name] and math.abs(rise) <= 12) or (not wide and math.abs(rise) <= 4 and not pa.theme and not pb.theme and (pa.index * 7 + pb.index * 7) % 5 == 0) then
		lanes(0)
		if pa.index < pb.index then
			-- One walkway serves both directions.
			local run = math.sqrt(gap * gap + rise * rise)
			box("walkway", frame * CFrame.new(0, rise / 2, -gap / 2) * CFrame.Angles(math.atan2(rise, gap), 0, 0) * CFrame.new(0, -0.75, 0), Vector3.new(8, 1.5, run + 1), nil, pa)
		end
		return finish("walkway", { { pos = at(-3, 0, 0), radius = 3 }, { pos = at(gap + 3, 0, rise), radius = 3 } })
	end
	if wide and (rise < -8 or rise > 2) then
		-- One line serves both ways. Too steep a one would be a fall.
		if pa.index < pb.index and math.abs(rise) < 46 then
			line(a, b, frame, gap, rise, LANE, 9, side)
		end
		return
	elseif rise < -13 then
		if rise > -46 then
			line(a, b, frame, gap, rise, LANE, math.clamp(-rise * 0.5, 9, 19), side)
		end
		return
	end
	lanes(LANE)
	local leap = { pos = at(-1.3, LANE, 0), act = "jump" }

	-- Something to vault or slide under on the way to the edge.
	if not a.upper and not pa.theme then
		local roll = (pa.index * 13 + #side * 5) % 7
		if roll < 2 then
			put("guide", 10, 11.5, LANE - 5, LANE + 5, 0, 3).cf *= CFrame.new(0, 0, reachA)
		elseif roll == 2 then
			put("barrier", 14, 17, LANE - 5.5, LANE + 5.5, 4, 9).cf *= CFrame.new(0, 0, reachA)
		end
		if roll == 2 then
			local from, to = a.pos, leap.pos
			local before = { pos = from:Lerp(to, 9.5 / reachA), act = "slide", hold = 0.4, radius = 1.5 }
			leap.before = before
		end
	end
	local points = if leap.before then { leap.before, leap } else { leap }

	if rise > 14 and not wide and (b.plot.theme or rise > 36 or (pa.index + pb.index * 3) % 4 > 0) then
		-- Indoors the way in is straight ahead, which is where a pipe comes out.
		local way, x = climb(frame, gap, rise, pb, b.plot.theme ~= nil or rise < 30)
		table.move(way, 1, #way, #points + 1, points)
		pb.climbs[OPPOSITE[side]] = true
		table.insert(pb.lanes, { upper = b.upper, from = b.pos, to = at(gap, x, rise) })
		table.insert(points, { pos = at(gap + 6, x, rise), radius = 4, wait = "Ground" })
		return finish("scale", points, rise / 20)
	elseif rise > 14 and not wide then
		-- Rising air fills the gap and lifts the runner over the edge.
		put("updraft", 1, gap - 1, LANE - (gap - 2) / 2, LANE + (gap - 2) / 2, -24, rise + 2)
		table.insert(points, { pos = at(gap + 7, LANE, rise), radius = 4, wait = "Ground" })
		return finish("updraft", points, 0.8)
	elseif wide and rise >= -8 and rise <= 2 then
		put("guide", 3, gap - 3, LANE + 2, LANE + 4, -10, 20)
		table.insert(points, { pos = at(gap + 5, LANE, rise), radius = 4 })
		return finish("wallrun", points)
	end
	table.insert(points, { pos = at(gap + 6, LANE, rise), radius = 4, wait = if rise > 3 then "Ground" else nil })
	return finish(if rise > 3 then "climb" else "jump", points, if rise > 3 then 0.6 else 0)
end

for r = 1, 10 do
	for c = 1, 10 do
		local p = grid[r][c]
		for _, side in { "north", "west", "south", "east" } do
			local s = SIDES[side]
			local q = grid[r + s.dr] and grid[r + s.dr][c + s.dc]
			local across = (s.dr ~= 0 and math.min(r, r + s.dr) == 5) or (s.dc ~= 0 and math.min(c, c + s.dc) == 5)
			-- Lines cannot end indoors, so no avenue crossing starts or ends there.
			if q and not (across and (p.theme or q.theme)) then
				-- Coming from above, a runner catches the roof edge rather than the doorway.
				local over = q.top and p.y - q.y > 2
				connect(p.node, if over then q.top else q.node, side)
			end
			-- From the roof of a building with an inside, down to its neighbours.
			if q and p.top and not across and not q.theme then
				local drop = p.top.pos.Y - q.y
				if drop >= 3 and drop <= 12 or drop >= 20 and drop < 46 then
					connect(p.top, q.node, side)
				end
			end
		end
	end
end

-- Long lines from the skyscrapers, over the roofs next door to the ones beyond.
local FAR_X = -16
local function overhead(from, to, plot)
	for k = 0, 40 do
		local p = from:Lerp(to, k / 40)
		for _, q in City.plots do
			if q ~= plot and math.abs(p.X - q.x) < q.hx + 3 and math.abs(p.Z - q.z) < q.hz + 3 then
				local top = (if q.top then q.top.pos.Y else q.y) + 18
				if q ~= City.plotAt(to) and p.Y < top then
					return false
				end
			end
		end
	end
	return true
end
for _, p in City.plots do
	local low = math.huge
	for _, s in SIDES do
		local q = grid[p.row + s.dr] and grid[p.row + s.dr][p.column + s.dc]
		low = math.min(low, if q then q.y else math.huge)
	end
	p.tall = not p.theme and p.y - low >= SKYSCRAPER
end
for _, p in City.plots do
	local made = 0
	local sides: { string } = if p.tall then { "south", "east", "north", "west" } else {}
	for _, side in sides do
		local s = SIDES[side]
		local q = grid[p.row + s.dr * 2] and grid[p.row + s.dr * 2][p.column + s.dc * 2]
		if not q or made == 2 then
			continue
		end
		local b = q.top or q.node
		local along = s.dr ~= 0
		local reachA, reachB = if along then p.hz else p.hx, if along then q.hz else q.hx
		local gap = math.abs(if along then q.z - p.z else q.x - p.x) - reachA - reachB
		local rise = b.pos.Y - p.y
		local frame = CFrame.new(p.node.pos) * CFrame.Angles(0, s.turn, 0) * CFrame.new(0, 0, -reachA)
		if rise < -8 and rise > -gap * 0.9 and overhead(frame * Vector3.new(FAR_X, 9, 0), frame * Vector3.new(FAR_X, rise + 9, -gap), p) then
			made += 1
			line(p.node, b, frame, gap, rise, FAR_X, 14, side)
		end
	end
end

-- Skyscraper walls with no way up still have a unit under most windows. They are solid,
-- so a long fall past them is not always the end.
for _, p in City.plots do
	local sides: { string } = if p.tall then { "north", "west", "south", "east" } else {}
	for _, side in sides do
		if not p.climbs[side] then
			local half = if SIDES[side].dr ~= 0 then p.hz else p.hx
			local frame = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, SIDES[side].turn, 0)
			for row = 0, 3 do
				for _, x in { -22, -11, 1, 12, 22 } do
					if rand() < 0.5 then
						box("unit", frame * CFrame.new(x, -13.75 - row * 15, -half - 1.6), Vector3.new(6.5, 3.5, 3.2), nil, p).cf *= CFrame.Angles(0, math.pi, 0)
					end
				end
			end
		end
	end
end

-- Inside -----------------------------------------------------------------
-- The middle of each side is open and the lanes to it stay clear. Furniture fills
-- three corners; the fourth has a vent that blows the runner up through the roof.
local FURNITURE = {
	apartment = { tall = { "wardrobe", 8 }, wall = { "kitchen", 3.4 }, mid = { { "sofa", 7, 3, 3.4 }, { "bed", 5, 2.4, 8 }, { "table", 6, 3, 4 } } },
	hideout = { tall = { "lockers", 8 }, wall = { "screens", 3.4 }, mid = { { "sofa", 7, 3, 3.4 }, { "table", 7, 3.2, 5 }, { "crates", 5, 3.6, 5 } } },
	office = { tall = { "shelves", 8.5 }, wall = { "cabinet", 3.6 }, mid = { { "desk", 8, 3.2, 4 }, { "desk", 8, 3.2, 4 }, { "sofa", 7, 3, 3.4 } } },
	gallery = { tall = { "painting", 9 }, wall = { "bench", 2 }, mid = { { "plinth", 4, 3.4, 4 }, { "plinth", 4, 3.4, 4 }, { "plinth", 4, 3.4, 4 } } },
	greenhouse = { tall = { "trellis", 9 }, wall = { "planter", 2.6 }, mid = { { "planter", 9, 2.6, 4 }, { "planter", 9, 2.6, 4 }, { "table", 6, 3, 4 } } },
	laundry = { tall = { "shelves", 8 }, wall = { "washers", 4 }, mid = { { "bench", 8, 2, 3 }, { "washers", 7, 4, 4 }, { "table", 6, 3, 4 } } },
	servers = { tall = { "rack", 9 }, wall = { "rack", 9 }, mid = { { "rack", 9, 9, 3 }, { "desk", 8, 3.2, 4 }, { "rack", 9, 9, 3 } } },
	workshop = { tall = { "shelves", 8.5 }, wall = { "workbench", 3.4 }, mid = { { "engine", 6, 4, 5 }, { "workbench", 8, 3.4, 4 }, { "crates", 5, 3.6, 5 } } },
	arcade = { tall = { "cabinets", 7.5 }, wall = { "cabinets", 7.5 }, mid = { { "cabinets", 8, 7.5, 4 }, { "sofa", 7, 3, 3.4 }, { "table", 6, 3, 4 } } },
	noodles = { tall = { "shelves", 8 }, wall = { "kitchen", 3.4 }, mid = { { "booth", 8, 3.4, 5 }, { "booth", 8, 3.4, 5 }, { "table", 5, 3, 5 } } },
}

local function indoors(plot)
	local base = CFrame.new(plot.x, plot.y, plot.z)
	local function put(kind, x, y, z, w, h, d, look)
		return box(kind, base * CFrame.new(x, y + h / 2, z), Vector3.new(w, h, d), look, plot)
	end
	for side, s in SIDES do
		local turn = CFrame.Angles(0, s.turn, 0)
		local function wall(x, w, kind, look)
			box(kind, base * turn * CFrame.new(x, STOREY / 2, -29.5), Vector3.new(w, STOREY, 1), look, plot)
		end
		if plot.open[side] then
			wall(-21.25, 17.5, "window")
			wall(21.25, 17.5, "wall")
			wall(0, 1.6, "pillar")
			-- A counter on the way in, low enough to vault without breaking stride.
			if (plot.index + #side) % 2 == 0 then
				box("prop", base * turn * CFrame.new(-LANE, 1.5, -13.5), Vector3.new(9, 3, 1.6), "counter", plot)
			end
		else
			wall(-15, 30, "wall")
			wall(15, 30, "window")
		end
	end

	local corners = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	local vent = plot.index % 4 + 1
	local set, used = FURNITURE[plot.theme], 0
	for i, q in corners do
		local sx, sz = q[1], q[2]
		if i == vent then
			plot.vent = Vector3.new(plot.x + sx * 21.5, plot.y, plot.z + sz * 21.5)
			box("updraft", CFrame.new(plot.vent + Vector3.new(0, 12, 0)), Vector3.new(14, 24, 14), "vent", plot)
			-- The roof, in four pieces round the hatch.
			local y = STOREY
			put("ceiling", 0, y, sz * -8, 60, 2, 44)
			put("ceiling", 0, y, sz * 29.5, 60, 2, 1)
			put("ceiling", sx * -8, y, sz * 21.5, 44, 2, 15)
			put("ceiling", sx * 29.5, y, sz * 21.5, 1, 2, 15)
			-- Screens on the far sides of the hatch, to stop anyone sailing off the roof.
			put("screen", sx * 29.5, ROOF, sz * 21.5, 1, 7, 17)
			put("screen", sx * 21.5, ROOF, sz * 29.5, 15, 7, 1)
			continue
		end
		used += 1
		local m = set.mid[used]
		put("prop", sx * 28, 0, sz * 20.5, 2, set.tall[2], 12, set.tall[1])
		put("prop", sx * 20, 0, sz * 27.7, 11, set.wall[2], 2.6, set.wall[1])
		put("prop", sx * 19.5, 0, sz * 19, m[2], m[3], m[4], m[1])
		table.insert(City.sparks, (base * CFrame.new(sx * 24.6, 2.5, sz * 24)).Position)
		if used > 1 then
			table.remove(City.sparks)
		end
	end
	addLink(plot.node, plot.top, "vent", {
		{ pos = plot.vent + Vector3.new(0, ROOF + 3, 0), act = "rise", radius = 2 },
		{ pos = plot.top.pos, radius = 5, wait = "Ground" },
	}, 1)
	table.insert(plot.lanes, { upper = true, from = plot.top.pos, to = plot.vent + Vector3.new(0, ROOF, 0) })
end

-- Roofs ------------------------------------------------------------------
local SETS = {
	hut = { { "hut", 0, 0, 11, 9, 11 } },
	coolers = { { "cooler", -3, -3, 5, 3.6, 6 }, { "cooler", 4, -3, 5, 3.6, 6 }, { "cooler", 0, 4.5, 9, 3, 4 } },
	garden = { { "planter", 0, -5, 12, 2.6, 3.4 }, { "planter", 0, 4.5, 12, 2.6, 3.4 }, { "bench", 0, 0, 7, 2, 2.4 } },
	laundry = { { "hut", -2, 3, 8, 8.5, 7 }, { "crates", 4.5, -4, 4, 3.6, 4 } },
	solar = { { "solar", 0, -5, 12, 2.4, 4 }, { "solar", 0, 0.5, 12, 2.4, 4 }, { "solar", 0, 6, 12, 2.4, 3 } },
	lounge = { { "sofa", -3, -4, 7, 3, 3.4 }, { "planter", 0, 5.5, 12, 2.6, 3 }, { "table", 4, 0, 4, 3, 4 } },
	stalls = { { "stall", -2, -4, 8, 3.2, 4 }, { "stall", 2, 4, 8, 3.2, 4 } },
	tank = { { "tank", 1, 1, 9, 11, 9 }, { "crates", -5, -5, 3.6, 3.6, 3.6 } },
	containers = { { "container", -3.5, 0, 6, 6.5, 13 }, { "container", 4, 2, 6, 4, 9 }, { "crates", 4, -5, 3.6, 3.6, 3.6 } },
}

local function laneGap(lanes, upper, x, z)
	local best = math.huge
	for _, lane in lanes do
		if lane.upper == upper then
			local dx, dz = lane.to.X - lane.from.X, lane.to.Z - lane.from.Z
			local len = dx * dx + dz * dz
			local s = math.clamp(((x - lane.from.X) * dx + (z - lane.from.Z) * dz) / math.max(len, 1e-3), 0, 1)
			best = math.min(best, Vector3.new(x - lane.from.X - dx * s, 0, z - lane.from.Z - dz * s).Magnitude)
		end
	end
	return best
end

local function outdoors(plot, upper)
	local y = plot.y + (if upper then ROOF else 0)
	local names = City.Districts[plot.district].roofs
	for i, q in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local cx, cz = plot.x + q[1] * (plot.hx - 8), plot.z + q[2] * (plot.hz - 8)
		local vent = upper and plot.vent and Vector3.new(plot.vent.X - cx, 0, plot.vent.Z - cz).Magnitude < 12
		if vent then
			continue
		end
		local roll, placed = rand(), 0
		if roll < 0.8 then
			for _, item in SETS[names[math.floor(rand() * #names) + 1]] do
				local x, z, w, h, d = cx + item[2] * q[1], cz + item[3] * q[2], item[4], item[5], item[6]
				-- Every corner of it has to stand well off the lanes.
				local clear = math.huge
				for _, ox in { -w / 2, 0, w / 2 } do
					for _, oz in { -d / 2, 0, d / 2 } do
						clear = math.min(clear, laneGap(plot.lanes, upper, x + ox, z + oz))
					end
				end
				if clear > 3.6 then
					placed += 1
					box("prop", CFrame.new(x, y + h / 2, z), Vector3.new(w, h, d), item[1], plot)
				end
			end
		end
		if placed == 0 and laneGap(plot.lanes, upper, cx, cz) > 3 and #City.sparks < 40 and (plot.index + i) % 3 == 0 then
			table.insert(City.sparks, Vector3.new(cx, y + 2.5, cz))
		end
	end
end

for _, plot in City.plots do
	if plot.theme then
		indoors(plot)
		outdoors(plot, true)
	else
		outdoors(plot, false)
	end
end

-- Getting around ---------------------------------------------------------
-- Quickest chain of links between two nodes, or nil.
function City.path(from, to)
	local cost, via, open, done = { [from.id] = 0 }, {}, { from }, {}
	while #open > 0 do
		local k = 1
		for i, n in open do
			if cost[n.id] < cost[open[k].id] then
				k = i
			end
		end
		local n = table.remove(open, k)
		if n == to then
			local out = {}
			while via[n.id] do
				table.insert(out, 1, via[n.id])
				n = via[n.id].from
			end
			return out, cost[to.id]
		end
		done[n.id] = true
		for _, l in n.links do
			local c = cost[n.id] + l.cost
			if not done[l.to.id] and (not cost[l.to.id] or c < cost[l.to.id]) then
				if not cost[l.to.id] then
					table.insert(open, l.to)
				end
				cost[l.to.id], via[l.to.id] = c, l
			end
		end
	end
	return nil
end

-- The node someone at `pos` is standing on.
function City.nodeAt(pos)
	local plot = City.plotAt(pos)
	if not plot then
		return nil
	end
	return if plot.top and pos.Y > plot.y + ROOF - 3 then plot.top else plot.node
end

function City.at(row, column, upper)
	local p = grid[row][column]
	return if upper then p.top else p.node
end

-- Hideouts: once found, they can be travelled to from the map.
City.hideouts = {}
for i, h in { { "The Drying Room", 4, 2 }, { "Floor Nine", 4, 6 }, { "Back Kitchen", 7, 2 }, { "Signal Box", 7, 7 } } do
	City.hideouts[i] = { id = i, name = h[1], node = City.at(h[2], h[3]), pos = City.at(h[2], h[3]).pos }
end

-- Time trials: touch each gate in order and get to the end. The way between is up to
-- the runner. Each has the same shape as a course, so boards, ghosts and medals just work.
City.trials = {}
for i, t in {
	{ "Washday", "Through the laundry, up the pipes, over the greenhouse.", { 36, 48, 78 }, { { 5, 2 }, { 4, 4 }, { 2, 4 }, { 1, 2, true } } },
	{ "Closing Bell", "Lobby to gallery before the doors lock.", { 24, 32, 52 }, { { 5, 8 }, { 4, 7 }, { 2, 7 }, { 1, 9, true } } },
	{ "Last Orders", "Arcade, noodle bar, arcade.", { 35, 47, 75 }, { { 6, 2 }, { 8, 4 }, { 9, 2 }, { 10, 4 } } },
	{ "Dead Freight", "Over the containers, through the racks.", { 35, 47, 75 }, { { 6, 8 }, { 8, 9 }, { 9, 8 }, { 10, 10 } } },
	{ "Crosstown", "Side to side, over the top of two skyscrapers.", { 55, 74, 118 }, { { 3, 1 }, { 3, 5 }, { 3, 8 }, { 3, 10 } } },
	{ "Downhill All the Way", "Skyscraper to street market, mostly by washing line.", { 55, 74, 118 }, { { 1, 4 }, { 4, 4 }, { 7, 3 }, { 10, 4 } } },
	{ "Thin Air", "Up the outside to the highest roof in the city.", { 28, 38, 60 }, { { 6, 6 }, { 5, 8 }, { 3, 9 }, { 3, 8 } } },
	{ "The Long Night", "Four districts, one lap.", { 111, 150, 240 }, { { 5, 3 }, { 2, 3 }, { 3, 7 }, { 7, 8 }, { 8, 3 }, { 4, 2 } } },
} do
	local nodes = {}
	for k, at in t[4] do
		nodes[k] = City.at(at[1], at[2], at[3])
	end
	local trial = {
		id = 10 + i,
		name = t[1],
		blurb = t[2],
		medals = { gold = t[3][1], silver = t[3][2], bronze = t[3][3] },
		city = City,
		origin = nodes[1].pos,
		nodes = nodes,
		goal = nodes[#nodes].pos,
		sparks = {},
		checkpoints = {},
		killY = City.killY,
	}
	for k = 1, #nodes - 1 do
		local way = nodes[k + 1].pos - nodes[k].pos
		trial.checkpoints[k] = { pos = nodes[k].pos, face = Vector3.new(way.X, 0, way.Z).Unit, hint = if k == 1 then t[2] else nil }
	end
	City.trials[i] = trial
end

-- The quickest links through every gate of a trial.
function City.route(trial)
	local all = {}
	for k = 1, #trial.nodes - 1 do
		for _, l in City.path(trial.nodes[k], trial.nodes[k + 1]) do
			table.insert(all, l)
		end
	end
	return all
end

return City
