-- Course data. Everything is written in course coordinates: f = forward (-Z),
-- x = right, y = up. `route` is the line the test bot runs to prove a course works.

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function builder(origin)
	local L = { boxes = {}, sparks = {}, zips = {}, checkpoints = {}, route = {}, origin = origin }

	-- Everything added after L.widen(n) sits n studs further on, which opens a
	-- longer gap without renumbering the rest of the course.
	local shift = 0
	function L.widen(n)
		shift += n
	end

	local function at(f, x, y)
		return origin + Vector3.new(x, y, -(f + shift))
	end
	L.at = at

	-- Axis-aligned box: f0..f1, x0..x1, y0..y1
	function L.box(kind, f0, f1, x0, x1, y0, y1)
		table.insert(L.boxes, {
			kind = kind,
			cf = CFrame.new(at((f0 + f1) / 2, (x0 + x1) / 2, (y0 + y1) / 2)),
			size = Vector3.new(x1 - x0, y1 - y0, f1 - f0),
			solid = kind ~= "updraft",
		})
	end

	-- Rooftop: a tower down to the street, or a slab when `thick` is given.
	function L.deck(f0, f1, x0, x1, top, thick)
		L.box(if thick then "slab" else "tower", f0, f1, x0, x1, if thick then top - thick else -76, top)
	end

	-- Downhill (or uphill) slab whose top surface goes from y0 at f0 to y1 at f1.
	function L.ramp(f0, f1, x0, x1, y0, y1)
		local run, rise = f1 - f0, y1 - y0
		local len = math.sqrt(run * run + rise * rise)
		local pitch = math.atan2(rise, run)
		local cf = CFrame.new(at((f0 + f1) / 2, (x0 + x1) / 2, (y0 + y1) / 2))
			* CFrame.Angles(pitch, 0, 0)
			* CFrame.new(0, -1, 0)
		table.insert(L.boxes, { kind = "ramp", cf = cf, size = Vector3.new(x1 - x0, 2, len), solid = true })
	end

	function L.zip(f0, x0, y0, f1, x1, y1)
		table.insert(L.zips, { a = at(f0, x0, y0), b = at(f1, x1, y1), sag = 2.5 })
	end

	-- face: direction a runner looks after respawning here, as (forward, right)
	function L.checkpoint(f, x, y, hint, faceF, faceX)
		table.insert(L.checkpoints, {
			pos = at(f, x, y),
			face = Vector3.new(faceX or 0, 0, -(faceF or 1)),
			hint = hint,
		})
	end

	-- Hidden collectible, given by its height above the runner's feet line.
	function L.spark(f, x, y)
		table.insert(L.sparks, at(f, x, y))
	end

	function L.finish(f, x, y)
		L.goal = at(f, x, y)
	end

	-- Bot waypoint. act: "jump", "slide" (holds for `hold` seconds), "turnjump", "roll".
	-- wait: only counts once the runner is in that state.
	function L.go(f, x, act, hold, wait)
		table.insert(L.route, { pos = at(f, x, 0), act = act, hold = hold, wait = wait })
	end

	-- Machinery along the sides of the roofs: solid, low enough to vault, and kept
	-- off the route and out from under anything overhead.
	function L.furnish(seed)
		local function rand()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local function nearRoute(x, z)
			for i = 1, #L.route - 1 do
				local a, b = L.route[i].pos, L.route[i + 1].pos
				local dx, dz = b.X - a.X, b.Z - a.Z
				local len = dx * dx + dz * dz
				local s = if len > 0 then math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / len, 0, 1) else 0
				if (Vector3.new(x - a.X - dx * s, 0, z - a.Z - dz * s)).Magnitude < 7.5 then
					return true
				end
			end
			return false
		end
		local props = {}
		for _, b in L.boxes do
			local p, h = b.cf.Position, b.size / 2
			if b.kind ~= "tower" then
				continue
			end
			for z = p.Z - h.Z + 11, p.Z + h.Z - 11, 12 do
				for _, side in { -1, 1 } do
					local size = Vector3.new(3 + rand(), 2.6 + rand() * 1.2, 4 + rand() * 2.5)
					local at = Vector3.new(p.X + side * (h.X - size.X / 2 - 0.3), p.Y + h.Y + size.Y / 2, z)
					local blocked = rand() > 0.62 or nearRoute(at.X, at.Z)
					-- Fast flights out of an updraft land anywhere on the next roof.
					for _, o in L.boxes do
						if o.kind == "updraft" and (flat(o.cf.Position) - flat(at)).Magnitude < 75 then
							blocked = true
						end
					end
					for _, o in L.boxes do
						local d = o.cf.Position - at
						local reach = (o.size + size) / 2 + Vector3.new(3, 8, 3)
						if o ~= b and math.abs(d.X) < reach.X and math.abs(d.Y) < reach.Y and math.abs(d.Z) < reach.Z then
							blocked = true
						end
					end
					if not blocked then
						table.insert(props, { kind = "prop", cf = CFrame.new(at), size = size, solid = true })
					end
				end
			end
		end
		for _, prop in props do
			table.insert(L.boxes, prop)
		end
	end
	return L
end

local function firstLight()
	local L = builder(Vector3.new(0, 0, 0))
	L.name, L.blurb = "First Light", "Over the night market. Learn every move."
	L.medals = { gold = 18, silver = 24, bronze = 36 }

	L.deck(-10, 60, -12, 12, 0)
	L.box("guide", 32, 34, -12, 12, 0, 3)
	L.checkpoint(0, 0, 0, "Low rails are vaulted for you. JUMP at the edge.")
	L.go(58, 0, "jump")
	L.spark(52, -10, 3)

	L.deck(74, 130, -12, 12, -2)
	L.box("barrier", 95, 99, -12, 12, 1, 9)
	L.checkpoint(82, 0, -2, "Hold SLIDE to get under the pipe. Then SPRINT: the next gap is too wide to run.")
	L.go(88, 0, "slide", 0.45)
	L.go(128.5, 0, "jump")
	L.spark(104, 10, 1)

	L.widen(9) -- a sprint jump
	L.deck(150, 190, -12, 12, -4)
	L.checkpoint(158, 0, -4, "JUMP at the wall and keep moving into it to climb.")
	L.go(184, 0, "jump")

	L.deck(190, 240, -12, 12, 8)
	L.checkpoint(202, 0, 8, "JUMP beside the copper wall to run along it. JUMP again to leap away.")
	L.go(236, 4, "jump")
	L.box("guide", 240, 284, 6, 8, 0, 40)
	L.go(274, 4)
	L.spark(262, 4.5, 21)

	L.deck(285, 330, -18, 18, 6)
	L.checkpoint(298, 0, 6, "JUMP for the washing line to ride it. They work both ways.")
	L.go(328, 0, "jump")
	L.zip(330, 0, 15, 430, 0, -4)
	L.spark(385, 0, 1)

	L.deck(425, 480, -12, 12, -14)
	L.checkpoint(442, 0, -14, "Leap into the rising air. It carries you up.")
	L.go(478, 0, "jump")
	L.box("updraft", 482, 502, -12, 12, -40, 16)

	L.deck(503, 560, -12, 12, 14)
	L.finish(545, 0, 14)
	L.spark(512, -10, 17)
	L.go(545, 0)
	return L
end

local function crosswind()
	local L = builder(Vector3.new(1500, 0, 0))
	L.name, L.blurb = "Crosswind", "Wall to wall across the exchange towers."
	L.medals = { gold = 19, silver = 26, bronze = 38 }

	L.deck(-10, 40, -12, 12, 0)
	L.ramp(40, 80, -12, 12, 0, -16)
	L.deck(80, 100, -12, 12, -16)
	L.checkpoint(0, 0, 0, "SPRINT, then hold SLIDE down the slope to keep the speed for free.")
	L.go(38, 0, "slide", 1.0)
	L.go(98, 0, "jump")
	L.spark(90, 10, -13)

	L.widen(9) -- a sprint jump
	L.deck(122, 152, -12, 12, -18)
	L.checkpoint(130, 0, -18, "Run one wall, leap to the other.")
	L.go(149, 4, "jump")
	L.box("guide", 154, 190, 6, 8, -26, 20)
	L.go(180, 4, "jump")
	L.spark(170, 4.5, -6)
	L.box("guide", 180, 238, -8, -6, -26, 20)
	L.go(229, -4)

	L.deck(244, 280, -18, 18, -18)
	L.deck(244, 265, 2, 14, -4, 2)
	L.checkpoint(254, 0, -18, "Climb, TURN on the wall, then JUMP to the ledge behind you.")
	L.go(273, 0, "jump")
	L.go(281, 0, "turnjump", nil, "Climb")
	L.go(254, 6, nil, nil, "Ground")
	L.go(262.5, 6, "jump")
	L.spark(248, 11, -1)

	L.deck(280, 320, -18, 18, 10)
	L.checkpoint(300, 0, 10, "The route turns east.", 0, 1)
	L.go(300, 0, nil, nil, "Ground")
	L.go(300, 16.5, "jump")
	L.zip(300, 18, 19, 300, 112, 2)
	L.spark(316, -14, 13)

	L.deck(284, 316, 106, 156, -8)
	L.checkpoint(300, 120, -8, "Ride the updraft to the relay.", 0, 1)
	L.go(300, 154, "jump")
	L.box("updraft", 284, 316, 158, 176, -40, 24)

	L.deck(284, 316, 177, 225, 22)
	L.finish(300, 212, 22)
	L.spark(288, 184, 25)
	L.go(300, 212)
	return L
end

local function stormbreak()
	local L = builder(Vector3.new(3000, 0, 0))
	L.name, L.blurb = "Stormbreak", "The front is here. Don't stop moving."
	L.medals = { gold = 25, silver = 33, bronze = 50 }

	L.deck(-20, 30, -12, 12, 0)
	L.box("guide", 14, 15, -12, 12, 0, 3)
	L.checkpoint(-10, 0, 0, "Save your stamina for the edge. These gaps need a SPRINT.")
	L.go(28.5, 0, "jump")

	L.widen(9) -- a sprint jump
	L.deck(50, 92, -12, 12, 1)
	L.box("barrier", 70, 74, -12, 12, 4, 12)
	L.checkpoint(56, 0, 1, "Three walls. Don't look down.")
	L.go(64, 0, "slide", 0.45)
	L.go(90, -4, "jump")
	L.box("guide", 94, 130, -8, -6, -10, 44)
	L.go(122, -4, "jump")
	L.spark(84, 10, 4)
	L.box("guide", 124, 172, 6, 8, -10, 44)
	L.go(163, 4, "jump")
	L.box("guide", 165, 214, -8, -6, -10, 44)
	L.go(205, -4)

	L.deck(218, 250, -18, 18, 8)
	L.checkpoint(226, 0, 8, "Up, then a long way down.")
	L.go(248, 0, "jump")
	L.spark(222, 15, 11)
	L.box("updraft", 252, 269, -12, 12, -40, 28)

	L.deck(270, 318, -12, 12, 26)
	L.checkpoint(304, 0, 26, "Long drop: tap SLIDE just before you land to roll.")
	L.go(317, 0)
	L.widen(18) -- the roof above is long, to catch a fast flight

	L.deck(304, 350, -12, 12, 0)
	L.go(330, 0, "roll", 0.1)
	L.spark(308, -10, 3)
	L.checkpoint(326, 0, 0, "Climb, then catch the line.")
	L.go(344, 0, "jump")
	L.deck(350, 380, -18, 18, 13)
	L.go(362, 0, nil, nil, "Ground")
	L.go(378, 0, "jump")
	L.zip(380, 0, 22, 480, 0, -4)
	L.spark(430, 0, 5)

	L.deck(474, 500, -12, 12, -14)
	L.ramp(500, 536, -12, 12, -14, -28)
	L.deck(536, 546, -12, 12, -28)
	L.checkpoint(486, 0, -14, "Slide the spillway and jump late.")
	L.go(498, 0, "slide", 0.9)
	L.go(544.5, 0, "jump")

	L.deck(568, 592, -18, 18, -30)
	L.deck(566, 577, 2, 14, -15, 1)
	L.checkpoint(580, 0, -30, "Climb, TURN, leap back, then over the top.")
	L.go(586, 0, "jump")
	L.go(593, 0, "turnjump", nil, "Climb")
	L.go(571, 5, nil, nil, "Ground")
	L.go(575.5, 5, "jump")
	L.spark(573, 12, -12)

	L.deck(592, 650, -18, 18, 0)
	L.finish(636, 0, 0)
	L.go(636, 0)
	return L
end

local Levels = { firstLight(), crosswind(), stormbreak() }
for i, level in Levels do
	level.id = i
	level.killY = -62
	level.furnish(i * 41)
end

Levels.CheckpointRadius = 13

-- True when feet at `pos` are on the marker at `target`.
function Levels.reached(pos, target)
	local d = pos - target
	return Vector3.new(d.X, 0, d.Z).Magnitude < Levels.CheckpointRadius and math.abs(d.Y) < 6
end

Levels.SparkRadius = 5

-- True when a runner whose feet are at `pos` can touch the spark at `target`.
function Levels.touches(pos, target)
	return (pos + Vector3.new(0, 2.5, 0) - target).Magnitude < Levels.SparkRadius
end

return Levels
