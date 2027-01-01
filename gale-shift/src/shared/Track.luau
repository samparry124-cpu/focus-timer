-- A recorded run: ten positions a second, packed into a short string so it can be
-- saved and raced against as a ghost.
local Track = {}

Track.Rate = 10
Track.MaxSeconds = 90
local SCALE = 10 -- tenths of a stud

-- `points` are positions relative to the course origin.
function Track.encode(points)
	local out = table.create(#points * 3)
	for _, p in points do
		for _, v in { p.X, p.Y, p.Z } do
			table.insert(out, string.format("%d", math.round(v * SCALE)))
		end
	end
	return table.concat(out, ",")
end

function Track.valid(text)
	return type(text) == "string" and #text > 0 and #text <= Track.MaxSeconds * Track.Rate * 20 and not string.find(text, "[^%d,%-]")
end

function Track.decode(text)
	if not Track.valid(text) then
		return nil
	end
	local n, points = {}, {}
	for piece in string.gmatch(text, "[^,]+") do
		local v = tonumber(piece)
		if not v or math.abs(v) > 1e6 then
			return nil
		end
		table.insert(n, v / SCALE)
	end
	for i = 1, #n - 2, 3 do
		table.insert(points, Vector3.new(n[i], n[i + 1], n[i + 2]))
	end
	return if #points > 1 then points else nil
end

-- Position at time `t`, and the direction of travel. Nil once the run is over.
function Track.sample(points, t)
	local at = t * Track.Rate + 1
	local i = math.floor(at)
	local a, b = points[i], points[i + 1]
	if not a or not b then
		return nil
	end
	return a:Lerp(b, at - i), b - a
end

-- When the recorded run first touched each target (positions relative to origin).
function Track.splits(points, targets, reached)
	local times = {}
	for i, p in points do
		for k, target in targets do
			if not times[k] and reached(p, target) then
				times[k] = (i - 1) / Track.Rate
			end
		end
	end
	return times
end

return Track
