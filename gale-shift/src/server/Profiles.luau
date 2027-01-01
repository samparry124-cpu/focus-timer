-- Saved progress. A profile that could not be read is never written back, so a
-- data store outage cannot wipe anyone's progress.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progress = require(ReplicatedStorage.Shared.Progress)

local Profiles = {}
local entries = {} -- [player] = { profile, canSave, dirty }

-- Unpublished places have no data store; progress then lasts for the session.
local function open(name)
	local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, name)
	return if ok then store else nil
end
local store, oldTimes, ghosts = open("Profiles_v1"), open("BestTimes_v1"), open("Ghosts_v1")

local function read(from, key)
	if not from then
		return false, nil
	end
	for try = 1, 3 do
		local ok, value = pcall(from.GetAsync, from, key)
		if ok then
			return true, value
		end
		task.wait(try)
	end
	return false, nil
end

function Profiles.load(player)
	local key = tostring(player.UserId)
	local ok, saved = read(store, key)
	local profile = Progress.repair(saved)
	if ok and saved == nil then
		-- Best times from before profiles existed.
		local _, times = read(oldTimes, key)
		if type(times) == "table" then
			profile.bests = times
		end
	end
	if player.Parent then
		entries[player] = { profile = profile, canSave = ok, dirty = false, ghosts = {} }
	end
end

-- Waits for a profile that is still loading. Nil if the player left.
function Profiles.get(player)
	local deadline = os.clock() + 12
	while not entries[player] and player.Parent and os.clock() < deadline do
		task.wait(0.1)
	end
	local entry = entries[player]
	return if entry then entry.profile else nil
end

function Profiles.canSave(player)
	return entries[player] ~= nil and entries[player].canSave
end

function Profiles.touch(player)
	if entries[player] then
		entries[player].dirty = true
	end
end

local function save(player, entry)
	if not entry.dirty or not entry.canSave then
		return
	end
	entry.dirty = false
	local ok, err = pcall(store.UpdateAsync, store, tostring(player.UserId), function(old)
		-- XP only ever goes up, so more of it means a newer save from elsewhere.
		if type(old) == "table" and (tonumber(old.xp) or 0) > entry.profile.xp then
			return nil
		end
		return entry.profile
	end)
	if not ok then
		entry.dirty = true
		warn("Progress not saved yet: " .. tostring(err))
	end
end

function Profiles.release(player)
	local entry = entries[player]
	if entry then
		save(player, entry)
		entries[player] = nil
	end
end

-- Ghosts: the recording of a player's best run on a course.
function Profiles.saveGhost(player, id, text)
	local entry = entries[player]
	if not entry then
		return
	end
	entry.ghosts[id] = text
	if ghosts and entry.canSave then
		local ok, err = pcall(ghosts.SetAsync, ghosts, player.UserId .. "_" .. id, text)
		if not ok then
			warn("Ghost not saved: " .. tostring(err))
		end
	end
end

function Profiles.ghost(player, id)
	local entry = entries[player]
	if not entry then
		return nil
	end
	if entry.ghosts[id] == nil then
		entry.ghosts[id] = Profiles.ghostOf(player.UserId, id) or false
	end
	return entry.ghosts[id] or nil
end

function Profiles.ghostOf(userId, id)
	local _, text = read(ghosts, userId .. "_" .. id)
	return text
end

function Profiles.start()
	task.spawn(function()
		while true do
			task.wait(60)
			for player, entry in table.clone(entries) do
				save(player, entry)
			end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for player, entry in table.clone(entries) do
			left += 1
			task.spawn(function()
				save(player, entry)
				left -= 1
			end)
		end
		local deadline = os.clock() + 20
		while left > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
	Players.PlayerRemoving:Connect(Profiles.release)
end

return Profiles
