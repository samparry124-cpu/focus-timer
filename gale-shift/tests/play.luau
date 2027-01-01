-- lune run tests/play.luau [courses | city]     (both if neither is named)
-- Plays the whole game without Roblox: the real server and client scripts run against
-- stand-in services, with the bot at the controls. Scenery is left out.
local fs, luau, roblox, serde, process =
	require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/serde"), require("@lune/process")
local Bot = require("./bot")

local DT = 1 / 120
local failed = 0
local function check(name, ok, detail)
	print((if ok then "PASS  " else "FAIL  ") .. name .. (if detail ~= nil then "  (" .. tostring(detail) .. ")" else ""))
	if not ok then
		failed += 1
	end
end

-- Time and threads ------------------------------------------------------
local now, queue, warnings = 1000, {}, {}
local localPlayer -- whose client code is running
local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		error(debug.traceback(thread, tostring(err)), 0)
	end
end
local taskLib = {}
function taskLib.spawn(fn, ...)
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	resume(thread, ...)
	return thread
end
function taskLib.defer(fn, ...)
	return taskLib.spawn(fn, ...)
end
function taskLib.delay(t, fn, ...)
	table.insert(queue, { at = now + t, thread = coroutine.create(fn), args = { ... }, who = localPlayer })
end
function taskLib.wait(t)
	table.insert(queue, { at = now + math.max(t or 0, 1 / 60), thread = coroutine.running(), args = {}, who = localPlayer })
	coroutine.yield()
	return t
end
local function pump()
	local due = {}
	for i = #queue, 1, -1 do
		if queue[i].at <= now then
			table.insert(due, 1, table.remove(queue, i))
		end
	end
	for _, d in due do
		localPlayer = d.who
		resume(d.thread, table.unpack(d.args))
		localPlayer = nil
	end
end

local function signal()
	local list = {}
	return {
		Connect = function(_, fn)
			table.insert(list, fn)
			return { Disconnect = function()
				local i = table.find(list, fn)
				if i then
					table.remove(list, i)
				end
			end }
		end,
		Fire = function(_, ...)
			for _, fn in table.clone(list) do
				taskLib.spawn(fn, ...)
			end
		end,
	}
end

-- Instances: plain tables, with a real one behind each so that a wrong property
-- name or type is an error, as it is in Roblox.
local Inst = {}
local SIGNALS = {}
for _, name in {
	"ChildAdded", "DescendantAdded", "DescendantRemoving", "Activated", "MouseEnter", "MouseLeave", "InputBegan",
	"OnServerEvent", "OnClientEvent", "CharacterAdded", "PlayerAdded", "PlayerRemoving",
} do
	SIGNALS[name] = true
end
local methods = {}
local function new(class, name)
	local o = setmetatable({}, Inst)
	rawset(o, "_", { class = class, real = roblox.Instance.new(class), children = {}, set = {}, signals = {}, changed = {} })
	if name then
		o.Name = name
	end
	return o
end
function Inst.__index(o, k)
	local d = rawget(o, "_")
	if methods[k] then
		return methods[k]
	elseif k == "ClassName" then
		return d.class
	elseif k == "Parent" then
		return d.parent
	elseif SIGNALS[k] then
		d.signals[k] = d.signals[k] or signal()
		return d.signals[k]
	elseif d.set[k] ~= nil then
		return d.set[k]
	elseif k == "Position" and d.real:IsA("BasePart") then
		return d.real.CFrame.Position
	end
	local child = o:FindFirstChild(k)
	if child then
		return child
	end
	return d.real[k]
end
function Inst.__newindex(o, k, v)
	local d = rawget(o, "_")
	if k == "Parent" then
		if d.parent then
			table.remove(rawget(d.parent, "_").children, table.find(rawget(d.parent, "_").children, o))
		end
		d.parent = v
		if v then
			table.insert(rawget(v, "_").children, o)
			local up = v
			while up do
				up.DescendantAdded:Fire(o)
				up = up.Parent
			end
		end
		return
	end
	if type(v) ~= "function" and getmetatable(v) ~= Inst and not d.loose then
		d.real[k] = v
	end
	d.set[k] = v
	if d.changed[k] then
		d.changed[k]:Fire()
	end
end
function methods.IsA(o, class)
	return rawget(o, "_").real:IsA(class)
end
function methods.GetChildren(o)
	return table.clone(rawget(o, "_").children)
end
function methods.GetDescendants(o)
	local out = {}
	for _, c in rawget(o, "_").children do
		table.insert(out, c)
		table.move(c:GetDescendants(), 1, #c:GetDescendants(), #out + 1, out)
	end
	return out
end
function methods.FindFirstChild(o, name, deep)
	for _, c in if deep then o:GetDescendants() else rawget(o, "_").children do
		if c.Name == name then
			return c
		end
	end
	return nil
end
function methods.WaitForChild(o, name, timeout)
	local deadline = now + (timeout or 30)
	while not o:FindFirstChild(name) and now < deadline do
		taskLib.wait()
	end
	return o:FindFirstChild(name)
end
function methods.Destroy(o)
	o.Parent = nil
end
function methods.ClearAllChildren(o)
	for _, c in o:GetChildren() do
		c:Destroy()
	end
end
function methods.GetPropertyChangedSignal(o, k)
	local d = rawget(o, "_")
	d.changed[k] = d.changed[k] or signal()
	return d.changed[k]
end
function methods.SetAttribute(o, k, v)
	rawget(o, "_").real:SetAttribute(k, v)
end
function methods.GetAttribute(o, k)
	return rawget(o, "_").real:GetAttribute(k)
end
function methods.Play(o)
	rawget(o, "_").plays = (rawget(o, "_").plays or 0) + 1
end
function methods.Stop() end

-- What a remote lets through: no functions, and no gaps or mixed keys in a table.
local function sent(v)
	if type(v) ~= "table" or getmetatable(v) == Inst then
		assert(type(v) ~= "function", "a function cannot cross a remote")
		return v
	end
	local out, n, texts = {}, 0, 0
	for k, item in v do
		out[k] = sent(item)
		if type(k) == "number" then
			n += 1
		else
			texts += 1
		end
	end
	assert(n == 0 or texts == 0, "mixed keys in a remote table")
	assert(n == #v, "gaps in a remote list")
	return out
end

function methods.FireServer(o, ...)
	local args = sent({ n = { ... } }).n
	o.OnServerEvent:Fire(localPlayer, table.unpack(args))
end
function methods.InvokeServer(o, ...)
	local who, args = localPlayer, sent({ n = { ... } }).n
	local out = sent({ o.OnServerInvoke(who, table.unpack(args)) })
	localPlayer = who
	return table.unpack(out)
end

-- Globals ---------------------------------------------------------------
local V3 = setmetatable({}, { __index = function(_, k)
	return if k == "zero" then roblox.Vector3.new() elseif k == "yAxis" then roblox.Vector3.new(0, 1, 0) else roblox.Vector3[k]
end })
local CF = setmetatable({}, { __index = function(_, k)
	if k ~= "lookAt" then
		return roblox.CFrame[k]
	end
	return function(a, b)
		local f = (b - a).Unit
		local r = f:Cross(roblox.Vector3.new(0, 1, 0)).Unit
		local u = r:Cross(f)
		return roblox.CFrame.new(a.X, a.Y, a.Z, r.X, u.X, -f.X, r.Y, u.Y, -f.Y, r.Z, u.Z, -f.Z)
	end
end })

-- Key codes are used as table keys, so each has to be the same value every time.
local keyCodes = setmetatable({}, { __index = function(t, k)
	t[k] = roblox.Enum.KeyCode[k]
	return t[k]
end })
local Enum = setmetatable({ KeyCode = keyCodes }, { __index = function(_, k)
	return roblox.Enum[k]
end })

local function path(p)
	return setmetatable({ __path = p }, { __index = function(_, k)
		if k == "Parent" then
			return path(p:match("^(.*)/[^/]*$") or "")
		elseif k == "WaitForChild" then
			return function(_, name)
				return path(p .. "/" .. name)
			end
		end
		return path(p .. "/" .. k)
	end })
end

local unixTime = 20000 * 86400
-- One machine: the server, or one player's client.
local function machine(services, stubs)
	local cache, env = {}, {}
	for _, k in { "Color3", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "UDim2", "UDim", "Vector2" } do
		env[k] = roblox[k]
	end
	env.Enum = Enum
	env.TweenInfo = { new = function() end }
	env.Vector3, env.CFrame, env.task, env.workspace = V3, CF, taskLib, services.Workspace
	env.Instance = { new = function(class)
		return new(class)
	end }
	env.os = { clock = function()
		return now
	end, time = function()
		return unixTime
	end }
	env.warn = function(...)
		table.insert(warnings, table.concat({ ... }, " "))
	end
	env.game = setmetatable({
		GetService = function(_, name)
			return assert(services[name], "no stand-in for " .. name)
		end,
		BindToClose = function() end,
	}, { __index = services })
	local function run(file, script)
		local e = table.clone(env)
		e.script = script
		e.require = function(node)
			if getmetatable(node) == Inst then
				return { GetControls = function()
					return { GetMoveVector = function()
						return V3.zero
					end }
				end }
			end
			local p = node.__path
			if stubs[p] then
				return stubs[p]
			end
			if cache[p] == nil then
				cache[p] = run(p .. ".luau", node)
			end
			return cache[p]
		end
		return luau.load(fs.readFile(file), { debugName = file, environment = e })()
	end
	return { run = run, get = function(p)
		return run and cache[p]
	end }
end

-- A whole server ---------------------------------------------------------
local function newGame(disk, outage)
	local G = { clients = {} }
	local players = new("Players")
	rawget(players, "_").loose = true
	local list = {}
	local replicated = setmetatable({ Shared = path("src/shared") }, { __newindex = function() end })
	local remotesFolder
	local serverSpace = new("Workspace")
	local function store(name)
		if not disk then
			error("You must publish this place")
		end
		disk[name] = disk[name] or {}
		local data = disk[name]
		return {
			GetAsync = function(_, k)
				if outage then
					error("outage")
				end
				return data[k] and serde.decode("json", data[k]).v
			end,
			SetAsync = function(_, k, v)
				data[k] = serde.encode("json", { v = v })
			end,
			UpdateAsync = function(self, k, fn)
				local v = fn(self:GetAsync(k))
				if v ~= nil then
					self:SetAsync(k, v)
				end
			end,
			GetSortedAsync = function()
				local rows = {}
				for k, v in data do
					table.insert(rows, { key = k, value = serde.decode("json", v).v })
				end
				table.sort(rows, function(a, b)
					return a.value < b.value
				end)
				return { GetCurrentPage = function()
					return rows
				end }
			end,
		}
	end
	rawget(players, "_").set.GetPlayers = function()
		return table.clone(list)
	end
	rawget(players, "_").set.GetNameFromUserIdAsync = function(_, id)
		return "User" .. id
	end
	local function clock(ws)
		rawget(ws, "_").set.GetServerTimeNow = function()
			return now
		end
	end
	clock(serverSpace)
	-- The server parents its remotes to ReplicatedStorage; hand them to clients.
	local folderHost = new("Folder")
	local rs = setmetatable({}, { __index = function(_, k)
		return if k == "Shared" then path("src/shared") else folderHost[k]
	end })
	local server = machine({
		DataStoreService = {
			GetDataStore = function(_, n)
				return store(n)
			end,
			GetOrderedDataStore = function(_, n)
				return store(n)
			end,
		},
		PhysicsService = {
			RegisterCollisionGroup = function() end,
			GetRegisteredCollisionGroups = function()
				return { { name = "Default" }, { name = "Runner" } }
			end,
			CollisionGroupSetCollidable = function() end,
		},
		Players = players,
		ReplicatedStorage = rs,
		Workspace = serverSpace,
	}, {})
	local realNew = new
	-- Setting Parent to ReplicatedStorage needs a real host behind it.
	local host = rawget(folderHost, "_")
	rawset(rs, "_", host)
	setmetatable(rs, { __index = function(_, k)
		return if k == "Shared" then path("src/shared") else Inst.__index(folderHost, k)
	end })
	function methods.FireClient(o, player, ...)
		local args = sent({ n = { ... } }).n
		local client = G.clients[player]
		if client then
			client.asLocal(function()
				client.events[o.Name]:Fire(table.unpack(args))
			end)
		end
	end
	function methods.FireAllClients(o, ...)
		for _, player in table.clone(list) do
			o:FireClient(player, ...)
		end
	end
	server.run("src/server/Main.server.luau", path("src/server/Main"))
	remotesFolder = folderHost:FindFirstChild("Remotes")

	function G.join(userId, name, friendOf)
		local player = realNew("Player")
		rawget(player, "_").loose = true
		player.Name, player.DisplayName, player.UserId = name, name, userId
		rawget(player, "_").set.IsFriendsWith = function(_, id)
			return id == friendOf
		end
		new("PlayerGui").Parent = player
		player.PlayerGui.Name = "PlayerGui"
		local scripts = realNew("Folder", "PlayerScripts")
		realNew("Folder", "PlayerModule").Parent = scripts
		scripts.Parent = player
		local character = realNew("Model", name)
		local root = realNew("Part", "HumanoidRootPart")
		root.Parent = character
		realNew("Humanoid", "Humanoid").Parent = character
		rawget(player, "_").set.Character = character
		table.insert(list, player)
		player.Parent = players

		local space = realNew("Workspace")
		clock(space)
		local camera = realNew("Camera")
		rawget(camera, "_").loose = true
		camera.ViewportSize, camera.CFrame = roblox.Vector2.new(1280, 720), roblox.CFrame.new()
		camera.Parent = space
		rawget(space, "_").set.CurrentCamera = camera
		local frames = {}
		local uis = {
			TouchEnabled = false, KeyboardEnabled = true, GamepadEnabled = false,
			InputBegan = signal(), InputChanged = signal(), InputEnded = signal(), WindowFocusReleased = signal(),
			GetFocusedTextBox = function() end,
			GetLastInputType = function()
				return roblox.Enum.UserInputType.Keyboard
			end,
		}
		local events = { Race = signal() }
		local raceEvent = setmetatable({ OnClientEvent = events.Race, FireServer = function(_, ...)
			remotesFolder.Race:FireServer(...)
		end }, {})
		local clientRemotes = setmetatable({ Race = raceEvent }, { __index = function(_, k)
			return remotesFolder[k]
		end })
		local graphics = {
			tier = 3, tierNames = { "Low", "Medium", "High" }, Sky = {},
			start = function() end, load = function()
				taskLib.wait(1)
				return true
			end, update = function() end,
		}
		graphics.setTier = function(t)
			graphics.tier = t
		end
		local clientPlayers = setmetatable({ LocalPlayer = player }, { __index = players })
		local client = machine({
			Players = clientPlayers,
			ReplicatedStorage = { Shared = path("src/shared"), WaitForChild = function(_, n)
				return if n == "Shared" then path("src/shared") else clientRemotes
			end },
			RunService = { BindToRenderStep = function(_, _, priority, fn)
				table.insert(frames, { p = priority, fn = fn })
				table.sort(frames, function(a, b)
					return a.p < b.p
				end)
			end },
			UserInputService = uis,
			GuiService = { MenuIsOpen = false },
			SoundService = realNew("SoundService"),
			SocialService = { CanSendGameInviteAsync = function()
				return false
			end },
			TweenService = { Create = function()
				return { Play = function() end }
			end },
			Workspace = space,
		}, { ["src/client/Graphics"] = graphics })
		local me = { player = player, events = events, space = space, graphics = graphics, uis = uis }
		uis.GetMouseDelta = function()
			return me.mouse or roblox.Vector2.new()
		end
		function me.asLocal(fn)
			local was = localPlayer
			localPlayer = player
			fn()
			localPlayer = was
		end
		G.clients[player] = me
		players.PlayerAdded:Fire(player)
		me.asLocal(function()
			client.run("src/client/Main.client.luau", path("src/client/Main"))
		end)
		me.levels, me.city = client.get("src/shared/Levels"), client.get("src/shared/City")
		-- The bot takes the controls over, for whichever course is being stepped.
		local controls, motorLib = client.get("src/client/Controls"), client.get("src/shared/Motor")
		local read, step, current = controls.read, motorLib.step, nil
		me.drive = false
		controls.read = function(look)
			local input = read(look)
			if me.drive and current then
				return me.bot and me.bot:input(current) or input
			end
			return input
		end
		motorLib.step = function(m, dt, input)
			current = m
			return step(m, dt, input)
		end
		function me.run(id)
			me.bot, me.drive = Bot.new(me.levels[id], 1), true
			current = nil -- wait for the new course to be stepped once
		end
		-- Carries on from a checkpoint, at the given waypoint of the route.
		function me.resume(id, checkpoint, waypoint)
			me.levels[id].resume = { [checkpoint] = waypoint }
			me.bot, me.drive, current = Bot.new(me.levels[id], checkpoint), true, nil
		end
		-- Any route at all, given as waypoints.
		function me.go(points)
			local d = points[1].pos - me.feet()
			me.bot = Bot.new({ route = points, checkpoints = { { face = V3.new(d.X, 0, d.Z).Unit } } }, 1)
			me.drive = true
		end
		function me.feet()
			return current.pos
		end
		function me.key(name)
			me.asLocal(function()
				uis.InputBegan:Fire({ KeyCode = keyCodes[name] }, false)
				uis.InputEnded:Fire({ KeyCode = keyCodes[name] })
			end)
		end
		function me.frame()
			me.asLocal(function()
				for _, f in frames do
					f.fn(DT)
				end
			end)
		end
		-- Finds a visible piece of text, the way a player would.
		function me.sees(words)
			local function look(o)
				for _, c in o:GetChildren() do
					if (not c:IsA("GuiObject") or c.Visible) then
						if (c:IsA("TextLabel") or c:IsA("TextButton")) and c.Text:find(words, 1, true) then
							return c
						end
						local inner = look(c)
						if inner then
							return inner
						end
					end
				end
				return nil
			end
			return look(player.PlayerGui)
		end
		function me.press(words)
			local b = assert(me.sees(words), "cannot see " .. words)
			while not b:IsA("TextButton") do
				b = b.Parent
			end
			me.asLocal(function()
				b.Activated:Fire()
			end)
		end
		return me
	end
	function G.found(...)
		return remotesFolder.Found:InvokeServer(...)
	end
	function G.leave(me)
		table.remove(list, table.find(list, me.player))
		me.player.Parent = nil
		G.clients[me.player] = nil
		players.PlayerRemoving:Fire(me.player)
	end
	function G.play(seconds, until_)
		for _ = 1, math.floor(seconds / DT) do
			now += DT
			pump()
			for _, c in table.clone(G.clients) do
				c.frame()
			end
			if until_ and until_() then
				return true
			end
		end
		return until_ == nil
	end
	return G
end

-- The story --------------------------------------------------------------
local function courses()
	local disk = {}
	local g = newGame(disk)
	local ana = g.join(1, "Ana")
	ana.run(1)
	ana.drive = false
	check("someone new lands on the first roof", g.play(6, function()
		return ana.sees("First Light   0 /") ~= nil
	end))
	g.play(3)
	check("the clock waits for the first move", ana.sees("0:00.00") ~= nil)
	check("new runners are told the keys", ana.sees("JUMP (Space)") ~= nil)
	ana.run(1)
	check("the run finishes", g.play(30, function()
		return ana.sees("First Light clear") ~= nil
	end))
	g.play(1)
	check("the result is paid out", ana.sees("XP\n") ~= nil or ana.sees("+50  Finished") ~= nil)
	check("a gold run is called gold", ana.sees("gold medal") ~= nil)
	check("a first run ranks up", ana.sees("Rank 2") ~= nil or ana.sees("Rank 3") ~= nil)
	check("no warnings so far", #warnings == 0, warnings[1])

	ana.press("Run it again")
	ana.run(1)
	check("it can be run again at once", g.play(10, function()
		return ana.sees("First Light   1 /") ~= nil
	end))
	check("the ghost runs too", ana.space:FindFirstChild("Ghost") ~= nil)
	check("checkpoints show the gap to the ghost", ana.sees("+0.") ~= nil or ana.sees("-0.") ~= nil)
	check("flow is scored on screen", g.play(20, function()
		return ana.sees("flow") ~= nil and ana.sees("x1.5") ~= nil
	end))
	ana.key("M")
	g.play(0.2)
	check("M opens the menu", ana.sees("Roam the city") ~= nil)
	for _, tab in { "Jobs", "Outfits", "Fastest", "Settings", "Courses" } do
		ana.press(tab)
		g.play(0.2)
	end
	ana.press("Fastest")
	g.play(1)
	check("the board lists the time", ana.sees("User1") ~= nil)
	ana.press("Outfits")
	ana.press("Ember")
	g.play(0.5)
	check("an earned outfit can be worn", ana.player:GetAttribute("Outfit") == "ember", ana.player:GetAttribute("Outfit"))
	ana.press("Nightglass")
	g.play(0.5)
	check("a locked outfit cannot", ana.player:GetAttribute("Outfit") == "ember")
	ana.press("Settings")
	ana.press("Graphics: High")
	check("graphics can be changed", ana.graphics.tier == 1)

	for id, name in { [2] = "Crosswind", [3] = "Stormbreak" } do
		ana.press("Courses")
		ana.press(name)
		ana.run(id)
		check(name .. " can be finished in the full game", g.play(40, function()
			return ana.sees(name .. " clear") ~= nil
		end))
		g.play(1)
	end

	-- R part-way through
	ana.press("Courses")
	g.play(0.3)
	local label = ana.sees("Best  0:1")
	local best = label and label.Text
	ana.press("First Light")
	ana.run(1)
	g.play(10, function()
		return ana.sees("First Light   2 /") ~= nil
	end)
	ana.drive = false
	ana.key("R")
	g.play(0.3)
	check("R resets the timer at the checkpoint", ana.sees("0:00.00") ~= nil and ana.sees("Practice: First Light   2 /") ~= nil)
	ana.resume(1, 3, 4)
	check("practice can be finished", g.play(30, function()
		return ana.sees("First Light practice") ~= nil
	end))
	g.play(1)
	ana.press("Courses")
	check("a practice time is not recorded", best ~= nil and ana.sees(best) ~= nil, best)
	ana.press("Over the night market")
	ana.run(1)
	g.play(4)
	ana.drive = false
	ana.key("T")
	g.play(1.5)
	check("T starts a full run again", ana.sees("Practice") == nil and ana.sees("0:00.00") ~= nil)

	-- Looking round
	local function facing()
		return ana.space.CurrentCamera.CFrame.LookVector
	end
	local was = facing()
	ana.mouse = roblox.Vector2.new(4, 0)
	g.play(0.25)
	ana.mouse = nil
	check("moving the mouse looks round with no button held", was:Dot(facing()) < 0.9 and facing().X > 0.3)
	check("the mouse is held during a run", ana.uis.MouseBehavior.Name == "LockCenter")
	was = facing()
	ana.key("Q")
	g.play(0.3)
	check("Q turns right round", was:Dot(facing()) < -0.95)
	ana.key("M")
	g.play(0.1)
	check("the mouse is free in the menu", ana.uis.MouseBehavior.Name == "Default" and ana.uis.MouseIconEnabled)

	-- Two players race
	local ben = g.join(2, "Ben", 1)
	g.play(7)
	ben.key("M")
	ana.press("Courses")
	ana.press("Start a race")
	g.play(1)
	check("others are invited", ben.sees("press J") ~= nil)
	ben.key("J")
	g.play(1)
	check("joining is confirmed", ben.sees("2 joined") ~= nil)
	ana.drive, ben.drive = false, false
	g.play(19)
	local onGrid = ana.sees("   0 /") and ben.sees("   0 /")
	check("both are put on the line", onGrid ~= nil)
	local id
	for i, level in ipairs(ana.levels) do
		if ana.sees(level.name .. "   0 /") then
			id = i
		end
	end
	check("nobody starts early", ana.sees("0:00.00") ~= nil and ben.sees("0:00.00") ~= nil)
	ana.run(id)
	ben.run(id)
	ben.drive = false
	g.play(6)
	ben.run(id)
	check("the faster one wins", g.play(40, function()
		return ana.sees("place 1 in the race") ~= nil
	end))
	check("the other comes second", g.play(40, function()
		return ben.sees("place 2 in the race") ~= nil
	end))
	check("friends are paid extra", ben.sees("Running with a friend") ~= nil)
	g.play(3)

	-- A lone racer
	g.leave(ben)
	ana.press("Courses")
	ana.press("Start a race")
	g.play(17)
	check("a race with one runner is called off", ana.sees("Nobody else joined") ~= nil)

	-- Progress survives; cheats and outages do not hurt it
	local xp = serde.decode("json", disk.Profiles_v1["2"]).v.xp
	check("leaving saves", xp > 0, xp)
	g.leave(ana)
	local before = disk.Profiles_v1["1"]
	local g2 = newGame(disk)
	ana = g2.join(1, "Ana")
	g2.play(7)
	ana.press("Courses")
	check("a returning runner gets the menu and their rank", ana.sees("Best  0:1") ~= nil)
	g2.leave(ana)
	local g3 = newGame(disk, true)
	ana = g3.join(1, "Ana")
	g3.play(16)
	ana.run(1)
	if ana.sees("Crosswind") then
		ana.press("First Light")
	end
	g3.play(40, function()
		return ana.sees("First Light clear") ~= nil
	end)
	g3.play(1)
	g3.leave(ana)
	check("an outage never overwrites a saved profile", disk.Profiles_v1["1"] == before)
	local g4 = newGame(nil)
	ana = g4.join(3, "Cy")
	g4.play(6)
	ana.run(1)
	check("it works unpublished", g4.play(30, function()
		return ana.sees("+50  Finished") ~= nil
	end))
end

local function city()
	local disk = { Profiles_v1 = { ["1"] = serde.encode("json", { v = { xp = 10, runs = 2, bests = {}, sparks = {} } }) } }
	local g = newGame(disk)
	local ana = g.join(1, "Ana")
	g.play(4)
	local City = ana.city
	local function saved()
		return serde.decode("json", disk.Profiles_v1["1"]).v
	end
	-- Follows links from wherever she stands, then any extra points.
	local function way(from, to, extra)
		local points = {}
		for _, l in City.path(from, to) or {} do
			table.move(l.points, 1, #l.points, #points + 1, points)
		end
		table.move(extra or {}, 1, #(extra or {}), #points + 1, points)
		ana.go(points)
	end
	local function near(pos, r)
		return (ana.feet() - pos).Magnitude < r
	end

	check("a returning runner opens on the city map", ana.sees("Roam the city") ~= nil and ana.sees("Washday") ~= nil)
	check("the first hideout is theirs already", ana.sees("The Drying Room") ~= nil and ana.sees("not found yet") ~= nil)
	ana.press("not found yet")
	g.play(0.1)
	check("the others have to be found", ana.sees("on foot first") ~= nil)
	ana.press("Washday")
	g.play(1.5)
	check("roaming has no clock", ana.sees("0:00.00") == nil and ana.sees("The Stacks   sparks 0 /") ~= nil)
	check("the line leads to the chosen trial", ana.sees("leads to Washday") ~= nil)
	local dash = ana.space.Markers:FindFirstChild("Dash")
	check("the line is drawn", dash ~= nil and dash.Transparency < 1 and (dash.Position - ana.feet()).Magnitude < 15)

	-- A trial, from the street marker to the finish, without a menu
	local trial = City.trials[1]
	way(City.at(4, 2), trial.nodes[1], { { pos = trial.origin, radius = 2 } })
	check("running there brings up the prompt", g.play(15, function()
		return ana.sees("Start Washday") ~= nil
	end))
	g.play(1)
	ana.drive = false
	ana.key("E")
	g.play(1.2)
	check("E starts it", ana.sees("Washday   0 / 3") ~= nil and ana.sees("0:00.00") ~= nil)
	local points = {}
	for _, l in City.route(trial) do
		table.move(l.points, 1, #l.points, #points + 1, points)
	end
	ana.go(points)
	check("gates count in order", g.play(20, function()
		return ana.sees("Washday   1 / 3") ~= nil
	end))
	check("it finishes", g.play(30, function()
		return ana.sees("0:2") ~= nil and ana.sees("runs it again") ~= nil
	end), ana.feet())
	g.play(1)
	check("the result is paid without leaving the city", ana.sees("+50  Finished") ~= nil and ana.sees("sparks 0 /") ~= nil and ana.sees("Roam the city") == nil)
	check("a clean run is gold", ana.sees("gold") ~= nil)
	ana.drive = false
	ana.key("T")
	g.play(1)
	check("T runs it again, with a ghost", ana.sees("Washday   0 / 3") ~= nil)
	ana.go(points)
	g.play(3)
	check("the ghost shows", ana.space:FindFirstChild("Ghost") ~= nil)
	ana.drive = false
	ana.key("R")
	g.play(1.2)
	check("R puts a trial back to zero", ana.sees("Washday   0 / 3") ~= nil and ana.sees("0:00.00") ~= nil and near(trial.origin, 3))
	ana.key("M")
	g.play(0.3)
	ana.press("Roam the city")
	g.play(1.5)
	check("the menu leads back out of a trial", ana.sees("sparks 0 /") ~= nil and ana.sees("0:00.00") == nil)

	-- A spark on an open roof
	local spark, node
	for _, s in City.sparks do
		local n = City.nodeAt(s)
		if not n.plot.theme and City.path(City.nodeAt(ana.feet()), n) and (not node or (s - ana.feet()).Magnitude < (spark - ana.feet()).Magnitude) then
			spark, node = s, n
		end
	end
	way(City.nodeAt(ana.feet()), node, { { pos = spark - V3.new(0, 2.5, 0), radius = 2 } })
	check("a spark is kept the moment it is touched", g.play(30, function()
		return ana.sees("sparks 1 /") ~= nil
	end))
	g.play(0.5)
	check("and pays at once", ana.sees("Spark found.  +40 XP") ~= nil)

	-- Off the edge
	local ledge = City.nodeAt(ana.feet())
	ana.go({ { pos = ledge.pos + V3.new(300, 0, 300) } })
	local lowest = 0
	g.play(15, function()
		lowest = math.min(lowest, ana.feet().Y)
		return lowest < City.killY + 2
	end)
	ana.drive = false
	g.play(1.5)
	local spot = City.nodeAt(ana.feet())
	check("a fall puts her back on firm ground", lowest < City.killY + 2 and spot ~= nil and math.abs(ana.feet().Y - spot.pos.Y) < 14, ana.feet())

	-- Another hideout, then back by the map
	way(spot, City.hideouts[2].node, { { pos = City.hideouts[2].pos, radius = 3 } })
	check("a new hideout is found on foot", g.play(60, function()
		return ana.sees("Floor Nine found") ~= nil
	end), ana.feet())
	g.play(0.5)
	ana.drive = false
	check("standing in one offers the map", ana.sees("Open the map") ~= nil)
	ana.key("E")
	g.play(0.5)
	ana.press("The Drying Room")
	g.play(1.5)
	check("and the map travels between them", near(City.hideouts[1].pos, 5), ana.feet())

	ana.key("M")
	ana.press("Fastest")
	for _ = 1, 3 do
		ana.press(">")
	end
	g.play(1)
	check("trials have their own boards", ana.sees("Washday") ~= nil and ana.sees("User1") ~= nil)
	check("no warnings in the city", #warnings == 0, warnings[1])

	-- Cheating: a spark on the far side of the city
	ana.asLocal(function()
		check("sparks cannot be claimed from afar", g.found("spark", #City.sparks) == nil)
	end)
	g.leave(ana)
	local p = saved()
	check("it is all saved", p.bests["11"] ~= nil and p.sparks["10"] ~= nil and p.hideouts["2"] == true and p.hideouts["1"] == true)
	local g2 = newGame(disk)
	ana = g2.join(1, "Ana")
	g2.play(4)
	ana.press("Roam the city")
	g2.play(1.5)
	check("and there next time", ana.sees("sparks 1 /") ~= nil)
end

local only = process.args[1]
if only ~= "city" then
	courses()
end
if only ~= "courses" then
	city()
end

print(if failed == 0 then "\nAll passed" else "\n" .. failed .. " failed")
process.exit(if failed == 0 then 0 else 1)
