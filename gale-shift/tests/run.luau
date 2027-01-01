-- lune run tests/run.luau [-v]
local process = require("@lune/process")
local Vector3 = require("@lune/roblox").Vector3
local load = require("./load")
local Bot = require("./bot")
local Motor, Levels = load("Motor"), load("Levels")

local DT = 1 / 120
local verbose = table.find(process.args, "-v") ~= nil
local failed = 0
local function check(name, ok, detail)
	print((if ok then "PASS  " else "FAIL  ") .. name .. (if detail then "  (" .. detail .. ")" else ""))
	if not ok then
		failed += 1
	end
end

-- Runs one course from checkpoint `from` with the scripted bot.
local paths = {}
local function runBot(level, from, noSprint)
	local m = Motor.new(level.boxes, level.zips, level.killY)
	local start = level.checkpoints[from]
	m:reset(start.pos + Vector3.new(0, 0.1, 0))
	local bot = Bot.new(level, from, noSprint)
	local t, reached, lines = 0, { [from] = true }, {}
	local resume = { [1] = 1 }
	while t < 120 do
		local input = bot:input(m, if verbose
			then function(i, wp)
				table.insert(lines, string.format("   wp %d %-8s t=%.2f v=%.1f %s", i, wp.act or "-", t, m:speed(), tostring(m.pos - level.origin)))
			end
			else nil)
		if not input then
			return false, t, "ran out of route at " .. tostring(m.pos - level.origin), resume
		end
		m:step(DT, input)
		t += DT
		if from == 1 and not noSprint then
			paths[level.id] = paths[level.id] or {}
			table.insert(paths[level.id], m.pos - level.origin)
		end
		if verbose then
			for _, e in m.events do
				table.insert(lines, string.format("      %-9s t=%.2f v=%.1f %s", e, t, m:speed(), tostring(m.pos - level.origin)))
			end
		end
		m.events = {}
		for c, cp in level.checkpoints do
			if not reached[c] and Levels.reached(m.pos, cp.pos) then
				reached[c] = true
				resume[c] = bot.i
			end
		end
		if m.dead then
			return false, t, "died heading for waypoint " .. bot.i .. " at " .. tostring(m.pos - level.origin), resume, lines
		end
		if Levels.reached(m.pos, level.goal) then
			for c = from, #level.checkpoints do
				if not reached[c] then
					return false, t, "missed checkpoint " .. c, resume, lines
				end
			end
			return true, t, nil, resume, lines
		end
	end
	return false, t, "timed out at waypoint " .. bot.i .. " " .. m.state .. " " .. tostring(m.pos - level.origin), resume, lines
end

for _, level in ipairs(Levels) do
	local ok, t, why, resume, lines = runBot(level, 1)
	check(level.name .. " can be finished", ok, if ok then string.format("%.2fs", t) else why)
	if verbose or not ok then
		print(table.concat(lines or {}, "\n"))
	end
	if ok then
		check("  gold is reachable, and is not a walk", t <= level.medals.gold and t > level.medals.gold * 0.7)
		level.resume = resume
		local walked, slow = runBot(level, 1, true)
		check("  sprint is needed or clearly faster", not walked or slow > t + 1, if walked then string.format("%.2fs without", slow) else "impossible without")
		for c = 2, #level.checkpoints do
			local ok2, t2, why2, _, l2 = runBot(level, c)
			check("  from checkpoint " .. c, ok2, if ok2 then string.format("%.2fs", t2) else why2)
			if verbose and not ok2 then
				print(table.concat(l2 or {}, "\n"))
			end
		end
	end
end

-- Progress rules -------------------------------------------------------------
local Flow, Track, Progress = load("Flow"), load("Track"), load("Progress")
local World = load("World")

for _, level in ipairs(Levels) do
	local world, lost = World.new(level.boxes), {}
	for i, s in level.sparks do
		-- On the line, or standing height above a roof that nothing else covers.
		local onLine = false
		for _, p in paths[level.id] do
			if Levels.touches(p + level.origin, s) then
				onLine = true
				break
			end
		end
		local hit, inside = World.ray(world:near(s, 8), s, Vector3.new(0, -1, 0), 6)
		if inside or not (onLine or hit) then
			table.insert(lost, i)
		end
	end
	check(level.name .. " has five sparks within reach", #level.sparks == 5 and #lost == 0, table.concat(lost, ","))
end

local flow = Flow.new()
for _ = 1, 3 do
	for _, e in { "wallrun", "walljump", "slide" } do
		flow:event(e)
	end
end
check("chained moves multiply", flow:multiplier() == 2.5 and flow.chain == 9)
local before = flow.chain
flow:event("slide")
check("repeating a move does not grow the chain", flow.chain == before)
flow:update(Flow.Window + 0.1, "Ground")
check("a pause ends the chain but keeps the score", flow.chain == 0 and flow.score > 300)
flow:event("vault")
flow:update(10, "WallRun")
check("a long wall-run holds the chain", flow.chain == 1)
flow:event("hardland")
check("a bad landing ends it", flow.chain == 0)

local path = {}
for i = 1, #paths[1], 12 do
	table.insert(path, paths[1][i])
end
local text = Track.encode(path)
local back = Track.decode(text)
local worst = 0
for i, p in path do
	worst = math.max(worst, (p - back[i]).Magnitude)
end
check("a recorded run survives saving", #back == #path and worst < 0.1, #text .. " characters")
local at = Track.sample(back, 5)
check("a ghost is where the runner was", (at - paths[1][601]).Magnitude < 1)
check("a ghost ends with its run", Track.sample(back, 500) == nil)
check("junk recordings are refused", not Track.decode("1,2,x") and not Track.decode("") and not Track.decode(5) and not Track.decode(string.rep("1,", 20000)))
local targets = {}
for i, cp in Levels[1].checkpoints do
	targets[i] = cp.pos - Levels[1].origin
end
local splits = Track.splits(back, targets, Levels.reached)
local ordered = #splits == #targets
for i = 2, #splits do
	ordered = ordered and splits[i] > splits[i - 1]
end
check("splits come from the recording", ordered)

local function report(over)
	local r = { time = 15, flow = 500, chain = 6, counts = { wallrun = 2 }, sparks = {} }
	for k, v in over or {} do
		r[k] = v
	end
	return r
end
local pr = Progress.new()
Progress.finish(pr, Levels[1], report({ sparks = { 1, 2 } }), 100)
check("a first run ranks a new player up", Progress.rank(pr.xp) >= 2, pr.xp .. " xp")
local had = pr.xp
Progress.finish(pr, Levels[1], report({ sparks = { 1, 2 }, time = 30 }), 100)
check("sparks and the daily streak pay once", pr.streak.count == 1 and Progress.sparkCount(pr) == 2 and pr.xp - had < had)
check("a slower run keeps the best time", pr.bests["1"] == 15)
Progress.finish(pr, Levels[1], report(), 101)
Progress.finish(pr, Levels[1], report(), 102)
check("days in a row add up", pr.streak.count == 3)
Progress.finish(pr, Levels[1], report(), 104)
check("a missed day does not wipe the streak", pr.streak.count == 3)
local distinct = true
for day = 1, 400 do
	local j = Progress.jobsFor(day)
	distinct = distinct and j[1] ~= j[2] and j[2] ~= j[3] and j[1] ~= j[3]
end
check("three different jobs every day", distinct)
local busy = Progress.new()
local big = {}
for move in Flow.Moves do
	big[move] = 50
end
Progress.finish(busy, Levels[1], report({ counts = big, flow = 5000, chain = 30 }), 7)
Progress.finish(busy, Levels[1], report({ counts = big }), 7)
Progress.finish(busy, Levels[1], report({ counts = big }), 7)
check("finishing all jobs pays the bonus once", busy.jobs.paid.all == true)
local fixed = Progress.repair({ xp = "lots", runs = 4, streak = {}, jobs = { have = 3 } })
check("damaged saves are repaired", fixed.xp == 0 and fixed.runs == 4 and fixed.streak.count == 0 and type(fixed.jobs.have) == "table")

-- Movement rules -----------------------------------------------------------
local CFrame = require("@lune/roblox").CFrame
local function box(x, y, z, sx, sy, sz)
	return { kind = "slab", cf = CFrame.new(x, y, z), size = Vector3.new(sx, sy, sz), solid = true }
end
local N = Vector3.new(0, 0, -1)
local floor = box(0, -5, -500, 200, 10, 1200)
-- script(t, motor) returns overrides for the input at time t
local function sim(boxes, seconds, script, pos)
	local m = Motor.new(boxes, {}, -200)
	m:reset(pos or Vector3.new(0, 0.1, 0))
	local seen = {}
	for k = 0, math.floor(seconds / DT) do
		local input = { look = N, move = N }
		for key, v in (script and script(k * DT, m) or {}) do
			input[key] = v
		end
		m:step(DT, input)
		for _, e in m.events do
			seen[e] = true
		end
		m.events = {}
	end
	return m, seen
end
local function once(t, at)
	return t >= at and t < at + DT
end

local T = Motor.Tuning
local function sprint()
	return { sprint = true }
end
local m = sim({ floor }, 4)
check("running tops out at run speed and costs nothing", math.abs(m:speed() - T.runSpeed) < 0.01 and m.stamina == 1)
m = sim({ floor }, 3, sprint)
check("sprinting tops out at max speed and drains the bar", math.abs(m:speed() - T.maxSpeed) < 0.01 and m.stamina < 0.5)
local exhausted
m, exhausted = sim({ floor }, 6.2, sprint)
check("an empty bar ends the sprint", exhausted.exhausted and m.exhausted and m:speed() < T.maxSpeed - 5)
m = sim({ floor }, 12, function(t) return { sprint = t < 6 } end)
check("the bar refills", m.stamina == 1 and not m.exhausted)
m = sim({ floor }, 2, function() return { sprint = true, move = Vector3.new(0, 0, 0) } end)
check("standing still with sprint held costs nothing", m.stamina == 1)
m = sim({ floor }, 5, function(t) return if t > 3 then { move = Vector3.new(0, 0, 0) } else {} end)
check("letting go stops the runner", m:speed() == 0 and m.state == "Ground")

local apex = 0
sim({ floor }, 2, function(t, mm)
	apex = math.max(apex, mm.pos.Y)
	return { move = Vector3.new(0, 0, 0), jumpPressed = once(t, 0.5), jump = t >= 0.5 }
end)
check("jump height", apex > 6.5 and apex < 7.5, string.format("%.2f", apex))

local wall = box(0, 20, -60, 200, 60, 4)
m = sim({ floor, wall }, 6)
check("a tall wall is never passed through", m.pos.Z > -58)

m = sim({ floor, box(0, 8, -80, 200, 10, 4) }, 5)
check("a low pipe blocks a standing runner", m.pos.Z > -79)
m = sim({ floor, box(0, 8, -80, 200, 10, 4) }, 5, function(_, mm)
	return { crouch = mm.pos.Z < -70 and mm.pos.Z > -79 }
end)
check("sliding gets under it, and stands up only after", m.pos.Z < -90 and not m.low)

local _, seen = sim({ floor, box(0, 1.5, -40, 200, 3, 1) }, 3)
check("a low rail is vaulted", seen.vault)

local drop = { box(0, 25, 0, 40, 10, 40), floor }
local top = Vector3.new(0, 30.1, 0)
_, seen = sim(drop, 3, nil, top)
check("a long drop without a roll hurts", seen.hardland and not seen.roll)
_, seen = sim(drop, 3, function(_, mm)
	local p = mm.state == "Air" and mm.pos.Y < 10 and mm.pos.Y > 5
	return { crouchPressed = p, crouch = p }
end, top)
check("a roll saves it", seen.roll and not seen.hardland)

-- Random input must never break the simulation or push the runner into geometry.
local bad
for seed = 1, 60 do
	local rng = seed * 7919
	local function rand()
		rng = (rng * 1103515245 + 12345) % 2147483648
		return rng / 2147483648
	end
	local level = Levels[(seed % 3) + 1]
	local mm = Motor.new(level.boxes, level.zips, level.killY)
	mm:reset(level.checkpoints[(seed % #level.checkpoints) + 1].pos)
	local yaw, move = 0, N
	for k = 1, 1800 do
		if k % 20 == 1 then
			yaw += (rand() - 0.5) * 2.5
			move = if rand() < 0.85 then Vector3.new(math.sin(yaw), 0, -math.cos(yaw)) else Vector3.new(0, 0, 0)
		end
		mm:step(DT, {
			look = Vector3.new(math.sin(yaw), 0, -math.cos(yaw)),
			move = move,
			sprint = k % 300 < 200,
			jump = rand() < 0.7,
			jumpPressed = rand() < 0.03,
			crouch = k % 200 < 50,
			crouchPressed = k % 200 == 0,
			turnPressed = rand() < 0.01,
		})
		mm.events = {}
		if mm.pos ~= mm.pos or mm.vel.Magnitude > 200 then
			bad = "seed " .. seed .. " exploded"
		end
		if mm.state ~= "Mantle" and mm.state ~= "Zip" then
			for _, b in mm.world:near(mm.pos + Vector3.new(0, 2, 0), 0) do
				bad = "seed " .. seed .. " inside geometry in " .. mm.state .. " at " .. tostring(mm.pos - level.origin)
			end
		end
		if mm.dead then
			break
		end
	end
end
check("random play never clips or explodes", bad == nil, bad)

-- Washing lines and pipes, on a bare wall with a line strung off to one side.
do
	local CFrame = require("@lune/roblox").CFrame
	local north, south = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)
	local wall = { kind = "tower", cf = CFrame.new(0, 20, -10), size = Vector3.new(40, 40, 10), solid = true }
	local floor = { kind = "tower", cf = CFrame.new(0, -1, 20), size = Vector3.new(200, 2, 60), solid = true }
	local line = { a = Vector3.new(60, 9, 0), b = Vector3.new(60, 49, -80), sag = 3 }
	local function go(at, look, seconds, keys, state)
		local m = Motor.new({ wall, floor }, { line }, -50, { { foot = Vector3.new(0, 1, -4.3), top = 40, n = south } })
		m:reset(at)
		m.seen = {}
		local held = false
		for i = 1, seconds / DT do
			local k = keys(i * DT, m)
			m:step(DT, {
				look = k.look or look, move = k.move or look, sprint = false, jump = k.jump == true, crouch = k.crouch == true,
				jumpPressed = k.jump == true and not held, crouchPressed = false, turnPressed = false,
			})
			held = k.jump == true
			m.seen[m.state] = true
			m.highest = math.max(m.highest or 0, m.pos.Y)
			if state and m.state == state then
				return m, i * DT
			end
		end
		return m
	end
	local hop = function(t)
		return { jump = t > 0.05 and t < 0.3 }
	end
	local function onTop(_, m)
		return { move = if m.pos.Y > 38 then Vector3.new() else nil }
	end
	local up = go(Vector3.new(60, 0.1, 3), north, 4, hop)
	check("a washing line carries you up it", up.seen.Zip and up.highest > 40, string.format("to %.1f", up.highest))
	local down = go(Vector3.new(60, 42, -77), south, 2.6, function()
		return {}
	end)
	check("and back down", down.seen.Zip and math.abs(down.pos.Y) < 1, tostring(down.pos))

	local foot = Vector3.new(0, 0.1, -1)
	local top = go(foot, north, 4, onTop)
	check("walking into a pipe climbs it to the roof", top.seen.Pipe and top.pos.Y > 39, tostring(top.pos))
	local _, slow = go(foot, north, 4, function()
		return {}
	end, "Mantle")
	local _, fast = go(foot, north, 4, function(t)
		return { jump = t % 0.3 < DT }
	end, "Mantle")
	check("pulling with jump is quicker", slow and fast and fast < slow - 0.2, string.format("%.2f against %.2f", fast or 0, slow or 0))
	local hang = go(foot, north, 2, function(t)
		return { move = if t > 0.8 then Vector3.new() else nil }
	end)
	check("letting go of the keys holds on", hang.state == "Pipe" and hang.vel.Magnitude == 0)
	local slid = go(foot, north, 2, function(t)
		return { crouch = t > 0.8, move = if t > 0.8 then Vector3.new() else nil }
	end)
	check("slide drops to the bottom without a hard landing", slid.state == "Ground" and slid.pos.Y < 0.5 and slid.stun == 0)
	local away = go(foot, north, 1.5, function(t)
		return { look = if t > 0.8 then south else nil, move = if t > 0.8 then south else nil, jump = t > 0.9 and t < 0.92 }
	end)
	check("turn round and jump leaps off it", away.pos.Z > 6, tostring(away.pos))
end

print(if failed == 0 then "\nAll passed" else "\n" .. failed .. " failed")
process.exit(if failed == 0 then 0 else 1)
