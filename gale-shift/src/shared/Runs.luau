-- Everything that can be run against the clock, by id: the three courses and the
-- city's time trials.
local City = require(script.Parent.City)
local Levels = require(script.Parent.Levels)

local Runs = { courses = Levels, trials = City.trials, byId = {} }
for _, list in { Levels, City.trials } do
	for _, level in ipairs(list) do
		Runs.byId[level.id] = level
	end
end

return Runs
