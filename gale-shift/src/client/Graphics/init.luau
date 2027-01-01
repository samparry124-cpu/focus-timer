-- Everything you see that is not the runner. Each client builds only the course
-- it is playing, so the city can be dense without costing other players anything.
local Course = require(script.Course)
local Heli = require(script.Heli)
local Kit = require(script.Kit)
local Rain = require(script.Rain)
local Skyline = require(script.Skyline)
local Sky = require(script.Sky)
local Town = require(script.Town)
local Traffic = require(script.Traffic)

local Graphics = { tier = 3, tierNames = { "Low", "Medium", "High" }, Sky = Sky }

local STREET = -76 -- street level, relative to a course's origin

local current -- { level, root, detail, animators }
local ticket = 0
local clock = 0

-- Fine trim is its own folder, so dropping it is instant.
local function applyChunk(ctx)
	ctx.detail.Parent = if Graphics.tier >= 2 then ctx.folder else nil
	for _, light in ctx.lights do
		light.Enabled = Graphics.tier >= 2
	end
end

local function applyTier()
	local tier = Graphics.tier
	Rain.setTier(tier)
	Sky.setTier(tier)
	Heli.setTier(tier)
	if current then
		current.detail.Parent = if tier >= 2 then current.root else nil
		for _, light in current.lights do
			light.Enabled = tier >= 2
		end
		if current.town then
			for _, ctx in current.town.chunks do
				applyChunk(ctx)
			end
		end
	end
end

function Graphics.start(tier)
	Graphics.tier = tier
	Sky.start(workspace.CurrentCamera)
	Rain.start()
	Traffic.start(Random.new(7))
	Heli.start()
end

function Graphics.setTier(tier)
	Graphics.tier = tier
	applyTier()
end

local function drop(built)
	if built then
		if built.town then
			Town.close(built.town)
		end
		built.detail:Destroy()
		built.root:Destroy()
	end
end

-- Builds the city for a course, or the open city around `at`. Yields; returns false
-- if another load replaced it.
function Graphics.load(level, at)
	ticket += 1
	local mine = ticket
	level = level.city or level
	if current and current.level == level then
		if current.town then
			Town.fill(current.town, at, Town.Near * 0.6)
		end
		return true
	end
	Kit.batch = 300
	drop(current)
	current = nil

	local root = Instance.new("Folder")
	root.Name = "City"
	local ctx = {
		rng = Random.new(level.id * 131),
		base = Kit.folder("Base", root),
		detail = Kit.folder("Detail", root),
		drafts = {},
	}
	local animators = {}
	function ctx.animate(fn)
		table.insert(animators, fn)
	end
	Kit.stop = function()
		return mine ~= ticket
	end
	local town
	local ok, err = pcall(function()
		if level.plots then
			town = Town.new(ctx, root, function(chunk, gone)
				if not gone then
					applyChunk(chunk)
				end
				if #chunk.drafts == 0 then
					return
				end
				local drafts = {}
				for _, c in town.chunks do
					table.move(c.drafts, 1, #c.drafts, #drafts + 1, drafts)
				end
				Rain.setDrafts(drafts)
			end)
			Traffic.airship(ctx, level)
			return
		end
		Course.build(ctx, level)
		Skyline.build(ctx, level, level.origin.Y + STREET)
		Traffic.airship(ctx, level)
	end)
	if mine ~= ticket then
		drop({ root = root, detail = ctx.detail })
		return false
	end
	Kit.stop = nil
	if not ok then
		-- Show what was built; a missing sign is better than no game.
		warn("City build stopped early: " .. tostring(err))
	end
	local lights = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Light") then
			table.insert(lights, d)
		end
	end
	Rain.setDrafts(ctx.drafts)
	root.Parent = workspace
	current = { level = level, root = root, detail = ctx.detail, animators = animators, lights = lights, town = town }
	if town then
		-- From here on a stop would cut buildings short, and Town.close covers it.
		Town.fill(town, at, Town.Near * 0.6)
	end
	if mine ~= ticket then
		return false
	end
	applyTier()
	return true
end

function Graphics.update(dt, eye, look, vel, origin, world)
	clock += dt
	local step = math.min(dt, 0.1)
	Rain.update(clock, step, eye, vel, world)
	Sky.update(clock, step, eye, look)
	Traffic.update(clock, step, eye, origin, current ~= nil and current.town ~= nil)
	Heli.update(clock, step, eye, world, current ~= nil and current.town ~= nil)
	if current then
		for _, fn in current.animators do
			fn(clock, step, eye)
		end
		if current.town then
			for _, ctx in current.town.chunks do
				for _, fn in ctx.animators do
					fn(clock, step, eye)
				end
			end
			Town.update(current.town, eye)
		end
	end
end

return Graphics
