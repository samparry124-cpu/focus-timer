-- lune run tests/run.luau [-v]
local process = require("@lune/process")
local Vector3 = require("@lune/roblox").Vector3
local load = require("./load")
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
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

-- Runs one course from checkpoint `from` with the scripted bot.
local function runBot(level, from, noSprint)
	local m = Motor.new(level.boxes, level.zips, level.killY)
	local start = level.checkpoints[from]
	m:reset(start.pos + Vector3.new(0, 0.1, 0))
	-- A checkpoint start skips the waypoints that lie before it.
	local i = 1
	if from > 1 then
		i = level.resume[from]
	end
	local look, hold, holdKey, turned = start.face, 0, nil, 0
	local t, reached, lines = 0, { [from] = true }, {}
	local resume = { [1] = 1 }
	while t < 120 do
		local wp = level.route[i]
		if not wp then
			return false, t, "ran out of route at " .. tostring(m.pos - level.origin), resume
		end
		local input = { jumpPressed = false, crouchPressed = false, turnPressed = false }
		local to = flat(wp.pos - m.pos)
		if turned > 0 then
			turned -= DT
			if turned <= 0 then
				input.jumpPressed, hold, holdKey = true, 0.4, "jump"
				i += 1
			end
		else
			if to.Magnitude > 0.5 then
				look = to.Unit
			end
			local near = to.Magnitude < (if wp.act == "turnjump" then 4 else 1.2)
			if wp.act == "roll" then
				-- Timed by the fall, as a player would.
				near = m.state == "Air" and m.vel.Y < -52
			end
			if near and (not wp.wait or m.state == wp.wait) then
				if verbose and wp.act ~= "turnjump" then
					table.insert(lines, string.format("   wp %d %-8s t=%.2f v=%.1f %s", i, wp.act or "-", t, m:speed(), tostring(m.pos - level.origin)))
				end
				if wp.act == "turnjump" then
					-- Keep climbing for a moment, then turn and leap.
					if m.vel.Y < 12 then
						input.turnPressed, turned = true, 0.2
						look = flat(level.route[i + 1].pos - m.pos).Unit
					end
				else
					if wp.act == "jump" then
						input.jumpPressed, hold, holdKey = true, 0.4, "jump"
					elseif wp.act == "slide" or wp.act == "roll" then
						input.crouchPressed, hold, holdKey = true, wp.hold, "crouch"
					end
					i += 1
				end
			end
		end
		hold = math.max(hold - DT, 0)
		input.look, input.move, input.sprint = look, look, not noSprint
		input.jump = holdKey == "jump" and hold > 0
		input.crouch = holdKey == "crouch" and hold > 0
		m:step(DT, input)
		t += DT
		if verbose then
			for _, e in m.events do
				table.insert(lines, string.format("      %-9s t=%.2f v=%.1f %s", e, t, m:speed(), tostring(m.pos - level.origin)))
			end
		end
		m.events = {}
		for c, cp in level.checkpoints do
			if not reached[c] and Levels.reached(m.pos, cp.pos) then
				reached[c] = true
				resume[c] = i
			end
		end
		if m.dead then
			return false, t, "died heading for waypoint " .. i .. " at " .. tostring(m.pos - level.origin), resume, lines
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
	return false, t, "timed out at waypoint " .. i .. " " .. m.state .. " " .. tostring(m.pos - level.origin), resume, lines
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

print(if failed == 0 then "\nAll passed" else "\n" .. failed .. " failed")
process.exit(if failed == 0 then 0 else 1)
