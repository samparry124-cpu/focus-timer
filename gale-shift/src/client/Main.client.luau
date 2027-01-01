-- Runs the game on the client: input -> motor -> body, camera, HUD and course rules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local City = require(Shared:WaitForChild("City"))
local Flow = require(Shared:WaitForChild("Flow"))
local Levels = require(Shared:WaitForChild("Levels"))
local Motor = require(Shared:WaitForChild("Motor"))
local Progress = require(Shared:WaitForChild("Progress"))
local Runs = require(Shared:WaitForChild("Runs"))
local Track = require(Shared:WaitForChild("Track"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Body = require(script.Parent:WaitForChild("Body"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local Ghost = require(script.Parent:WaitForChild("Ghost"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Look = require(script.Parent:WaitForChild("Look"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Menu = require(script.Parent:WaitForChild("Menu"))
local Roam = require(script.Parent:WaitForChild("Roam"))
local Sparks = require(script.Parent:WaitForChild("Sparks"))

local player = Players.LocalPlayer
local STEP = 1 / 120
local BASE_FOV, FAST_FOV = 82, 100

local motors = {}
for _, level in ipairs(Levels) do
	motors[level.id] = Motor.new(level.boxes, level.zips, level.killY, level.pipes)
end
-- The city and its trials are one place.
motors[City.id] = Motor.new(City.boxes, City.zips, City.killY, City.pipes)
for _, trial in City.trials do
	motors[trial.id] = motors[City.id]
end

-- `level` is a course, a trial in the city, or the city itself while roaming.
local level, motor = Levels[1], motors[1]
local body, remotes
local playing, loading = false, true -- nothing is drawn until the first city is ready
local checkpoint, clock, runId = 1, 0, 0
local flow = Flow.new()
local path, splits = {}, {} -- this run's recording, and the ghost's checkpoint times
local started = false -- the clock waits for the runner's first move
local practice = false -- R was used part-way, so this run is not a full one
local offset = 0 -- where on the ghost's clock this attempt began; nil if unknown
local race -- { level, startAt } while racing
local view -- saved progress, as the server last sent it
local ghostMode = "mine"
local invitations, invited = true, nil
local lag, previous = 0, Vector3.zero
local cam = { roll = 0, dip = 0, dipVel = 0, eye = 4.5, fov = BASE_FOV, sway = true, stride = 0 }
local respawnAt
local safe = nil -- { pos, face }: the last firm footing in the city
local heading = nil -- the trial the guide line leads to
local lastTrial -- what T runs again while roaming
local saidAt -- the marker the prompt is for

local hands = Hands.new()
local watchFrameRate

-- A beam of light over the next checkpoint.
local beacon = Instance.new("Part")
beacon.Name = "Beacon"
beacon.Anchored, beacon.CanCollide, beacon.CanQuery, beacon.CanTouch = true, false, false, false
beacon.CastShadow = false
beacon.Material = Enum.Material.Neon
beacon.Transparency = 0.75
beacon.Shape = Enum.PartType.Cylinder
beacon.Size = Vector3.new(160, 1.6, 1.6)
beacon.Parent = workspace

local function roaming()
	return level == City
end

local function inCity()
	return level == City or level.city ~= nil
end

local function updateBeacon()
	if roaming() then
		beacon.Transparency = 1
		local plot = City.plotAt(motor.pos)
		local got = 0
		for _ in view and view.profile.sparks[tostring(City.id)] or {} do
			got += 1
		end
		Hud.progress(string.format("%s   sparks %d / %d", if plot then City.Districts[plot.district].name else "Over the avenue", got, #City.sparks))
		return
	end
	beacon.Transparency = 0.75
	local nextPoint = level.checkpoints[checkpoint + 1]
	beacon.Color = if nextPoint then Hud.Colors.mint else Hud.Colors.copper
	local pos = if nextPoint then nextPoint.pos else level.goal
	beacon.CFrame = CFrame.new(pos + Vector3.new(0, 80, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	Hud.progress(string.format((if practice then "Practice: " else "") .. "%s   %d / %d", level.name, checkpoint - 1, #level.checkpoints))
end

local function place()
	local cp = if inCity() then safe else level.checkpoints[checkpoint]
	motor:reset(cp.pos + Vector3.new(0, 0.1, 0))
	flow:event("dead")
	previous, lag, respawnAt = motor.pos, 0, nil
	cam.roll, cam.dip, cam.dipVel = 0, 0, 0
	Controls.clear()
	Look.face(cp.face)
	if not roaming() then
		Hud.hint(level.checkpoints[checkpoint].hint)
	end
	Hud.blink()
end

local function ask(name, ...)
	local folder = remotes
	if not folder then
		return nil
	end
	local ok, result = pcall(folder[name].InvokeServer, folder[name], ...)
	return if ok then result else nil
end

local function setView(new)
	if new then
		view = new
		Menu.profile(view)
		hands:dress(Progress.outfit(view.profile.outfit))
		Roam.set(view.profile)
	end
end

local function fetchGhost(id, thisRun)
	Ghost.set(nil, level.origin)
	splits = {}
	if ghostMode == "off" then
		return
	end
	task.spawn(function()
		local text = ask("GetGhost", id, ghostMode)
		if text and runId == thisRun then
			Ghost.set(text, level.origin)
			if Ghost.points then
				local targets = {}
				for i, cp in level.checkpoints do
					targets[i] = cp.pos - level.origin
				end
				splits = Track.splits(Ghost.points, targets, Levels.reached)
			end
		end
	end)
end

local function leaveRace()
	if race then
		race = nil
		remotes.Race:FireServer("leave")
	end
	Hud.countdown(nil)
end

local function startCourse(id, newRace)
	if loading then
		return
	end
	if not newRace then
		leaveRace()
	end
	loading = true
	playing = false
	Menu.hide()
	local was = level
	local new = Runs.byId[id]
	-- Starting a trial where the runner stands needs no loading screen.
	if not (new.city and inCity() and (motor.pos - new.origin).Magnitude < 60) then
		Hud.loading("Loading " .. new.name)
	end
	Graphics.load(new, new.checkpoints[1].pos)
	Hud.loading(nil)
	loading = false
	level, motor = new, motors[id]
	if new.city then
		safe, lastTrial, heading = new.checkpoints[1], id, nil
	end
	Roam.show(new.city ~= nil, true)
	Hud.prompt(nil)
	Hud.card(nil)
	saidAt = nil
	checkpoint, clock, started = 1, 0, false
	practice, offset = false, 0
	race = newRace
	flow = Flow.new()
	path = {}
	runId += 1
	Hud.teach = view == nil or view.profile.runs < 3
	Hud.split(nil)
	if not new.city then
		Sparks.set(level, view and view.profile.sparks[tostring(id)])
	elseif was ~= City and not was.city then
		Sparks.set(City, view and view.profile.sparks[tostring(City.id)])
	end
	fetchGhost(id, runId)
	playing = true
	hands:show(true)
	Hud.show(true)
	Controls.show(true)
	updateBeacon()
	place()
end

-- Free roam, from `spot` ({ pos, face }) or wherever the runner last stood.
local function startRoam(spot)
	if loading then
		return
	end
	leaveRace()
	local was = inCity()
	loading, playing = true, false
	Menu.hide()
	spot = spot or safe or { pos = City.hideouts[1].pos, face = Vector3.new(0, 0, -1) }
	if not was or not safe or (spot.pos - safe.pos).Magnitude > 80 then
		Hud.loading("Out into the city")
	end
	Graphics.load(City, spot.pos)
	Hud.loading(nil)
	loading = false
	level, motor, safe = City, motors[City.id], spot
	practice, offset, started, clock = false, nil, false, 0
	flow, path = Flow.new(), {}
	runId += 1
	saidAt = nil
	Hud.teach = view == nil or view.profile.runs < 3
	Hud.split(nil)
	Hud.card(nil)
	if not was then
		Sparks.set(City, view and view.profile.sparks[tostring(City.id)])
	end
	Ghost.set(nil, City.origin)
	Roam.show(true, false)
	playing = true
	hands:show(true)
	Hud.show(true)
	Controls.show(true)
	updateBeacon()
	place()
	heading = heading or Roam.suggest(spot.pos, view and view.profile)
	Hud.hint(if heading then "The orange line leads to " .. heading.name .. ". Go your own way any time." else "Every trial is gold. The city is yours.")
end

local function stopPlaying()
	playing = false
	hands:show(false)
	Hud.show(false)
	Controls.show(false)
	Ghost.hide()
end

local function openMenu()
	stopPlaying()
	leaveRace()
	Menu.here(if inCity() then motor.pos else nil)
	Menu.show()
end

local function finish()
	local time, id, thisRun, before = clock, level.id, runId, view and view.profile
	local medal = not practice and Progress.medal(level, time) or nil
	local line = Hud.format(time) .. (if medal then "   " .. medal .. " medal" else "")
	local color = if medal then Hud.Colors.medal[medal] else nil
	Audio.play("ping", 1)
	if practice then
		stopPlaying()
		Menu.practice(level, Hud.format(time))
		return
	end
	table.insert(path, motor.pos - level.origin)
	local report = {
		flow = flow.score,
		chain = flow.best,
		counts = flow.counts,
		-- Sent as a plain list, because remotes drop gaps in arrays.
		sparks = {},
		ghost = if #path <= Track.MaxSeconds * Track.Rate then Track.encode(path) else nil,
	}
	for i = 1, #level.sparks do
		report.sparks[i] = Sparks.taken[i] == true
	end
	race = nil
	if level.city then
		-- No menu: the runner just carries on from the finish.
		local aim = if not medal then "bronze" elseif medal == "bronze" then "silver" elseif medal == "silver" then "gold" else nil
		local trial = level
		local words = if aim then string.format("%.2fs away from %s. ", time - trial.medals[aim], aim) else ""
		level, offset = City, nil
		Ghost.hide()
		Hud.split(nil)
		Roam.show(true, false)
		updateBeacon()
		words = line .. "\n" .. words .. (if UserInputService.KeyboardEnabled then "T runs it again." else "RESTART runs it again.")
		Hud.card(trial.name, words, color)
		task.spawn(function()
			local result = ask("FinishRun", id, time, report)
			setView(result)
			if runId ~= thisRun then
				return
			elseif not result then
				Hud.card(trial.name, words .. "\n\nThis run was not recorded.", color)
				return
			end
			local rows = { words, "" }
			for _, e in result.earned do
				table.insert(rows, string.format("+%d  %s", e[2], e[1]))
			end
			if result.isBest and result.previous then
				table.insert(rows, 2, string.format("New best, by %.2fs.", result.previous - time))
			elseif not result.isBest then
				table.insert(rows, 2, "Your best is " .. Hud.format(result.profile.bests[tostring(id)]) .. ".")
			end
			Hud.card(trial.name, table.concat(rows, "\n"), color)
			heading = Roam.suggest(motor.pos, result.profile)
		end)
		return
	end
	stopPlaying()
	Menu.result(level, time, line, color)
	task.spawn(function()
		local result = ask("FinishRun", id, time, report)
		local here = not playing and not loading and runId == thisRun
		if not result then
			if here then
				Menu.say(line .. "   (run not recorded)", color)
			end
			return
		end
		setView(result)
		if here then
			local extra = if result.place
				then "   place " .. result.place .. " in the race"
				elseif result.isBest then (if result.previous then string.format("   new best, by %.2fs", result.previous - time) else "   first time set")
				else "   best " .. Hud.format(result.profile.bests[tostring(id)])
			Menu.say(line .. extra, color)
			Menu.earned(result, before)
		end
	end)
end

-- Things the city itself keeps track of, roaming or in a trial.
local function pickUp(kind, i, words)
	Audio.play("ping", 2)
	Hud.hint(words)
	task.spawn(function()
		local result = ask("Found", kind, i)
		if not result then
			Hud.hint("That could not be saved. Come back for it later.")
			return
		end
		setView(result)
		if result.xp then
			Hud.hint(string.format("%s  +%d XP", words, result.xp))
		end
		if roaming() then
			updateBeacon()
		end
	end)
end

local asked = {} -- hideouts reported this session
local function checkCity()
	if motor.state == "Ground" then
		local plot = City.plotAt(motor.pos)
		-- Well clear of the edge, so a respawn is never a fall.
		if plot and math.abs(motor.pos.X - plot.x) < plot.hx - 4 and math.abs(motor.pos.Z - plot.z) < plot.hz - 4 then
			local way = Vector3.new(motor.vel.X, 0, motor.vel.Z)
			if plot ~= safe.plot and roaming() then
				task.defer(updateBeacon)
			end
			safe = { pos = motor.pos, face = if way.Magnitude > 5 then way.Unit else Look.forward(), plot = plot }
		end
	end
	local touched, fresh, i = Sparks.check(motor.pos)
	if touched and fresh then
		pickUp("spark", i, "Spark found.")
	end
	local kind, item = Roam.at(motor.pos)
	if kind == "hideout" and view and not view.profile.hideouts[tostring(item.id)] and not asked[item.id] then
		asked[item.id] = true
		pickUp("hideout", item.id, item.name .. " found. Travel here from the map any time.")
	end
	if not roaming() then
		return
	end
	if item ~= saidAt then
		saidAt = item
		local how = if UserInputService.KeyboardEnabled then "E   " else ""
		Hud.prompt(if kind == "trial" then how .. "Start " .. item.name .. ": gold " .. Hud.format(item.medals.gold)
			elseif kind == "hideout" then how .. "Open the map"
			else nil)
	end
end

local function checkCourse()
	if inCity() then
		checkCity()
	end
	if roaming() then
		return
	end
	-- A course may be cut short; a trial's gates are touched one by one.
	for i = if level.city then math.min(checkpoint + 1, #level.checkpoints) else #level.checkpoints, checkpoint + 1, -1 do
		local cp = level.checkpoints[i]
		if Levels.reached(motor.pos, cp.pos) then
			checkpoint = i
			Audio.play("ping", 1.4)
			if splits[i] and offset then
				Hud.split(clock + offset - splits[i])
			end
			Hud.hint(cp.hint)
			updateBeacon()
			break
		end
	end
	local touched, fresh
	if not level.city then
		touched, fresh = Sparks.check(motor.pos)
	end
	if touched then
		Audio.play("ping", 2)
		Hud.hint(if fresh and practice then "Spark found, but practice doesn't keep it. Get it in a full run."
			elseif fresh then "Spark found. Finish the run to keep it." else "You already have this spark.")
	end
	if Levels.reached(motor.pos, level.goal) and (checkpoint == #level.checkpoints or not level.city) then
		finish()
	end
end

local told = {} -- how a pipe or a line works, the first time each is used
local TELL = {
	pipe = "Forward climbs, JUMP pulls up faster, SLIDE drops. Look sideways or away and JUMP to leap off.",
	zip = "Washing lines run both ways. JUMP lets go.",
}
local function onEvent(name)
	Audio.event(name)
	if TELL[name] and not told[name] then
		told[name] = true
		Hud.hint(TELL[name])
	end
	local points, move = flow:event(name)
	if points then
		Hud.move(points, move)
	end
	if name == "land" then
		cam.dipVel -= 5
	elseif name == "roll" then
		cam.dipVel -= 22
	elseif name == "hardland" then
		cam.dipVel -= 26
	elseif name == "vault" or name == "mantle" then
		cam.dipVel -= 6
	elseif name == "dead" then
		respawnAt = os.clock() + 0.45
	end
end

-- Back to the last checkpoint with the timer at zero. From the first one that is a
-- fresh run; from a later one it is practice, as its time covers only part of the course.
Controls.onRespawn = function()
	if not playing then
		return
	elseif roaming() then
		place()
	elseif level.city then
		task.spawn(startCourse, level.id) -- a trial is short enough to take from the top
	elseif race then
		place() -- everyone in a race shares one clock
	elseif checkpoint == 1 then
		task.spawn(startCourse, level.id)
	else
		practice, offset = true, splits[checkpoint]
		clock, started = 0, false
		flow, path = Flow.new(), {}
		Hud.split(nil)
		updateBeacon()
		place()
		Hud.hint("Timer reset: practising from here. Press T for a full run that counts.")
	end
end
Controls.onRestart = function()
	if playing and roaming() then
		if lastTrial then
			task.spawn(startCourse, lastTrial)
		end
	elseif playing then
		if race then
			Hud.hint("No restarts in a race. Use the last checkpoint instead.")
		else
			task.spawn(startCourse, level.id)
		end
	end
end
Controls.onRace = function()
	if not loading and not race and remotes then
		remotes.Race:FireServer("join")
	end
end
Controls.onUse = function()
	if playing and roaming() then
		local kind, item = Roam.at(motor.pos)
		if kind == "trial" then
			task.spawn(startCourse, item.id)
		elseif kind == "hideout" then
			openMenu()
		end
	end
end
Controls.onMenu = function()
	if playing then
		openMenu()
	end
end

-- Graphics quality: chosen in the menu, and lowered by itself if it runs badly.
local slow, autoTier = 0, true
local function setTier(tier)
	Graphics.setTier(tier)
	Menu.setTier(Graphics.tierNames[tier])
end

watchFrameRate = function(dt)
	if not autoTier or not playing or Graphics.tier == 1 then
		slow = 0
		return
	end
	-- Three seconds under about 38 frames a second, allowing for the odd hitch.
	slow = math.max(slow + (if dt > 1 / 38 then math.min(dt, 0.1) else -dt), 0)
	if slow > 3 then
		slow = 0
		setTier(Graphics.tier - 1)
		Hud.hint("Graphics lowered to " .. Graphics.tierNames[Graphics.tier] .. " to keep things smooth. Change it in the menu.")
	end
end

RunService:BindToRenderStep("Runner", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	Look.update(dt, playing)
	local look = Look.forward()

	if playing then
		local input = Controls.read(look)
		if race then
			-- Everyone is held on the line until the server's start time.
			local left = race.startAt - workspace:GetServerTimeNow()
			if left > 0 then
				input.move, input.jump, input.crouch, input.sprint = Vector3.zero, false, false, false
				input.jumpPressed, input.crouchPressed, input.turnPressed = false, false, false
				Hud.countdown(tostring(math.ceil(left)))
			elseif not started then
				started = true
				clock = -left -- a late arrival starts behind
				-- The recording has to line up with the clock.
				for _ = 1, math.floor(clock * Track.Rate) do
					table.insert(path, motor.pos - level.origin)
				end
				Hud.countdown("GO")
				Audio.play("ping", 1.6)
				task.delay(0.8, Hud.countdown, nil)
			end
		elseif not started and not roaming() and (input.move.Magnitude > 0.1 or input.jumpPressed) then
			started = true
			if remotes and not practice then
				remotes.StartRun:FireServer(level.id)
			end
		end
		if input.turnPressed then
			Look.turn()
		end
		lag = math.min(lag + dt, 0.1)
		while lag >= STEP and playing do
			previous = motor.pos
			if started then
				if clock * Track.Rate >= #path and #path < Track.MaxSeconds * Track.Rate + 1 then
					table.insert(path, motor.pos - level.origin)
				end
				clock += STEP
			end
			motor:step(STEP, input)
			flow:update(STEP, motor.state)
			lag -= STEP
			input.jumpPressed, input.crouchPressed, input.turnPressed = false, false, false
			for _, name in motor.events do
				onEvent(name)
			end
			table.clear(motor.events)
			checkCourse()
		end
		-- Keep presses that arrived on a frame too short for a step.
		if input.jumpPressed then
			motor.jumpBuffer = Motor.Tuning.jumpBuffer
		end
		if input.crouchPressed then
			motor.rollBuffer = Motor.Tuning.rollWindow
		end
		if input.turnPressed then
			motor.turning = 0.3
		end
		if respawnAt and os.clock() >= respawnAt then
			place()
			look = Look.forward()
		end
		if playing then
			Hud.update(if roaming() then nil else clock, motor, flow)
			if inCity() then
				local gate = if roaming() then heading and heading.nodes[1] else level.nodes[checkpoint + 1]
				Roam.update(motor.pos, motor.state == "Ground", gate)
			end
			Ghost.update(if offset then clock + offset else math.huge, dt)
			Sparks.update(os.clock())
		end
	end

	if loading then
		return
	end
	local pos = previous:Lerp(motor.pos, math.clamp(lag / STEP, 0, 1))
	if body then
		body:update(motor, pos, look)
	end
	Audio.update(motor, playing)

	-- Camera
	local speed = motor:speed()
	local ease = 1 - math.exp(-10 * dt)
	local roll = if motor.state == "WallRun" then motor.wallSide * 0.2 elseif motor.state == "Slide" then 0.06 else 0
	cam.roll += ((if cam.sway then roll else 0) - cam.roll) * ease
	cam.eye += ((if motor.low then 1.9 else 4.5) - cam.eye) * ease
	local wanted = BASE_FOV + (FAST_FOV - BASE_FOV) * math.clamp((motor.vel.Magnitude - 20) / 35, 0, 1)
	cam.fov += ((if cam.sway then wanted else BASE_FOV) - cam.fov) * (1 - math.exp(-5 * dt))
	-- Damped spring for landings; small steps keep it stable at low frame rates.
	local left = math.min(dt, 0.1)
	while left > 0 do
		local h = math.min(left, STEP)
		cam.dipVel += (-160 * cam.dip - 20 * cam.dipVel) * h
		cam.dip += cam.dipVel * h
		left -= h
	end
	-- One stride drives footsteps, arms and head bob together: a foot lands each time
	-- it passes a multiple of pi.
	local bob, lean = 0, 0
	if playing and (motor.state == "Ground" or motor.state == "WallRun") and speed > 2 then
		local was = cam.stride // math.pi
		cam.stride += dt * math.clamp(speed * 0.34, 4, 14)
		if cam.stride // math.pi ~= was then
			Audio.foot(speed, motor.state == "WallRun")
		end
		if cam.sway then
			local effort = math.clamp(speed / 40, 0, 1)
			bob = -math.cos(cam.stride * 2) * 0.09 * effort
			lean = math.cos(cam.stride) * 0.007 * effort
		end
	end
	local eye = pos + Vector3.new(0, cam.eye + bob + (if cam.sway then cam.dip else 0), 0)
	camera.CFrame = CFrame.new(eye) * Look.rotation() * CFrame.Angles(0, 0, cam.roll + lean)
	camera.Focus = CFrame.new(eye)
	camera.FieldOfView = cam.fov
	if not playing then
		-- Behind the menu, drift over the course like a survey drone.
		local t = os.clock()
		if inCity() then
			-- High over wherever the runner stopped.
			local a = t * 0.03
			eye = motor.pos + Vector3.new(50 * math.sin(a), 62, 50 * math.cos(a))
			camera.CFrame = CFrame.lookAt(eye, eye + Vector3.new(-math.sin(a + 0.5), -0.35, -math.cos(a + 0.5)))
		else
			local far = level.goal.Z - level.origin.Z
			local a = 0.45 + 0.4 * math.sin(t * 0.035)
			eye = level.origin + Vector3.new(14 * math.sin(t * 0.09), 52 + 5 * math.sin(t * 0.13), far * a)
			camera.CFrame = CFrame.lookAt(eye, eye + Vector3.new(0.35 * math.sin(t * 0.06), -0.22, -1))
		end
		camera.Focus = CFrame.new(eye)
		camera.FieldOfView = 70
	end
	Graphics.update(dt, eye, camera.CFrame.LookVector, if playing then motor.vel else Vector3.zero, if inCity() then City.origin else level.origin, motor.world)
	watchFrameRate(dt)
	if playing then
		hands:update(dt, camera.CFrame, motor, cam.stride, pos)
	end
end)

local function onCharacter(character)
	body = nil
	body = Body.new(character)
end

Audio.start()
Graphics.start(if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 1 else 3)
Graphics.Sky.onThunder = function()
	Audio.play("thunder", 0.22)
end
Controls.start()
Look.start()
Roam.start()
Hud.start(function()
	Controls.onRace()
end, function()
	Controls.onUse()
end)
Menu.start(Runs, {
	pick = startCourse,
	roam = function()
		startRoam()
	end,
	guide = function(trial)
		heading = trial
		startRoam()
	end,
	travel = function(hideout)
		if view and view.profile.hideouts[tostring(hideout.id)] then
			startRoam({ pos = hideout.pos, face = Vector3.new(0, 0, -1) })
		else
			Menu.say("You have to find " .. hideout.name .. " on foot first. It is marked H on the map.")
		end
	end,
	line = function(on)
		Roam.line = on
	end,
	race = function()
		if not remotes then
			return
		end
		Menu.say("Waiting for another runner to join. Anyone in this server can.")
		Controls.onRace()
	end,
	invite = function()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		else
			Menu.say("Invites are not available here. They work once the game is published.")
		end
	end,
	wear = function(id)
		setView(ask("Wear", id))
	end,
	board = function(id)
		return ask("GetBoard", id)
	end,
	ghost = function(i)
		ghostMode = ({ "mine", "top", "off" })[i]
	end,
	invitations = function(on)
		invitations = on
		if not on then
			Hud.banner(nil)
		end
	end,
	sensitivity = function(scale)
		Look.sensitivity = scale
	end,
	sway = function(on)
		cam.sway = on
	end,
	lightning = function(on)
		Graphics.Sky.lightning = on
	end,
	graphics = function()
		autoTier = false
		setTier(Graphics.tier % 3 + 1)
	end,
})
Menu.setTier(Graphics.tierNames[Graphics.tier])
motor:reset(level.checkpoints[1].pos)
previous = motor.pos

local function onRaceEvent(kind, info)
	if kind == "open" then
		invited = { level = info.level, closesAt = info.closesAt, joined = false }
		local mine = invited
		task.spawn(function()
			while invited == mine do
				local left = math.max(math.ceil(mine.closesAt - workspace:GetServerTimeNow()), 0)
				local name = Levels[mine.level].name
				if mine.joined then
					Hud.banner(string.format("In the %s race. %d joined, starts in %ds", name, mine.joined, left))
				elseif invitations then
					local how = if UserInputService.KeyboardEnabled then "press J" else "tap here"
					Hud.banner(string.format("Race on %s: %s to join (%ds)", name, how, left))
				end
				task.wait(0.25)
			end
		end)
	elseif kind == "joined" and invited then
		invited.joined = info
	elseif kind == "closed" then
		invited = nil
		Hud.banner(nil)
	elseif kind == "cancel" then
		if playing then
			Hud.hint(info)
		else
			Menu.say(info)
		end
	elseif kind == "grid" then
		while loading do
			task.wait()
		end
		startCourse(info.level, { startAt = info.startAt })
	elseif kind == "placed" then
		local words = string.format("%s finished in place %d, %s", info.name, info.place, Hud.format(info.time))
		if playing then
			Hud.hint(words)
		end
	elseif kind == "over" and race then
		race = nil
		Hud.hint("The race is over. Press T for a fresh run.")
	end
end

Hud.loading("Building the city")
task.spawn(function()
	remotes = ReplicatedStorage:WaitForChild("Remotes")
	remotes.Race.OnClientEvent:Connect(onRaceEvent)
	setView(ask("GetProfile"))
end)
task.spawn(function()
	local deadline = os.clock() + 4
	while not view and os.clock() < deadline do
		task.wait()
	end
	-- Someone new goes straight onto the first roof; the menu can wait. Everyone else
	-- comes back to the city.
	local new = view and view.profile.runs == 0
	if view and not new then
		level, motor = City, motors[City.id]
		safe = { pos = City.hideouts[1].pos, face = Vector3.new(0, 0, -1) }
		motor:reset(safe.pos)
		previous = motor.pos
		Sparks.set(City, view.profile.sparks[tostring(City.id)])
	end
	Graphics.load(level, motor.pos)
	loading = false
	Hud.loading(nil)
	if new then
		startCourse(1)
	else
		openMenu()
	end
end)
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end
