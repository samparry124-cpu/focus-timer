-- lune run tests/city.luau [links | trials] [1/3] [-v]     (both halves if neither is named)
-- "1/3" runs the first third of the links, so that three can run side by side.
-- Every link in the open city has to be runnable, on its own and at speed.
local process = require("@lune/process")
local Vector3 = require("@lune/roblox").Vector3
local load = require("./load")
local Bot = require("./bot")
local City, Motor = load("City"), load("Motor")

local DT = 1 / 120
local verbose = table.find(process.args, "-v") ~= nil
local links, trials = table.find(process.args, "trials") == nil, table.find(process.args, "links") == nil
local part, parts = 1, 1
for _, a in process.args do
	local i, n = string.match(a, "^(%d+)/(%d+)$")
	if i then
		part, parts = tonumber(i), tonumber(n)
	end
end
local failed = 0
local function check(name, ok, detail)
	print((if ok then "PASS  " else "FAIL  ") .. name .. (if detail then "  (" .. detail .. ")" else ""))
	if not ok then
		failed += 1
	end
end

local motor = Motor.new(City.boxes, City.zips, City.killY, City.pipes)
local function run(links)
	local from = links[1].from
	local route = {}
	for _, l in links do
		for _, p in l.points do
			table.insert(route, p)
		end
	end
	motor:reset(from.pos + Vector3.new(0, 0.1, 0))
	local first = route[1].pos - from.pos
	local bot = Bot.new({ route = route, checkpoints = { { face = Vector3.new(first.X, 0, first.Z).Unit } } }, 1)
	local goal, t, hard = links[#links].to.pos, 0, 0
	local limit = 4
	for _, l in links do
		limit += 6 + l.cost
	end
	while t < limit do
		local d = goal - motor.pos
		local input = bot:input(motor)
		if not input then
			return math.abs(d.Y) < 2, t, if math.abs(d.Y) < 2 then hard else "ended on the wrong roof"
		end
		motor:step(DT, input)
		for _, e in motor.events do
			if e == "hardland" then
				hard += 1
			end
			if verbose and #links == 1 then
				print("      ", e, string.format("%.2f", t), tostring(motor.pos - from.pos))
			end
		end
		table.clear(motor.events)
		if motor.dead then
			return false, t, "died at waypoint " .. bot.i .. " " .. tostring(motor.pos - from.pos)
		end
		t += DT
	end
	return false, t, "stuck at waypoint " .. bot.i .. " " .. motor.state .. " " .. tostring(motor.pos - from.pos)
end

local function label(l)
	local a, b = l.from, l.to
	return string.format("%s %d,%d%s > %d,%d%s rise %d", l.kind, a.plot.row, a.plot.column, if a.upper then "u" else "", b.plot.row, b.plot.column, if b.upper then "u" else "", b.pos.Y - a.pos.Y)
end

if links then
	local kinds, bad, hard = {}, {}, 0
	for i, l in City.links do
		if i % parts ~= part - 1 then
			continue
		end
		local ok, t, why = run({ l })
		local k = kinds[l.kind] or { 0, 0 }
		kinds[l.kind] = k
		k[1] += 1
		k[2] += if ok then t else 0
		if not ok then
			table.insert(bad, label(l) .. ": " .. why)
		elseif why > 0 then
			hard += 1
			table.insert(bad, label(l) .. ": lands hard")
		end
	end
	for k, v in kinds do
		print("      " .. k, v[1], string.format("%.2fs each", v[2] / v[1]))
	end
	check(#City.links .. " links can all be run", #bad == 0, if #bad > 0 then #bad .. " bad\n" .. table.concat(bad, "\n", 1, math.min(#bad, 40)) else nil)
end

-- A line or a pipe carries the runner along, so nothing may stand in its way.
if links and part == 1 then
	local function open(p)
		motor.near = motor.world:near(p + Vector3.new(0, 3, 0), 10)
		return motor:clear(p, false)
	end
	local blocked, length = {}, 0
	for _, z in City.zips do
		local n = math.ceil((z.b - z.a).Magnitude / 2)
		length = math.max(length, n * 2)
		for k = 1, n - 1 do
			local p = Motor.onLine(z, k / n) - Vector3.new(0, Motor.Tuning.zipHang, 0)
			if not open(p) then
				local q = City.plotAt(p)
				table.insert(blocked, string.format("line from %d,%d at %.2f near %s", z.plot.row, z.plot.column, k / n, if q then q.row .. "," .. q.column else "?"))
				break
			end
		end
	end
	check("nothing in the way of a washing line", #blocked == 0, if #blocked > 0 then table.concat(blocked, "; ") else "longest " .. length)
	blocked, length = {}, 0
	for _, p in City.pipes do
		length = math.max(length, p.top - p.foot.Y)
		for y = p.foot.Y, p.top - 2, 1 do
			if not open(Vector3.new(p.foot.X, y, p.foot.Z) + p.n * Motor.Tuning.pipeHold) then
				table.insert(blocked, string.format("%d,%d at %d", p.plot.row, p.plot.column, y - p.foot.Y))
				break
			end
		end
	end
	check("nothing in the way of a pipe", #blocked == 0, if #blocked > 0 then table.concat(blocked, "; ") else "longest " .. length)
	local tall, highest = 0, 0
	for _, p in City.plots do
		tall += if p.tall then 1 else 0
		highest = math.max(highest, p.y)
	end
	check("plenty of skyscrapers to climb", tall >= 15, tall .. ", the highest " .. highest)
end

if trials then
	for _, trial in City.trials do
		local links = City.route(trial)
		local ok, t, why = run(links)
		check(trial.name .. " can be finished", ok and why == 0, string.format("%.1fs over %d roofs, %s; gold %d", t, #links, if ok then why .. " hard landings" else tostring(why), trial.medals.gold))
		check("  gold is fair", ok and t < trial.medals.gold and t > trial.medals.gold * 0.6, string.format("%.2f", t / trial.medals.gold))
	end
end

-- Careless players: run about at random, and never end up wedged somewhere.
if trials then
	local seed = 4242
	local function rand()
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local stuck, deaths, seen = {}, 0, {}
	for _ = 1, 24 do
		local home = City.nodes[math.floor(rand() * #City.nodes) + 1].pos
		motor:reset(home + Vector3.new(0, 0.1, 0))
		local look, turnIn, from, since = Vector3.new(0, 0, -1), 0, motor.pos, 0
		for _ = 1, 40 * 120 do
			turnIn -= DT
			if turnIn <= 0 then
				local a = rand() * 6.283
				look, turnIn = Vector3.new(math.cos(a), 0, math.sin(a)), 0.4 + rand() * 1.6
			end
			motor:step(DT, {
				look = look, move = look, sprint = rand() > 0.3, jump = true, crouch = false,
				jumpPressed = rand() < 0.01, crouchPressed = rand() < 0.002, turnPressed = false,
			})
			table.clear(motor.events)
			if motor.dead then
				deaths += 1
				motor:reset(home + Vector3.new(0, 0.1, 0))
				from, since = motor.pos, 0
			end
			if motor.pos ~= motor.pos or math.abs(motor.pos.Y) > 400 then
				table.insert(stuck, "lost")
				break
			end
			local node = City.nodeAt(motor.pos)
			if node then
				seen[node.id] = true
			end
			since += DT
			if (motor.pos - from).Magnitude > 6 then
				from, since = motor.pos, 0
			elseif since > 8 then
				table.insert(stuck, tostring(motor.pos) .. " " .. motor.state)
				break
			end
		end
	end
	local n = 0
	for _ in seen do
		n += 1
	end
	check("nobody gets wedged", #stuck == 0, if #stuck > 0 then table.concat(stuck, "; ") else string.format("16 minutes, %d places, %d falls", n, deaths))
end

-- Nowhere to get stranded: every place leads to every other.
local function reach(start, back)
	local seen, open = { [start.id] = true }, { start }
	while #open > 0 do
		local n = table.remove(open)
		for _, l in City.links do
			local a, b = l.from, l.to
			if back then
				a, b = b, a
			end
			if a == n and not seen[b.id] then
				seen[b.id] = true
				table.insert(open, b)
			end
		end
	end
	local missing = {}
	for _, n in City.nodes do
		if not seen[n.id] then
			table.insert(missing, n.plot.row .. "," .. n.plot.column .. (if n.upper then "u" else ""))
		end
	end
	return missing
end
local out, home = reach(City.nodes[1], false), reach(City.nodes[1], true)
check("every roof and room can be reached", #out == 0, table.concat(out, " "))
check("and left again", #home == 0, table.concat(home, " "))

-- Sparks: walk outwards from the middle of the floor and see what can be touched.
local lost = {}
for i, s in City.sparks do
	local n = City.nodeAt(s)
	local open, seen, got = { { 0, 0 } }, { ["0,0"] = true }, false
	while #open > 0 and not got do
		local c = table.remove(open)
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local x, z = c[1] + d[1], c[2] + d[2]
			local p = n.pos + Vector3.new(x * 2, 0, z * 2)
			motor.near = motor.world:near(p + Vector3.new(0, 3, 0), 10)
			if not seen[x .. "," .. z] and math.abs(x) < 15 and math.abs(z) < 15 and motor:clear(p, false) then
				seen[x .. "," .. z] = true
				table.insert(open, { x, z })
				got = got or (s - p - Vector3.new(0, 2.5, 0)).Magnitude < 4
			end
		end
	end
	if not got then
		table.insert(lost, i .. " in " .. n.plot.row .. "," .. n.plot.column)
	end
end
check("every spark can be walked to", #lost == 0, table.concat(lost, "; "))

local inside = 0
for _, p in City.plots do
	inside += if p.theme then 1 else 0
end
check("some buildings have an inside, not all", inside > 10 and inside < 50, inside .. " of " .. #City.plots)
check("the city is a fair size", #City.boxes > 800, #City.boxes .. " boxes, " .. #City.sparks .. " sparks, " .. #City.zips .. " washing lines, " .. #City.pipes .. " pipes")

print(if failed == 0 then "\nAll passed" else "\n" .. failed .. " failed")
process.exit(if failed == 0 then 0 else 1)
