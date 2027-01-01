-- Checks finished runs, pays out progress, and keeps players out of each other's way.
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Flow = require(Shared.Flow)
local City = require(Shared.City)
local Levels = require(Shared.Levels)
local Progress = require(Shared.Progress)
local Runs = require(Shared.Runs)
local Track = require(Shared.Track)
local Board = require(script.Parent.Board)
local Profiles = require(script.Parent.Profiles)
local Races = require(script.Parent.Races)

-- The client does its own collision, so runners touch nothing in the physics engine.
PhysicsService:RegisterCollisionGroup("Runner")
for _, group in PhysicsService:GetRegisteredCollisionGroups() do
	PhysicsService:CollisionGroupSetCollidable("Runner", group.name, false)
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local function remote(class, name)
	local r = Instance.new(class)
	r.Name = name
	r.Parent = remotes
	return r
end
local startRun = remote("RemoteEvent", "StartRun")
local raceEvent = remote("RemoteEvent", "Race")
local finishRun = remote("RemoteFunction", "FinishRun")
local getProfile = remote("RemoteFunction", "GetProfile")
local getBoard = remote("RemoteFunction", "GetBoard")
local getGhost = remote("RemoteFunction", "GetGhost")
local wear = remote("RemoteFunction", "Wear")
local found = remote("RemoteFunction", "Found")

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

-- Runs ------------------------------------------------------------------
local runs = {} -- [player] = { level, startedAt }
local friends = {} -- [player] = { [other player] = true }

local function whole(v, most)
	return if type(v) == "number" and v == v then math.clamp(math.floor(v), 0, most) else 0
end

-- The client reports its own run, so nothing in it is taken beyond what is possible.
local function clean(report, time)
	local r = { time = time, flow = whole(report.flow, math.floor(time * Flow.MostPerSecond)), chain = 0, counts = {}, sparks = {} }
	local total = 0
	for move in Flow.Moves do
		local n = whole(type(report.counts) == "table" and report.counts[move], math.floor(time * 3))
		r.counts[move] = n
		total += n
	end
	r.chain = whole(report.chain, total)
	if type(report.sparks) == "table" then
		for i = 1, 5 do
			if report.sparks[i] == true then
				table.insert(r.sparks, i)
			end
		end
	end
	return r
end

-- A recording is only kept if it has the run's length and ends at the goal.
local function goodGhost(text, level, time)
	local points = Track.decode(text)
	return points ~= nil
		and math.abs(#points - time * Track.Rate) < 15
		and (points[#points] + level.origin - level.goal).Magnitude < 30
end

local function friendHere(player)
	for other in friends[player] or {} do
		if other.Parent then
			return true
		end
	end
	return false
end

local function showStats(player, profile)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Rank.Value = Progress.rank(profile.xp)
		stats.Sparks.Value = Progress.sparkCount(profile)
	end
end

local function view(player, profile)
	local day = Progress.day(os.time())
	Progress.newDay(profile, day)
	return { profile = profile, day = day, saved = Profiles.canSave(player) }
end

startRun.OnServerEvent:Connect(function(player, id)
	if type(id) == "number" and Runs.byId[id] then
		Races.quit(player)
		runs[player] = { level = id, startedAt = os.clock() }
	end
end)

finishRun.OnServerInvoke = function(player, id, time, report)
	local level = type(id) == "number" and Runs.byId[id]
	if not level or type(time) ~= "number" or time ~= time or type(report) ~= "table" then
		return nil
	end
	local race, run = Races.running(player, id), runs[player]
	runs[player] = nil
	local elapsed
	if race then
		elapsed = workspace:GetServerTimeNow() - race.startAt
	elseif run and run.level == id then
		elapsed = os.clock() - run.startedAt
	else
		return nil
	end
	if time < level.medals.gold * 0.4 or time > elapsed + 1 or time < elapsed - 5 then
		return nil
	end

	local clear = clean(report, time)
	if race then
		clear.place, clear.rivals = Races.finish(player, time)
	end
	clear.friend = friendHere(player)
	local profile = Profiles.get(player)
	if not profile then
		return nil
	end
	local key = tostring(id)
	local earned, _, previous = Progress.finish(profile, level, clear, Progress.day(os.time()))
	Profiles.touch(player)
	local isBest = profile.bests[key] == time
	if isBest then
		task.spawn(Board.submit, player, id, time)
		if goodGhost(report.ghost, level, time) then
			task.spawn(Profiles.saveGhost, player, id, report.ghost)
		end
	end
	showStats(player, profile)
	local result = view(player, profile)
	result.earned, result.isBest, result.previous, result.place = earned, isBest, previous, clear.place
	return result
end

getProfile.OnServerInvoke = function(player)
	local profile = Profiles.get(player)
	return if profile then view(player, profile) else nil
end

getBoard.OnServerInvoke = function(_, id)
	return if type(id) == "number" and Runs.byId[id] then Board.get(id) else nil
end

local topGhosts = {} -- [level] = { userId, time, text }
getGhost.OnServerInvoke = function(player, id, who)
	if type(id) ~= "number" or not Runs.byId[id] then
		return nil
	end
	if who ~= "top" then
		return Profiles.ghost(player, id)
	end
	local first = Board.get(id).rows[1]
	if not first then
		return nil
	end
	local held = topGhosts[id]
	if not held or held.userId ~= first.userId or held.time ~= first.time then
		held = { userId = first.userId, time = first.time, text = Profiles.ghostOf(first.userId, id) }
		topGhosts[id] = held
	end
	return held.text
end

-- Sparks and hideouts in the open city are kept the moment they are touched, as long
-- as the runner's character really is about there.
found.OnServerInvoke = function(player, kind, i)
	local list = if kind == "spark" then City.sparks elseif kind == "hideout" then City.hideouts else nil
	local item = list and type(i) == "number" and list[i]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not item or not root then
		return nil
	end
	local pos = if kind == "spark" then item else item.pos
	local profile = Profiles.get(player)
	if not profile or (root.Position - pos).Magnitude > 60 then
		return nil
	end
	local xp = Progress.found(profile, kind, i)
	if xp then
		Profiles.touch(player)
		showStats(player, profile)
	end
	local result = view(player, profile)
	result.xp = xp
	return result
end

-- Outfits ---------------------------------------------------------------
-- Other players see an outfit as the colour of the trail behind its runner.
local function paint(player)
	local trail = player.Character and player.Character:FindFirstChild("GaleTrail", true)
	if trail then
		local c = Progress.outfit(player:GetAttribute("Outfit")).accent
		trail.Color = ColorSequence.new(Color3.fromRGB(c[1], c[2], c[3]))
	end
end

wear.OnServerInvoke = function(player, id)
	local profile = Profiles.get(player)
	local outfit = type(id) == "string" and Progress.outfit(id)
	if not profile or not outfit or outfit.id ~= id or not Progress.unlocked(profile, outfit) then
		return nil
	end
	profile.outfit = id
	Profiles.touch(player)
	player:SetAttribute("Outfit", id)
	paint(player)
	return view(player, profile)
end

-- Characters ------------------------------------------------------------
local function onCharacter(player, character)
	local function group(part)
		if part:IsA("BasePart") then
			part.CollisionGroup = "Runner"
		end
	end
	character.DescendantAdded:Connect(group)
	for _, d in character:GetDescendants() do
		group(d)
	end
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(0, 0.7, 0.5), Vector3.new(0, -0.5, 0.5)
	top.Parent, bottom.Parent = root, root
	local trail = Instance.new("Trail")
	trail.Name = "GaleTrail"
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Lifetime = 0.5
	trail.LightEmission = 1
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.Parent = root
	paint(player)
end

local function onPlayer(player)
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Rank", "Sparks" } do
		local value = Instance.new("IntValue")
		value.Name = name
		value.Parent = stats
	end
	stats.Parent = player
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end

	friends[player] = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				local ok, are = pcall(player.IsFriendsWith, player, other.UserId)
				if ok and are and friends[player] and friends[other] then
					friends[player][other], friends[other][player] = true, true
				end
			end)
		end
	end

	Profiles.load(player)
	local profile = Profiles.get(player)
	if profile then
		showStats(player, profile)
		player:SetAttribute("Outfit", profile.outfit)
		paint(player)
	end
end

Profiles.start()
Races.start(raceEvent)
remotes.Parent = ReplicatedStorage
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	runs[player], friends[player] = nil, nil
end)
