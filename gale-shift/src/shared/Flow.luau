-- Style scoring. Different moves in quick succession build a chain, and the chain
-- multiplies what each move is worth. Pure rules, no Roblox services.
local Flow = {}
Flow.__index = Flow

Flow.Moves = {
	walljump = { 60, "Wall leap" },
	roll = { 50, "Clean roll" },
	wallrun = { 40, "Wall run" },
	vault = { 30, "Vault" },
	zip = { 30, "Line ride" },
	pipe = { 25, "Pipe climb" },
	slide = { 20, "Slide" },
	mantle = { 20, "Ledge grab" },
	updraft = { 20, "Updraft" },
	climb = { 15, "Climb" },
}
Flow.Window = 2.6 -- seconds to reach the next move
Flow.MaxMultiplier = 4
Flow.MostPerSecond = 400 -- more than any real run; the server uses it as a limit

function Flow.new()
	return setmetatable({ score = 0, chain = 0, best = 0, left = 0, last = nil, counts = {} }, Flow)
end

function Flow:multiplier()
	return math.min(1 + math.floor(self.chain / 3) * 0.5, Flow.MaxMultiplier)
end

-- Returns points and a label when the event is a scoring move.
function Flow:event(name)
	if name == "hardland" or name == "dead" then
		self.chain, self.left, self.last = 0, 0, nil
		return nil
	end
	local move = Flow.Moves[name]
	if not move then
		return nil
	end
	self.counts[name] = (self.counts[name] or 0) + 1
	self.left = Flow.Window
	-- Repeating one move is worth half and does not grow the chain.
	local fresh = name ~= self.last
	self.last = name
	if fresh then
		self.chain += 1
		self.best = math.max(self.best, self.chain)
	end
	local points = math.floor(move[1] * self:multiplier() * (if fresh then 1 else 0.5))
	self.score += points
	return points, move[2], fresh
end

-- Long wall-runs, climbs and line rides hold the chain open.
function Flow:update(dt, state)
	if self.chain > 0 and state ~= "WallRun" and state ~= "Zip" and state ~= "Pipe" then
		self.left -= dt
		if self.left <= 0 then
			self.chain, self.left, self.last = 0, 0, nil
		end
	end
end

return Flow
