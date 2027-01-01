-- Ranks, daily jobs, streaks and outfits. Pure rules: the server applies them to a
-- saved profile, the client uses the same tables to draw the menu.
-- Nothing here changes how the runner moves. Outfits are looks only.
local Progress = {}

local DAY = 86400

-- Every run pays something, so there is always progress to see.
Progress.Pay = { hideout = 60, finish = 50, best = 30, spark = 40, job = 80, allJobs = 100, race = 40, racePerRival = 15, friend = 15 }
Progress.MedalPay = { gold = 60, silver = 40, bronze = 20 }

local function rgb(r, g, b)
	return { r, g, b }
end

-- needs: rank, or one of the two special goals
Progress.Outfits = {
	{ id = "signal", name = "Signal", rank = 1, jacket = rgb(38, 42, 60), accent = rgb(38, 208, 255) },
	{ id = "ember", name = "Ember", rank = 2, jacket = rgb(66, 34, 30), accent = rgb(255, 120, 60) },
	{ id = "moss", name = "Moss", rank = 3, jacket = rgb(34, 54, 46), accent = rgb(120, 255, 130) },
	{ id = "orchid", name = "Orchid", rank = 5, jacket = rgb(58, 34, 66), accent = rgb(232, 96, 255) },
	{ id = "chalk", name = "Chalk", rank = 7, jacket = rgb(196, 200, 212), accent = rgb(255, 64, 96) },
	{ id = "abyss", name = "Abyss", rank = 9, jacket = rgb(14, 26, 48), accent = rgb(60, 110, 255) },
	{ id = "saffron", name = "Saffron", rank = 12, jacket = rgb(92, 64, 24), accent = rgb(255, 206, 84) },
	{ id = "rosewater", name = "Rosewater", rank = 15, jacket = rgb(150, 92, 112), accent = rgb(255, 196, 220) },
	{ id = "nightglass", name = "Nightglass", rank = 20, jacket = rgb(10, 10, 16), accent = rgb(200, 255, 250) },
	{ id = "tinmoth", name = "Tin Moth", sparks = 15, jacket = rgb(112, 116, 128), accent = rgb(190, 120, 255) },
	{ id = "stormchaser", name = "Stormchaser", streak = 7, jacket = rgb(44, 52, 88), accent = rgb(255, 255, 255) },
	{ id = "cartographer", name = "Cartographer", trials = 8, jacket = rgb(30, 60, 62), accent = rgb(255, 232, 150) },
}

Progress.Jobs = {
	{ id = "runs", text = "Finish %d runs", goal = 3 },
	{ id = "wallrun", text = "Wall-run %d times", goal = 12 },
	{ id = "walljump", text = "Leap off %d walls", goal = 8 },
	{ id = "vault", text = "Vault %d times", goal = 10 },
	{ id = "slide", text = "Slide %d times", goal = 10 },
	{ id = "roll", text = "Roll out of %d long drops", goal = 3 },
	{ id = "zip", text = "Ride %d washing lines", goal = 4 },
	{ id = "medals", text = "Earn %d medals", goal = 2 },
	{ id = "trials", text = "Finish %d time trials in the city", goal = 3 },
	{ id = "flow", text = "Score %d flow in one run", goal = 900, single = true },
	{ id = "chain", text = "Chain %d different moves", goal = 8, single = true },
}

function Progress.new()
	return { xp = 0, runs = 0, bests = {}, flow = {}, sparks = {}, hideouts = { ["1"] = true }, outfit = "signal", stormchaser = false, streak = { day = 0, count = 0 }, jobs = { day = 0, have = {}, paid = {} } }
end

-- Saved data may be old or damaged; keep what fits and fill in the rest.
function Progress.repair(saved)
	local p = Progress.new()
	if type(saved) ~= "table" then
		return p
	end
	for key, default in p do
		if type(saved[key]) == type(default) then
			p[key] = saved[key]
		end
	end
	p.streak = { day = tonumber(p.streak.day) or 0, count = tonumber(p.streak.count) or 0 }
	p.jobs = {
		day = tonumber(p.jobs.day) or 0,
		have = if type(p.jobs.have) == "table" then p.jobs.have else {},
		paid = if type(p.jobs.paid) == "table" then p.jobs.paid else {},
	}
	return p
end

function Progress.day(unixTime)
	return math.floor(unixTime / DAY)
end

-- Rank, XP into it, and XP it takes to reach the next.
function Progress.rank(xp)
	local rank, need = 1, 120
	while xp >= need do
		xp -= need
		rank += 1
		need = 120 + (rank - 1) * 30
	end
	return rank, xp, need
end

function Progress.medal(level, t)
	local m = level.medals
	return if t <= m.gold then "gold" elseif t <= m.silver then "silver" elseif t <= m.bronze then "bronze" else nil
end

function Progress.sparkCount(profile)
	local n = 0
	for _, found in profile.sparks do
		for _ in found do
			n += 1
		end
	end
	return n
end

-- The city's time trials have ids from 11 to 18.
function Progress.trialCount(profile)
	local n = 0
	for id = 11, 18 do
		n += if profile.bests[tostring(id)] then 1 else 0
	end
	return n
end

-- Something found in the open city: a spark or a hideout, by number. Kept at once.
-- Returns the XP it paid, or nil if it was already known.
function Progress.found(profile, kind, i)
	local set, key = profile.hideouts, tostring(i)
	if kind == "spark" then
		profile.sparks["10"] = profile.sparks["10"] or {}
		set = profile.sparks["10"]
	end
	if set[key] then
		return nil
	end
	set[key] = true
	profile.xp += Progress.Pay[kind]
	return Progress.Pay[kind]
end

-- Three jobs, the same for everyone on a given day.
function Progress.jobsFor(day)
	local pool, picked, seed = table.clone(Progress.Jobs), {}, day * 7919 + 17
	for _ = 1, 3 do
		seed = (seed * 1103515245 + 12345) % 2147483648
		table.insert(picked, table.remove(pool, math.floor(seed / 65536) % #pool + 1))
	end
	return picked
end

function Progress.unlocked(profile, outfit)
	if outfit.sparks then
		return Progress.sparkCount(profile) >= outfit.sparks
	elseif outfit.trials then
		return Progress.trialCount(profile) >= outfit.trials
	elseif outfit.streak then
		return profile.streak.count >= outfit.streak or profile.stormchaser == true
	end
	return Progress.rank(profile.xp) >= outfit.rank
end

function Progress.outfit(id)
	for _, o in Progress.Outfits do
		if o.id == id then
			return o
		end
	end
	return Progress.Outfits[1]
end

local function newDay(profile, day)
	if profile.jobs.day ~= day then
		profile.jobs = { day = day, have = {}, paid = {} }
	end
end
Progress.newDay = newDay

-- Applies a finished run. report = { time, flow, chain, counts, sparks, place, rivals, friend }
-- Returns what was earned as a list of { text, xp }.
function Progress.finish(profile, level, report, day)
	local key, earned = tostring(level.id), {}
	local function pay(text, xp)
		profile.xp += xp
		table.insert(earned, { text, xp })
	end
	newDay(profile, day)
	profile.runs += 1
	pay("Finished", Progress.Pay.finish)

	local medal = Progress.medal(level, report.time)
	if medal then
		pay(medal:sub(1, 1):upper() .. medal:sub(2) .. " medal", Progress.MedalPay[medal])
	end
	local previous = profile.bests[key]
	if not previous or report.time < previous then
		profile.bests[key] = report.time
		if previous then
			pay("New best time", Progress.Pay.best)
		end
	end
	if report.flow >= 100 then
		pay("Flow", math.min(math.floor(report.flow / 25), 100))
	end
	profile.flow[key] = math.max(profile.flow[key] or 0, report.flow)

	local found, fresh = profile.sparks[key] or {}, 0
	profile.sparks[key] = found
	for _, i in report.sparks do
		if not found[tostring(i)] then
			found[tostring(i)] = true
			fresh += 1
		end
	end
	if fresh > 0 then
		pay(if fresh == 1 then "Spark found" else fresh .. " sparks found", fresh * Progress.Pay.spark)
	end
	if report.place and report.rivals > 0 then
		pay("Race, place " .. report.place, Progress.Pay.race + Progress.Pay.racePerRival * (report.rivals + 1 - report.place))
	end

	if report.friend then
		pay("Running with a friend", Progress.Pay.friend)
	end

	-- Days in a row. Missing days takes some off; it never wipes the count.
	local gap = day - profile.streak.day
	if gap > 0 then
		local kept = if profile.streak.day == 0 then 0 else math.max(profile.streak.count - (gap - 1), 0)
		profile.streak = { day = day, count = kept + 1 }
		if profile.streak.count >= 7 then
			profile.stormchaser = true
		end
		pay("Day " .. profile.streak.count, 20 * math.min(profile.streak.count, 7))
	end

	local have, paid, done = profile.jobs.have, profile.jobs.paid, 0
	local amounts = { runs = 1, trials = if level.city then 1 else 0, medals = if medal then 1 else 0, flow = report.flow, chain = report.chain }
	for _, job in Progress.jobsFor(day) do
		local amount = amounts[job.id] or report.counts[job.id] or 0
		have[job.id] = math.min(if job.single then math.max(have[job.id] or 0, amount) else (have[job.id] or 0) + amount, job.goal)
		if have[job.id] >= job.goal then
			done += 1
			if not paid[job.id] then
				paid[job.id] = true
				pay("Job: " .. string.format(job.text, job.goal), Progress.Pay.job)
			end
		end
	end
	if done == 3 and not paid.all then
		paid.all = true
		pay("All of today's jobs", Progress.Pay.allJobs)
	end
	return earned, medal, previous
end

return Progress
