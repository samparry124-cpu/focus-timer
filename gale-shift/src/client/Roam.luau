-- The open city between runs: where trials start, hideouts, and the orange line that
-- shows a way to wherever the runner is headed.
local City = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("City"))
local Progress = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Progress"))

local Roam = { line = true, goal = nil }

local GUIDE = Color3.fromRGB(255, 128, 44)
local CYAN, MINT = Color3.fromRGB(38, 208, 255), Color3.fromRGB(96, 255, 206)
local MEDAL = { gold = Color3.fromRGB(255, 208, 92), silver = Color3.fromRGB(206, 212, 228), bronze = Color3.fromRGB(206, 138, 92) }
local DASHES, SPACING = 30, 5
local TOUCH = 12 -- how close counts as being at a marker; a sprint takes 11 studs to stop
local UP = Vector3.new(0, 1, 0)

local folder = Instance.new("Folder")
folder.Name = "Markers"
folder.Parent = workspace
local markers = {} -- { kind, item, pos, column, ring, label, height }
local dashes = {}
local path, pathFrom, pathTo = nil, nil, nil -- points along the way, and the nodes it joins
local along = 1 -- which leg of the path the runner is on

local function part(name, size, color, transparency)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Size, p.Color, p.Transparency = size, color, transparency
	return p
end

local function marker(kind, item, pos, text)
	local m = { kind = kind, item = item, pos = pos }
	m.ring = part("Ring", Vector3.new(0.12, 14, 14), CYAN, 0.55)
	m.ring.Shape = Enum.PartType.Cylinder
	m.ring.CFrame = CFrame.new(pos + UP * 0.1) * CFrame.Angles(0, 0, math.pi / 2)
	-- Starts above head height, so nobody runs with a light in their eyes.
	m.column = part("Column", Vector3.new(120, 1.2, 1.2), CYAN, 0.7)
	m.column.Shape = Enum.PartType.Cylinder
	m.column.CFrame = CFrame.new(pos + UP * 72) * CFrame.Angles(0, 0, math.pi / 2)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(190, 44)
	gui.StudsOffsetWorldSpace = UP * 8
	gui.MaxDistance = 260
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 16
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.Parent = gui
	gui.Adornee = m.ring
	gui.Parent = m.ring
	m.label, m.name = label, text
	m.ring.Parent, m.column.Parent = folder, folder
	table.insert(markers, m)
end

function Roam.start()
	for _, trial in City.trials do
		marker("trial", trial, trial.origin, trial.name)
	end
	for _, hideout in City.hideouts do
		marker("hideout", hideout, hideout.pos, hideout.name)
	end
	for i = 1, DASHES do
		dashes[i] = part("Dash", Vector3.new(0.5, 0.08, 2.4), GUIDE, 0.25)
		dashes[i].Parent = folder
	end
	Roam.show(false)
end

-- Colours the markers by what the player has done.
function Roam.set(profile)
	for _, m in markers do
		local color, text = CYAN, m.name
		if m.kind == "trial" then
			local best = profile and profile.bests[tostring(m.item.id)]
			local medal = best and Progress.medal(m.item, best)
			color = if medal then MEDAL[medal] else CYAN
			text = m.name .. "\n" .. (if best then string.format("%.2fs", best) .. (if medal then "  " .. medal else "") else "time trial")
		else
			color = MINT
			text = m.name .. "\nhideout" .. (if profile and profile.hideouts[tostring(m.item.id)] then "" else ", not found yet")
		end
		m.ring.Color, m.column.Color, m.label.TextColor3, m.label.Text = color, color, color, text
	end
end

-- The line stays while a trial runs; the markers do not.
function Roam.show(inCity, trial)
	folder.Parent = if inCity then workspace else nil
	for _, m in markers do
		m.ring.Parent = if trial then nil else folder
		m.column.Parent = if trial then nil else folder
	end
	path, pathFrom = nil, nil
end

-- The marker the runner is standing at.
function Roam.at(feet)
	for _, m in markers do
		local d = feet - m.pos
		if math.abs(d.Y) < 4 and Vector3.new(d.X, 0, d.Z).Magnitude < TOUCH then
			return m.kind, m.item
		end
	end
	return nil
end

-- The nearest trial without a time yet, or the nearest still short of gold.
function Roam.suggest(feet, profile)
	local best, score = nil, math.huge
	for _, trial in City.trials do
		local time = profile and profile.bests[tostring(trial.id)]
		local medal = time and Progress.medal(trial, time)
		if medal ~= "gold" then
			local s = (trial.origin - feet).Magnitude + (if time then 2000 else 0)
			if s < score then
				best, score = trial, s
			end
		end
	end
	return best
end

-- Turns links into points the line can be laid along.
function Roam.trace(links)
	local points = { links[1].from.pos }
	for _, l in links do
		local last
		for _, p in l.points do
			if p.act == "rise" then
				table.insert(points, Vector3.new(p.pos.X, l.from.pos.Y, p.pos.Z))
				table.insert(points, p.pos)
			elseif last and last.act == "jump" then
				local a, b = last.pos, p.pos
				if l.kind == "updraft" then
					local mid = a:Lerp(b, 0.45)
					table.insert(points, Vector3.new(mid.X, a.Y, mid.Z))
					table.insert(points, Vector3.new(mid.X, b.Y + 3, mid.Z))
				else
					for k = 1, 3 do
						local s = k / 4
						table.insert(points, a:Lerp(b, s) + UP * (if l.kind == "cable" then 4 * (1 - s) else 20 * s * (1 - s)))
					end
				end
				table.insert(points, b)
			else
				table.insert(points, p.pos)
			end
			last = p
		end
	end
	return points
end

-- `to` is the node to head for, or nil for no line. `grounded` says the runner stands
-- somewhere, which is when a new way is worked out.
function Roam.update(feet, grounded, to)
	if not Roam.line or not to then
		path = nil
	elseif grounded or not path then
		local from = City.nodeAt(feet)
		if from and (from ~= pathFrom or to ~= pathTo) then
			pathFrom, pathTo, along = from, to, 1
			local links = if from == to then nil else City.path(from, to)
			path = links and #links > 0 and Roam.trace(links) or nil
		end
	end
	if not path then
		for _, d in dashes do
			d.Transparency = 1
		end
		return
	end
	-- Closest place on the next few legs, never going backwards.
	local best, leg, start = math.huge, along, path[along]
	for i = along, math.min(along + 8, #path - 1) do
		local a, b = path[i], path[i + 1]
		local ab = b - a
		local s = math.clamp((feet - a):Dot(ab) / math.max(ab:Dot(ab), 1e-3), 0, 1)
		local p = a + ab * s
		if (feet - p).Magnitude < best then
			best, leg, start = (feet - p).Magnitude, i, p
		end
	end
	along = leg
	local used, skip = 0, 5
	local a = start
	for i = leg + 1, #path do
		local b = path[i]
		local len = (b - a).Magnitude
		while len > 0.1 and skip <= len and used < DASHES do
			used += 1
			local p = a:Lerp(b, skip / len) + UP * 0.25
			local way = b - a
			-- Straight up has no heading of its own.
			local aim = if math.abs(way.Unit.Y) > 0.98 then p + Vector3.new(0.05, way.Unit.Y, 0) else p + way
			dashes[used].CFrame = CFrame.lookAt(p, aim)
			dashes[used].Transparency = 0.2 + 0.7 * used / DASHES
			skip += SPACING
		end
		skip -= len
		a = b
		if used == DASHES then
			break
		end
	end
	for i = used + 1, DASHES do
		dashes[i].Transparency = 1
	end
end

return Roam
