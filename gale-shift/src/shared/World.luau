-- Collision world made of oriented boxes. It uses only Vector3/CFrame maths, so
-- the same code runs in the game and in the command-line tests.

local World = {}
World.__index = World

local EPS = 1e-6

-- Boxes are filed by the squares of ground they stand over, so a city costs no more
-- to run through than a single course.
local CELL = 20

local function key(i, k)
	return i * 65536 + k
end

function World.new(boxes)
	local solids, drafts, cells = {}, {}, {}
	for _, b in boxes do
		local entry = {
			cf = b.cf,
			pos = b.cf.Position,
			half = b.size / 2,
			radius = b.size.Magnitude / 2,
			kind = b.kind,
		}
		if b.kind == "updraft" then
			table.insert(drafts, entry)
		elseif b.solid ~= false then
			table.insert(solids, entry)
			entry.order = #solids
			-- Extent of the turned box along world X and Z.
			local h = entry.half
			local x, y, z = b.cf:VectorToWorldSpace(Vector3.new(h.X, 0, 0)), b.cf:VectorToWorldSpace(Vector3.new(0, h.Y, 0)), b.cf:VectorToWorldSpace(Vector3.new(0, 0, h.Z))
			local ex = math.abs(x.X) + math.abs(y.X) + math.abs(z.X)
			local ez = math.abs(x.Z) + math.abs(y.Z) + math.abs(z.Z)
			for i = (entry.pos.X - ex) // CELL, (entry.pos.X + ex) // CELL do
				for k = (entry.pos.Z - ez) // CELL, (entry.pos.Z + ez) // CELL do
					local id = key(i, k)
					cells[id] = cells[id] or {}
					table.insert(cells[id], entry)
				end
			end
		end
	end
	return setmetatable({ solids = solids, drafts = drafts, cells = cells, stamp = 0 }, World)
end

local function distanceTo(box, p)
	local l, h = box.cf:PointToObjectSpace(p), box.half
	local x = math.max(math.abs(l.X) - h.X, 0)
	local y = math.max(math.abs(l.Y) - h.Y, 0)
	local z = math.max(math.abs(l.Z) - h.Z, 0)
	return math.sqrt(x * x + y * y + z * z)
end

local function byOrder(a, b)
	return a.order < b.order
end

-- Solid boxes within `r` of `p`.
function World:near(p, r)
	local out = {}
	self.stamp += 1
	local stamp = self.stamp
	for i = (p.X - r) // CELL, (p.X + r) // CELL do
		for k = (p.Z - r) // CELL, (p.Z + r) // CELL do
			for _, b in self.cells[key(i, k)] or {} do
				if b.stamp ~= stamp then
					b.stamp = stamp
					if (b.pos - p).Magnitude <= b.radius + r and distanceTo(b, p) <= r then
						table.insert(out, b)
					end
				end
			end
		end
	end
	-- Same order every time, whichever square a box was found in.
	table.sort(out, byOrder)
	return out
end

-- Everything standing over or under a point, for straight-down rays.
function World:column(p)
	return self.cells[key(p.X // CELL, p.Z // CELL)] or {}
end

function World:inUpdraft(p)
	for _, b in self.drafts do
		if distanceTo(b, p) <= 0 then
			return true
		end
	end
	return false
end

-- Nearest hit along origin + dir * t for 0 <= t <= length (dir is a unit vector).
-- The second result is true when the ray starts inside a box; that box is skipped.
function World.ray(boxes, origin, dir, length)
	local best, inside = nil, false
	for _, b in boxes do
		local o, d, h = b.cf:PointToObjectSpace(origin), b.cf:VectorToObjectSpace(dir), b.half
		local tmin, tmax, axis, sign, miss = -math.huge, math.huge, 1, 1, false
		for i = 1, 3 do
			local oi = if i == 1 then o.X elseif i == 2 then o.Y else o.Z
			local di = if i == 1 then d.X elseif i == 2 then d.Y else d.Z
			local hi = if i == 1 then h.X elseif i == 2 then h.Y else h.Z
			if math.abs(di) < EPS then
				if math.abs(oi) > hi then
					miss = true
					break
				end
			else
				local t1, t2 = (-hi - oi) / di, (hi - oi) / di
				if t1 > t2 then
					t1, t2 = t2, t1
				end
				if t1 > tmin then
					tmin, axis, sign = t1, i, if di > 0 then -1 else 1
				end
				tmax = math.min(tmax, t2)
			end
		end
		if not miss and tmin <= tmax and tmax >= 0 then
			if tmin < 0 then
				inside = true
			elseif tmin <= length and (not best or tmin < best.t) then
				local n = Vector3.new(
					if axis == 1 then sign else 0,
					if axis == 2 then sign else 0,
					if axis == 3 then sign else 0
				)
				best = { t = tmin, normal = b.cf:VectorToWorldSpace(n), point = origin + dir * tmin, box = b }
			end
		end
	end
	return best, inside
end

-- How far a sphere must move to leave the box: depth and world normal, or nil.
function World.overlap(box, center, r)
	local l, h = box.cf:PointToObjectSpace(center), box.half
	local c = Vector3.new(
		math.clamp(l.X, -h.X, h.X),
		math.clamp(l.Y, -h.Y, h.Y),
		math.clamp(l.Z, -h.Z, h.Z)
	)
	local diff = l - c
	local dist = diff.Magnitude
	if dist >= r then
		return nil
	end
	if dist > EPS then
		return r - dist, box.cf:VectorToWorldSpace(diff / dist)
	end
	-- Centre is inside: leave through the nearest face.
	local dx, dy, dz = h.X - math.abs(l.X), h.Y - math.abs(l.Y), h.Z - math.abs(l.Z)
	local n, depth
	if dx <= dy and dx <= dz then
		n, depth = Vector3.new(if l.X < 0 then -1 else 1, 0, 0), dx
	elseif dz <= dy then
		n, depth = Vector3.new(0, 0, if l.Z < 0 then -1 else 1), dz
	else
		n, depth = Vector3.new(0, if l.Y < 0 then -1 else 1, 0), dy
	end
	return depth + r, box.cf:VectorToWorldSpace(n)
end

return World
