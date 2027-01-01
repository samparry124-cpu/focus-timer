-- Fastest times on each course and time trial, across every server when the place is published
-- and among the players here when it is not.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Runs = require(ReplicatedStorage.Shared.Runs)
local Profiles = require(script.Parent.Profiles)

local Board = {}
local SIZE, FRESH = 10, 60
local stores, cache, names, busy = {}, {}, {}, {}

for id in Runs.byId do
	local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "Times_v1_" .. id)
	stores[id] = if ok then store else nil
end

local function nameOf(userId)
	if not names[userId] then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		if not ok then
			return "Runner"
		end
		names[userId] = name
	end
	return names[userId]
end

function Board.submit(player, id, time)
	local store = stores[id]
	if store then
		-- Ordered stores hold whole numbers, so times are kept in milliseconds.
		local ok = pcall(store.SetAsync, store, tostring(player.UserId), math.floor(time * 1000))
		if ok and cache[id] then
			cache[id].at = 0
		end
	end
end

local function here(id)
	local rows = {}
	for _, player in Players:GetPlayers() do
		local profile = Profiles.get(player)
		local best = profile and profile.bests[tostring(id)]
		if best then
			table.insert(rows, { name = player.Name, userId = player.UserId, time = best })
		end
	end
	table.sort(rows, function(a, b)
		return a.time < b.time
	end)
	return { rows = rows, global = false }
end

function Board.get(id)
	local now, held = os.clock(), cache[id]
	if held and (now - held.at < FRESH or busy[id]) then
		return held.board
	end
	local store = stores[id]
	if not store then
		return here(id)
	end
	busy[id] = true
	local ok, page = pcall(function()
		return store:GetSortedAsync(true, SIZE):GetCurrentPage()
	end)
	local board
	if ok then
		local rows = {}
		for _, entry in page do
			local userId = tonumber(entry.key)
			table.insert(rows, { name = nameOf(userId), userId = userId, time = entry.value / 1000 })
		end
		board = { rows = rows, global = true }
	else
		board = here(id)
	end
	busy[id] = nil
	cache[id] = { at = now, board = board }
	return board
end

return Board
