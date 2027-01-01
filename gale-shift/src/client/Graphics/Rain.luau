-- Rain as real streaks that fall, hit the course and splash. Made of parts on
-- purpose: particles are thinned out or hidden by Roblox's own quality setting.
local Kit = require(script.Parent.Kit)
local World = require(game:GetService("ReplicatedStorage").Shared.World)

local Rain = {}

local DOWN = Vector3.new(0, -1, 0)
local WIND = Vector3.new(9, -118, 5) -- studs per second
local LEAN = CFrame.lookAt(Vector3.zero, WIND)
local AWAY = CFrame.new(0, -900, 0)

-- Near drops are fine and short; far ones are long and faint, to fill the air.
local LAYERS = {
	{ count = 300, reach = 34, inner = 4, above = 26, below = 14, size = Vector3.new(0.045, 0.045, 3.2), transparency = 0.45 },
	{ count = 260, reach = 95, inner = 32, above = 60, below = 50, size = Vector3.new(0.11, 0.11, 9), transparency = 0.68 },
}
local SPLASHES = 90
local SPLASH_LIFE = 0.24
local STREAMS = 60 -- rising streaks in each updraft

local drops, dropParts, dropFrames = {}, {}, {}
local splashes, nextSplash = {}, 1
local streams, streamParts, streamFrames = {}, {}, {}
local folder
local share = 1

function Rain.start()
	folder = Kit.folder("Rain", workspace)
	for _, layer in LAYERS do
		for i = 1, layer.count do
			local p = Kit.glow(folder, "Drop", AWAY, layer.size, Color3.fromRGB(168, 190, 232), layer.transparency)
			table.insert(dropParts, p)
			table.insert(dropFrames, AWAY)
			table.insert(drops, { layer = layer, rank = i / layer.count, pos = nil, floor = 0 })
		end
	end
	for i = 1, SPLASHES do
		splashes[i] = { part = Kit.column(folder, "Splash", AWAY, 0.1, 0.04, Color3.fromRGB(190, 210, 245), Enum.Material.Neon, 1), age = 1 }
	end
end

function Rain.setTier(tier)
	share = if tier >= 3 then 1 elseif tier == 2 then 0.6 else 0.3
end

-- Rising air gets the same treatment as rain, the other way up.
function Rain.setDrafts(boxes)
	for _, p in streamParts do
		p:Destroy()
	end
	streams, streamParts, streamFrames = {}, {}, {}
	for _, box in boxes do
		for i = 1, STREAMS do
			local p = Kit.glow(folder, "Stream", AWAY, Vector3.new(0.12, 5 + i % 4 * 2, 0.12), Kit.Colors.air, 0.5)
			table.insert(streamParts, p)
			table.insert(streams, {
				box = box,
				angle = math.random() * math.pi * 2,
				r = math.sqrt(math.random()) * (math.min(box.size.X, box.size.Z) / 2 - 1),
				y = math.random() * box.size.Y,
				speed = 45 + math.random() * 35,
			})
		end
	end
end

-- Where a drop at `pos` will stop: the first course surface below it.
local function floorBelow(world, pos, depth)
	local hit = World.ray(world:near(pos + DOWN * depth / 2, depth / 2 + 1), pos, DOWN, depth)
	return hit and hit.point.Y
end

local function splash(pos)
	local s = splashes[nextSplash]
	nextSplash = nextSplash % SPLASHES + 1
	s.age, s.pos = 0, pos
end

local function spawnDrop(d, eye, ahead, world, anywhere)
	local l = d.layer
	local x = eye.X + ahead.X + (math.random() * 2 - 1) * l.reach
	local z = eye.Z + ahead.Z + (math.random() * 2 - 1) * l.reach
	local height = if anywhere then math.random() * (l.above + l.below) - l.below else l.above * (0.75 + math.random() * 0.25)
	d.pos = Vector3.new(x, eye.Y + height, z)
	d.floor, d.hits = eye.Y - l.below, false
	-- Drift on the way down is small, so look straight down from the landing point.
	local y = floorBelow(world, Vector3.new(x, eye.Y + l.above, z), l.above + l.below)
	if y then
		d.floor, d.hits = y, true
		if d.pos.Y < y then
			d.pos = Vector3.new(x, eye.Y + l.above, z)
		end
	end
end

function Rain.update(t, dt, eye, vel, world)
	local ahead = Vector3.new(vel.X, 0, vel.Z) * 0.3
	for i, d in drops do
		if d.rank > share then
			dropFrames[i] = AWAY
			continue
		end
		local l = d.layer
		if not d.pos then
			spawnDrop(d, eye, ahead, world, true)
		else
			d.pos += WIND * dt
			local off = d.pos - eye
			if d.pos.Y - l.size.Z / 2 <= d.floor then
				if d.hits and l.reach < 50 then
					splash(Vector3.new(d.pos.X, d.floor + 0.05, d.pos.Z))
				end
				spawnDrop(d, eye, ahead, world, false)
			elseif math.max(math.abs(off.X), math.abs(off.Z)) > l.reach * 1.6 or off.Y > l.above * 1.5 then
				spawnDrop(d, eye, ahead, world, true)
			end
		end
		-- Drops right in front of the lens would look like white bars.
		local dx, dz = d.pos.X - eye.X, d.pos.Z - eye.Z
		dropFrames[i] = if dx * dx + dz * dz < l.inner * l.inner then AWAY else LEAN + d.pos
	end
	workspace:BulkMoveTo(dropParts, dropFrames, Enum.BulkMoveMode.FireCFrameChanged)

	for _, s in splashes do
		if s.age < SPLASH_LIFE then
			if s.age == 0 then
				s.part.CFrame = CFrame.new(s.pos) * CFrame.Angles(0, 0, math.pi / 2)
			end
			s.age += dt
			local a = math.min(s.age / SPLASH_LIFE, 1)
			local w = 0.15 + a * 0.9
			s.part.Size = Vector3.new(0.04, w, w)
			s.part.Transparency = 0.5 + a * 0.5
		end
	end

	if #streamParts > 0 then
		for i, s in streams do
			s.y = (s.y + s.speed * dt) % s.box.size.Y
			local a = s.angle + t * 0.9 + s.y * 0.03
			streamFrames[i] = s.box.cf * CFrame.new(math.cos(a) * s.r, s.y - s.box.size.Y / 2, math.sin(a) * s.r)
		end
		workspace:BulkMoveTo(streamParts, streamFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

return Rain
