-- Races between the players in a server. One at a time: it opens, runners join,
-- everyone starts together. Nobody is pulled in without choosing to join.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Levels = require(ReplicatedStorage.Shared.Levels)

local Races = {}
local JOIN, GRID, LIMIT, EVERY = 15, 8, 150, 240

local remote
local race -- { level, racers = { [player] = true }, startAt, rivals, finished }
local lastLevel, lastRace = 0, os.clock()

local function tell(...)
	for player in race.racers do
		remote:FireClient(player, ...)
	end
end

local function count()
	local n = 0
	for _ in race.racers do
		n += 1
	end
	return n
end

local function open()
	if race then
		return
	end
	lastLevel = lastLevel % #Levels + 1
	local mine = { level = lastLevel, racers = {}, finished = 0 }
	race = mine
	remote:FireAllClients("open", { level = mine.level, closesAt = workspace:GetServerTimeNow() + JOIN })
	task.spawn(function()
		task.wait(JOIN)
		if count() < 2 then
			tell("cancel", "Nobody else joined this time.")
			remote:FireAllClients("closed")
			race, lastRace = nil, os.clock()
			return
		end
		mine.rivals = count() - 1
		-- Time for every racer to build the course before the start.
		mine.startAt = workspace:GetServerTimeNow() + GRID
		remote:FireAllClients("closed")
		tell("grid", { level = mine.level, startAt = mine.startAt, racers = mine.rivals + 1 })
		local deadline = os.clock() + GRID + LIMIT
		while os.clock() < deadline and next(mine.racers) do
			task.wait(0.5)
		end
		tell("over")
		race, lastRace = nil, os.clock()
	end)
end

function Races.leave(player)
	if race and race.racers[player] then
		race.racers[player] = nil
	end
end

-- Starting a run of your own gives up a race under way, but not a place in the next.
function Races.quit(player)
	if race and race.startAt then
		Races.leave(player)
	end
end

-- The race this player is running, once it has started.
function Races.running(player, id)
	local started = race and race.startAt and workspace:GetServerTimeNow() >= race.startAt
	return if started and race.racers[player] and race.level == id then race else nil
end

-- Records a finish. Returns place and number of rivals.
function Races.finish(player, time)
	race.finished += 1
	local place = race.finished
	tell("placed", { name = player.DisplayName, place = place, time = time })
	race.racers[player] = nil
	return place, race.rivals
end

function Races.start(event)
	remote = event
	remote.OnServerEvent:Connect(function(player, action)
		if action == "join" then
			if not race then
				open()
			end
			if not race.startAt and not race.racers[player] then
				race.racers[player] = true
				tell("joined", count())
			end
		elseif action == "leave" then
			Races.leave(player)
		end
	end)
	Players.PlayerRemoving:Connect(Races.leave)
	-- With company, a race comes round every few minutes.
	task.spawn(function()
		while true do
			task.wait(5)
			if not race and #Players:GetPlayers() >= 2 and os.clock() - lastRace > EVERY then
				open()
			end
		end
	end)
end

return Races
