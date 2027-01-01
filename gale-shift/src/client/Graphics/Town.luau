-- The open city's scenery. A plain shell of every building always stands; roofs, signs
-- and rooms are only fitted out around the runner, a little each frame.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local City = require(Shared:WaitForChild("City"))
local Climb = require(script.Parent.Climb)
local Course = require(script.Parent.Course)
local Furniture = require(script.Parent.Furniture)
local Kit = require(script.Parent.Kit)
local Signs = require(script.Parent.Signs)
local Skyline = require(script.Parent.Skyline)

local Town = {}

local M = Enum.Material
local C = Kit.Colors
local NEAR, FAR = 190, 260 -- fitted out within NEAR of the runner, cleared beyond FAR

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local N = Kit.Neon
-- Walls are dark and floors pale: the eye has to find an edge at a full run.
local STYLES = {
	stacks = { wall = rgb(116, 90, 92), material = M.Brick, roof = rgb(164, 152, 148), neon = { N[4], N[1] }, windows = { 1, 2 } },
	exchange = { wall = rgb(66, 82, 120), material = M.Metal, roof = rgb(146, 158, 182), neon = { N[2], N[3] }, windows = { 3, 4 } },
	market = { wall = rgb(102, 76, 108), material = M.Concrete, roof = rgb(162, 146, 168), neon = { N[1], N[5] }, windows = { 1, 5 } },
	yard = { wall = rgb(76, 98, 104), material = M.CorrodedMetal, roof = rgb(146, 160, 158), neon = { N[3], N[4] }, windows = { 2, 3 } },
}
local ROOMS = {
	apartment = { wall = rgb(132, 104, 104), floor = rgb(172, 132, 100), material = M.WoodPlanks, light = rgb(255, 206, 150), rug = rgb(104, 50, 72) },
	hideout = { wall = rgb(76, 96, 106), floor = rgb(138, 140, 148), material = M.Concrete, light = rgb(150, 240, 220), rug = rgb(40, 92, 98) },
	office = { wall = rgb(84, 96, 126), floor = rgb(132, 144, 168), material = M.Fabric, light = rgb(206, 226, 255), rug = rgb(54, 62, 84) },
	gallery = { wall = rgb(146, 142, 164), floor = rgb(212, 208, 216), material = M.Marble, light = rgb(244, 236, 255), rug = rgb(96, 88, 110) },
	greenhouse = { wall = rgb(82, 102, 88), floor = rgb(154, 146, 130), material = M.Cobblestone, light = rgb(214, 176, 255), rug = rgb(50, 92, 66) },
	laundry = { wall = rgb(114, 140, 154), floor = rgb(194, 204, 208), material = M.SmoothPlastic, light = rgb(206, 240, 255), rug = rgb(88, 130, 146) },
	servers = { wall = rgb(52, 62, 84), floor = rgb(116, 124, 144), material = M.DiamondPlate, light = rgb(110, 190, 255), rug = rgb(34, 40, 56) },
	workshop = { wall = rgb(96, 86, 82), floor = rgb(152, 148, 144), material = M.Concrete, light = rgb(255, 220, 176), rug = rgb(62, 58, 62) },
	arcade = { wall = rgb(70, 52, 108), floor = rgb(120, 104, 160), material = M.Fabric, light = rgb(226, 110, 255), rug = rgb(84, 40, 104) },
	noodles = { wall = rgb(120, 62, 52), floor = rgb(166, 122, 96), material = M.WoodPlanks, light = rgb(255, 176, 120), rug = rgb(128, 48, 48) },
}

local byPlot = {}
for _, plot in City.plots do
	byPlot[plot] = { boxes = {}, zips = {}, pipes = {}, exits = {} }
end
for _, b in City.boxes do
	table.insert(byPlot[b.plot].boxes, b)
end
for _, z in City.zips do
	table.insert(byPlot[z.plot].zips, z)
end
for _, p in City.pipes do
	table.insert(byPlot[p.plot].pipes, p)
end
for _, l in City.links do
	if l.edge then
		table.insert(byPlot[l.from.plot].exits, l)
	end
end

-- Shell ------------------------------------------------------------------
local function shellOf(ctx, plot)
	local rng, style = ctx.rng, STYLES[plot.district]
	local h = plot.y - City.street
	local w, d = plot.hx * 2, plot.hz * 2
	Kit.part(ctx.base, "Tower", CFrame.new(plot.x, City.street + (h - 1) / 2, plot.z), Vector3.new(w, h - 1, d), style.wall, style.material)
	local floor = if plot.theme then ROOMS[plot.theme] else { floor = style.roof, material = M.Concrete }
	Kit.part(ctx.base, "Roof", CFrame.new(plot.x, plot.y - 0.5, plot.z), Vector3.new(w, 1, d), floor.floor, floor.material)
	local neon = Kit.pick(rng, style.neon)
	local top = plot.y + (if plot.theme then City.roof else 0)
	for k = 0, 3 do
		local half, wide = if k % 2 == 0 then plot.hz else plot.hx, if k % 2 == 0 then w else d
		local face = CFrame.new(plot.x, 0, plot.z) * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0, -half)
		Kit.glow(ctx.base, "Trim", face * CFrame.new(0, top - 1.1, -0.08), Vector3.new(wide, 0.25, 0.2), neon)
		-- On a skyscraper the lit strips line up with the windows over the units.
		for y = plot.y - (if plot.tall then 8.5 else 14), City.street + 14, -15 do
			local run = Kit.between(rng, 0.2, 0.8) * wide
			local color = Kit.Windows[Kit.pick(rng, style.windows)]
			Kit.glow(ctx.base, "Lit", face * CFrame.new(Kit.between(rng, -0.46, 0.46) * (wide - run), y, -0.06), Vector3.new(run, 4, 0.16), color:Lerp(C.dark, Kit.between(rng, 0, 0.5)))
		end
	end
	for _, b in byPlot[plot].boxes do
		if b.kind == "window" then
			local glass = Kit.part(ctx.base, "Glass", b.cf, b.size, rgb(60, 92, 120), M.Glass, 0.55)
			glass.Reflectance = 0.06
			local s = b.size
			for _, y in { -1, 1 } do
				Kit.part(ctx.base, "Frame", b.cf * CFrame.new(0, y * (s.Y / 2 - 0.4), 0), Vector3.new(s.X, 0.8, 1.2), style.wall, M.Metal)
			end
			for x = -s.X / 2, s.X / 2 + 0.1, s.X / math.round(s.X / 8.75) do
				Kit.part(ctx.base, "Frame", b.cf * CFrame.new(math.clamp(x, -s.X / 2 + 0.3, s.X / 2 - 0.3), 0, 0), Vector3.new(0.6, s.Y, 1.2), style.wall, M.Metal)
			end
		elseif b.kind == "wall" then
			-- Cladding outside, painted plaster inside.
			Kit.part(ctx.base, "Wall", b.cf * CFrame.new(0, 0, -0.05), b.size - Vector3.new(0, 0, 0.1), style.wall, style.material)
			Kit.part(ctx.base, "Plaster", b.cf * CFrame.new(0, 0, b.size.Z / 2 - 0.05), Vector3.new(b.size.X, b.size.Y, 0.12), ROOMS[plot.theme].wall, M.SmoothPlastic)
		elseif b.kind == "pillar" then
			Kit.part(ctx.base, "Pillar", b.cf, b.size, style.wall, M.Concrete)
		elseif b.kind == "ceiling" then
			Kit.part(ctx.base, "Ceiling", b.cf, b.size, style.roof, M.Concrete)
			Kit.part(ctx.base, "Plaster", b.cf * CFrame.new(0, -b.size.Y / 2, 0), Vector3.new(b.size.X, 0.1, b.size.Z), ROOMS[plot.theme].wall:Lerp(C.dark, 0.25), M.SmoothPlastic)
		elseif b.kind == "screen" then
			Kit.part(ctx.base, "Screen", b.cf, b.size, rgb(70, 110, 140), M.Glass, 0.5)
			Kit.glow(ctx.base, "ScreenTop", b.cf * CFrame.new(0, b.size.Y / 2, 0), Vector3.new(b.size.X + 0.1, 0.3, b.size.Z + 0.1), C.air)
		elseif b.kind == "walkway" then
			Course.slab(ctx, b, false)
		end
	end
	-- Orange marks every way off a roof, and is used for nothing else.
	for _, l in byPlot[plot].exits do
		local at = l.edge * CFrame.new(l.x, 0, 0)
		if l.zip then
			-- A mark under the near end of a washing line.
			local near = if (l.zip.a - l.edge.Position).Magnitude < (l.zip.b - l.edge.Position).Magnitude then l.zip.a else l.zip.b
			at *= CFrame.new(0, 0, math.max(l.edge:PointToObjectSpace(near).Z + 2, 3))
			for _, s in { -1, 1 } do
				Kit.glow(ctx.base, "Exit", at * CFrame.new(s * 1, 0.05, 0) * CFrame.Angles(0, -s * 0.8, 0), Vector3.new(3.2, 0.1, 0.7), C.guide)
			end
			continue
		end
		Kit.glow(ctx.base, "Exit", at * CFrame.new(0, 0.03, 0.5), Vector3.new(8, 0.1, 1), C.guide)
		Kit.glow(ctx.base, "Exit", at * CFrame.new(0, -0.3, -0.1), Vector3.new(8, 0.5, 0.2), C.guide)
	end
end

-- Towers that close the view on every side; nobody gets to them.
local function rim(ctx)
	local rng, o = ctx.rng, City.origin
	for ring, r in { 500, 620 } do
		for a = 0, 1, if ring == 1 then 0.032 else 0.04 do
			-- Once round a square.
			local side, along = math.floor(a * 4) % 4, (a * 4 % 1) * 2 - 1
			local face = CFrame.new(o.X, City.street, o.Z) * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(along * r, 0, -r)
			local w, d, h = Kit.between(rng, 50, 84), Kit.between(rng, 40, 60), Kit.between(rng, 150, 260) + ring * 50
			local style = STYLES[Kit.pick(rng, { "stacks", "exchange", "market", "yard" })]
			Kit.part(ctx.base, "Block", face * CFrame.new(0, h / 2, 0), Vector3.new(w, h, d), style.wall:Lerp(C.dark, 0.3), style.material)
			-- The front of this frame faces out of the city, so the facade goes on the back.
			local inner = face * CFrame.new(0, 0, d / 2) * CFrame.Angles(0, math.pi, 0)
			Skyline.facade(ctx, inner, w, h, { style.wall, style.material }, false, 50)
			if Kit.chance(rng, 0.5) then
				Kit.glow(ctx.base, "Halo", face * CFrame.new(0, h, 0), Vector3.new(w + 1, 0.8, d + 1), Kit.pick(rng, N))
			end
			if ring == 1 and Kit.chance(rng, 0.3) then
				Signs.screen(ctx, inner * CFrame.new(0, 130, -1.5), w * 0.7, w * 0.4, Kit.pick(rng, N), Kit.pick(rng, N))
			end
		end
	end
end

local function shell(ctx)
	local o = City.origin
	local street = Kit.part(ctx.base, "Street", CFrame.new(o.X, City.street - 1, o.Z), Vector3.new(2000, 2, 2000), rgb(15, 16, 27), M.Asphalt)
	street.CastShadow = false
	for i, def in { { 10, 0.86, N[3] }, { 20, 0.92, N[1] }, { 30, 0.95, N[2] } } do
		Kit.glow(ctx.base, "Haze", CFrame.new(o.X + i, City.street + def[1], o.Z), Vector3.new(1400, 0.2, 1400), def[3]:Lerp(C.dark, 0.6), def[2])
	end
	for _, s in { -1, 1 } do
		for _, off in { -12, 12 } do
			local lane = if s == 1 then Vector3.new(0.8, 0.2, 1000) else Vector3.new(1000, 0.2, 0.8)
			local at = if s == 1 then Vector3.new(off, 0, 0) else Vector3.new(0, 0, off)
			Kit.glow(ctx.base, "Lane", CFrame.new(o.X + at.X, City.street + 0.2, o.Z + at.Z), lane, N[2], 0.3)
		end
	end
	for _, plot in City.plots do
		shellOf(ctx, plot)
	end
	rim(ctx)
	Skyline.landmark(ctx, o.X, o.Z - 860, City.street)
end

-- Fittings ---------------------------------------------------------------
local function room(ctx, plot)
	local look = ROOMS[plot.theme]
	local base = CFrame.new(plot.x, plot.y, plot.z)
	for _, s in { -1, 1 } do
		Kit.part(ctx.detail, "Rug", base * CFrame.new(s * 7, 0.02, 0), Vector3.new(6, 0.05, 54), look.rug, M.Fabric)
		Kit.part(ctx.detail, "Rug", base * CFrame.new(0, 0.03, s * 7), Vector3.new(54, 0.05, 6), look.rug, M.Fabric)
		for _, t in { -1, 1 } do
			local tube = Kit.glow(ctx.base, "RoomLight", base * CFrame.new(s * 12, City.storey - 0.2, t * 5), Vector3.new(0.7, 0.25, 9), look.light)
			Kit.part(ctx.detail, "LightCase", base * CFrame.new(s * 12, City.storey - 0.05, t * 5), Vector3.new(1.3, 0.2, 9.6), C.metal, M.Metal)
			if s == t then
				Kit.light(tube, "PointLight", look.light, 46, 2.2)
			end
		end
		-- Ducts and a cable tray along the ceiling, well over anyone's head.
		Kit.tube(ctx.detail, "Duct", base * CFrame.new(0, City.storey - 1.2, s * 19), 0.9, 42, C.metal, M.Metal)
	end
	for _, b in byPlot[plot].boxes do
		if b.kind == "wall" then
			local inner = b.cf * CFrame.new(0, 0, b.size.Z / 2)
			Kit.part(ctx.detail, "Skirting", inner * CFrame.new(0, -b.size.Y / 2 + 0.5, 0.06), Vector3.new(b.size.X, 1, 0.16), C.dark)
			Kit.glow(ctx.detail, "Cove", inner * CFrame.new(0, b.size.Y / 2 - 1, 0.12), Vector3.new(b.size.X, 0.2, 0.14), look.light)
			-- Posters: blocks of colour, no two alike.
			local spots: { number } = if b.size.X > 20 then { -8, 1, 10 } else { -3 }
			for _, x in spots do
				local w, h = Kit.between(ctx.rng, 3, 5), Kit.between(ctx.rng, 3, 4.5)
				local at = inner * CFrame.new(x, 2.6, 0.08)
				Kit.part(ctx.detail, "Poster", at, Vector3.new(w, h, 0.1), C.dark)
				for i = 1, 3 do
					Kit.part(ctx.detail, "Ink", at * CFrame.new(0, (i - 2) * h * 0.3, 0.05 + i * 0.01), Vector3.new(w * Kit.between(ctx.rng, 0.3, 0.9), h * 0.22, 0.05), Kit.pick(ctx.rng, N):Lerp(C.white, 0.2))
				end
			end
		end
	end
	local word = if plot.theme == "hideout" then N[4] else Kit.pick(ctx.rng, STYLES[plot.district].neon)
	local hx = if plot.open.north then 21 else 0
	Signs.wide(ctx, base * CFrame.new(-hx, 11.2, -28.4) * CFrame.Angles(0, math.pi, 0), 13, 3.6, word)
end

local function roof(ctx, plot, y, upper)
	local rng, style = ctx.rng, STYLES[plot.district]
	local top = CFrame.new(plot.x, y, plot.z)
	local w, d = plot.hx * 2, plot.hz * 2
	local vent = upper and plot.vent
	local function clear(x, z, r)
		return not vent or math.max(math.abs(plot.x + x - vent.X), math.abs(plot.z + z - vent.Z)) > 7.5 + r
	end
	Course.border(ctx.base, top, w, d)
	-- Panel seams stop short of the hatch.
	for i = -2, 2 do
		if clear(0, i * d / 6, 0) then
			Kit.part(ctx.detail, "Seam", top * CFrame.new(0, 0.01, i * d / 6), Vector3.new(w - 5, 0.03, 0.2), C.metal)
		end
		if clear(i * w / 6, 0, 0) then
			Kit.part(ctx.detail, "Seam", top * CFrame.new(i * w / 6, 0.01, 0), Vector3.new(0.2, 0.03, d - 5), C.metal)
		end
	end
	for _ = 1, 3 do
		local x, z, r = Kit.between(rng, -0.4, 0.4) * w, Kit.between(rng, -0.4, 0.4) * d, Kit.between(rng, 1.5, 3.4)
		if clear(x, z, r + 2) then
			Course.puddle(ctx, top * CFrame.new(x, 0, z), r)
		end
	end
	local s = if plot.index % 2 == 0 then 1 else -1
	Course.flood(ctx, top, s * (w / 2 + 0.6), s * d * 0.3, if plot.index % 3 == 0 then rgb(255, 232, 198) else rgb(216, 232, 255))
	if plot.tall then
		-- A landing pad for the helicopters.
		Kit.column(ctx.base, "Pad", top * CFrame.new(0, 0.03, 0), 9.5, 0.05, C.paint)
		Kit.column(ctx.base, "Pad", top * CFrame.new(0, 0.05, 0), 8.6, 0.05, rgb(70, 84, 112), M.Concrete)
		for x = -1, 1 do
			Kit.part(ctx.base, "Pad", top * CFrame.new(x * 2.6, 0.08, 0), Vector3.new(if x == 0 then 4 else 1.3, 0.05, if x == 0 then 1.3 else 9), C.paint)
		end
	end
	-- Corner posts and ledges give the upper walls some depth.
	for k = 0, 3 do
		local turn = CFrame.Angles(0, k * math.pi / 2, 0)
		local half, wide = if k % 2 == 0 then plot.hz else plot.hx, if k % 2 == 0 then w else d
		local face = CFrame.new(plot.x, plot.y, plot.z) * turn * CFrame.new(0, 0, -half)
		Kit.part(ctx.detail, "Post", face * CFrame.new(wide / 2 - 0.6, -26, -0.3), Vector3.new(1.6, 48, 1), C.metal, style.material)
		for _, down in { -4, -19, -34 } do
			Kit.part(ctx.detail, "Ledge", face * CFrame.new(0, down, -0.4), Vector3.new(wide, 0.7, 0.9), style.wall:Lerp(C.metal, 0.4), M.Metal)
		end
		for i = -3, 3 do
			Kit.part(ctx.detail, "Fin", face * CFrame.new(i * wide / 7.4, -19, -0.25), Vector3.new(0.5, 30, 0.6), style.wall, style.material)
		end
	end
end

local function signs(ctx, plot)
	local rng, style = ctx.rng, STYLES[plot.district]
	local put = 0
	for k, side in { "north", "west", "south", "east" } do
		if put < 2 and not plot.climbs[side] and not plot.tall and Kit.chance(rng, if plot.district == "market" then 0.6 else 0.35) then
			put += 1
			local half = if k % 2 == 1 then plot.hz else plot.hx
			local face = CFrame.new(plot.x, plot.y, plot.z) * CFrame.Angles(0, (k - 1) * math.pi / 2, 0) * CFrame.new(0, 0, -half)
			local neon = Kit.pick(rng, style.neon)
			if Kit.chance(rng, 0.35) then
				-- Hangs off a corner, clear of both lanes.
				Signs.blade(ctx, face * CFrame.new(-half + 3, -14, -3.4) * CFrame.Angles(0, math.pi / 2, 0), 20, neon)
			else
				Signs.wide(ctx, face * CFrame.new(0, -11, -1.4), 30, 8, neon)
			end
		end
	end
end

local function lanterns(ctx, plot, y)
	for i = -3, 3 do
		local at = CFrame.new(plot.x + i * 7, y + 12.5 - (9 - i * i) * 0.18, plot.z + i * 7)
		Kit.glow(ctx.detail, "Lantern", at, Vector3.new(1, 1.4, 1), Kit.pick(ctx.rng, { N[1], N[5], Kit.Windows[1] }))
		Kit.part(ctx.detail, "Line", at * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, -math.pi / 4, 0), Vector3.new(10, 0.06, 0.06), C.dark)
	end
	for _, s in { -1, 1 } do
		Kit.part(ctx.base, "Pole", CFrame.new(plot.x + s * 24.5, y + 6.7, plot.z + s * 24.5), Vector3.new(0.35, 13.4, 0.35), C.metal, M.Metal)
	end
end

local function dress(ctx, plot)
	local style, mine = STYLES[plot.district], byPlot[plot]
	local centre = Vector3.new(plot.x, 0, plot.z)
	for _, b in mine.boxes do
		if b.kind == "prop" then
			Furniture.build(ctx, b, style, centre)
		elseif b.kind == "updraft" then
			Course.fan(ctx, b)
		elseif b.kind == "barrier" then
			Course.duct(ctx, b)
		elseif Climb[b.kind] then
			Climb[b.kind](ctx, b)
		elseif b.kind == "guide" then
			if b.size.Z > 10 then
				Course.wall(ctx, b)
			else
				Course.rail(ctx, b)
			end
		end
	end
	for _, z in mine.zips do
		Course.line(ctx, z)
	end
	for _, p in mine.pipes do
		Climb.pipe(ctx, p)
	end
	if plot.theme then
		room(ctx, plot)
		roof(ctx, plot, plot.y + City.roof, true)
	else
		roof(ctx, plot, plot.y, false)
		if plot.district == "market" and plot.index % 2 == 0 then
			lanterns(ctx, plot, plot.y)
		end
	end
	signs(ctx, plot)
end

-- Streaming --------------------------------------------------------------
local function away(plot, eye)
	return Vector3.new(plot.x - eye.X, 0, plot.z - eye.Z).Magnitude
end

-- `root` is where chunks go. `changed(chunk, gone)` is told when one comes or goes.
function Town.new(ctx, root, changed)
	shell(ctx)
	return { root = root, chunks = {}, changed = changed, busy = false }
end

-- Fits out one building. Yields.
local function add(town, plot)
	local folder = Kit.folder("Plot" .. plot.index, nil)
	local ctx = { rng = Random.new(plot.index * 977), base = Kit.folder("Base", folder), detail = Kit.folder("Detail", folder), drafts = {}, lights = {}, animators = {}, folder = folder }
	function ctx.animate(fn)
		table.insert(ctx.animators, fn)
	end
	local ok, err = pcall(dress, ctx, plot)
	if not ok and not town.gone then
		warn("Building " .. plot.index .. " is missing some fittings: " .. tostring(err))
	end
	if town.gone then
		folder:Destroy()
		ctx.detail:Destroy()
		return
	end
	for _, d in folder:GetDescendants() do
		if d:IsA("Light") then
			table.insert(ctx.lights, d)
		end
	end
	town.chunks[plot] = ctx
	folder.Parent = town.root
	town.changed(ctx)
end

local function nearest(town, eye, within)
	local best, far = nil, within
	for _, plot in City.plots do
		local d = away(plot, eye)
		if d < far and not town.chunks[plot] then
			best, far = plot, d
		end
	end
	return best
end

-- Everything within reach of `eye`, before the runner is shown it. Yields.
function Town.fill(town, eye, within)
	if not nearest(town, eye, within) then
		return
	end
	while town.busy do
		task.wait()
	end
	town.busy = true
	Kit.batch = 300
	local plot = nearest(town, eye, within)
	while plot and not town.gone do
		add(town, plot)
		plot = nearest(town, eye, within)
	end
	town.busy = false
end

function Town.update(town, eye)
	for plot, ctx in town.chunks do
		if away(plot, eye) > FAR then
			town.chunks[plot] = nil
			ctx.folder:Destroy()
			ctx.detail:Destroy()
			town.changed(ctx, true)
			break -- one a frame is plenty
		end
	end
	local plot = not town.busy and nearest(town, eye, NEAR)
	if plot then
		town.busy = true
		Kit.batch = 50
		task.spawn(function()
			add(town, plot)
			town.busy = false
		end)
	end
end

function Town.close(town)
	town.gone = true
	for _, ctx in town.chunks do
		ctx.folder:Destroy()
		ctx.detail:Destroy()
	end
end

Town.Near = NEAR
return Town
