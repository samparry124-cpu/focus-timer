-- Builds the courses, keeps players out of each other's way and stores best times.
local DataStoreService = game:GetService("DataStoreService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Levels = require(ReplicatedStorage.Shared.Levels)

-- The client does its own collision, so runners touch nothing in the physics engine.
PhysicsService:RegisterCollisionGroup("Runner")
for _, group in PhysicsService:GetRegisteredCollisionGroups() do
	PhysicsService:CollisionGroupSetCollidable("Runner", group.name, false)
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local startRun = Instance.new("RemoteEvent")
startRun.Name = "StartRun"
startRun.Parent = remotes
local finishRun = Instance.new("RemoteFunction")
finishRun.Name = "FinishRun"
finishRun.Parent = remotes
local getBests = Instance.new("RemoteFunction")
getBests.Name = "GetBests"
getBests.Parent = remotes

-- Somewhere for characters to appear before the client takes over. Each client
-- builds the scenery itself.
local spawn = Instance.new("SpawnLocation")
spawn.Anchored = true
spawn.CanCollide = false
spawn.Transparency = 1
spawn.Neutral = true
spawn.Duration = 0
spawn.CFrame = CFrame.new(Levels[1].origin)
spawn.Parent = workspace
remotes.Parent = ReplicatedStorage

-- Best times ------------------------------------------------------------
-- Unpublished places have no data store; times then last for the session.
local storeOk, store = pcall(function()
	return DataStoreService:GetDataStore("BestTimes_v1")
end)
local bests = {} -- [player] = { ["1"] = seconds, ... } once loaded
local runs = {} -- [player] = { level, startedAt }

local function load(player)
	local data = {}
	if storeOk then
		local ok, saved = pcall(store.GetAsync, store, tostring(player.UserId))
		if ok and type(saved) == "table" then
			data = saved
		end
	end
	if player.Parent then
		bests[player] = data
	end
end

local function save(player, key, time)
	if not storeOk then
		return
	end
	local ok, err = pcall(store.UpdateAsync, store, tostring(player.UserId), function(old)
		old = if type(old) == "table" then old else {}
		if not old[key] or time < old[key] then
			old[key] = time
		end
		return old
	end)
	if not ok then
		warn("Best time not saved: " .. tostring(err))
	end
end

startRun.OnServerEvent:Connect(function(player, id)
	if type(id) == "number" and Levels[id] then
		runs[player] = { level = id, startedAt = os.clock() }
	end
end)

-- The client reports its own time, so check it against the server's clock.
finishRun.OnServerInvoke = function(player, id, time)
	local run, mine = runs[player], bests[player]
	runs[player] = nil
	if not run or not mine or run.level ~= id or type(time) ~= "number" or time ~= time then
		return nil
	end
	local level = Levels[id]
	local elapsed = os.clock() - run.startedAt
	if time < level.medals.gold * 0.4 or time > elapsed + 1 or time < elapsed - 5 then
		return nil
	end
	local key = tostring(id)
	local previous = mine[key]
	local isBest = not previous or time < previous
	if isBest then
		mine[key] = time
		task.spawn(save, player, key, time)
	end
	return { best = mine[key], isBest = isBest, previous = previous }
end

getBests.OnServerInvoke = function(player)
	local deadline = os.clock() + 8
	while not bests[player] and player.Parent and os.clock() < deadline do
		task.wait(0.1)
	end
	return bests[player] or {}
end

-- Characters ------------------------------------------------------------
local function onCharacter(character)
	local function group(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = "Runner"
		end
	end
	character.DescendantAdded:Connect(group)
	for _, d in character:GetDescendants() do
		group(d)
	end
end

local function onPlayer(player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
	load(player)
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	bests[player], runs[player] = nil, nil
end)
