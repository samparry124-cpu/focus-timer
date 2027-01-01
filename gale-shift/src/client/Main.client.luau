-- Runs the game on the client: input -> motor -> body, camera, HUD and course rules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Levels = require(Shared:WaitForChild("Levels"))
local Motor = require(Shared:WaitForChild("Motor"))
local Audio = require(script.Parent:WaitForChild("Audio"))
local Body = require(script.Parent:WaitForChild("Body"))
local Controls = require(script.Parent:WaitForChild("Controls"))
local Graphics = require(script.Parent:WaitForChild("Graphics"))
local Hands = require(script.Parent:WaitForChild("Hands"))
local Hud = require(script.Parent:WaitForChild("Hud"))

local player = Players.LocalPlayer
local STEP = 1 / 120
local BASE_FOV, FAST_FOV = 82, 100

local motors = {}
for _, level in ipairs(Levels) do
	motors[level.id] = Motor.new(level.boxes, level.zips, level.killY)
end

local level, motor = Levels[1], motors[1]
local body, remotes
local playing, loading = false, true -- nothing is drawn until the first city is ready
local checkpoint, clock, runId = 1, 0, 0
local bests = {}
local lag, previous = 0, Vector3.zero
local cam = { roll = 0, dip = 0, dipVel = 0, eye = 4.5, fov = BASE_FOV, turnLeft = 0, sway = true, bob = 0 }
local respawnAt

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

local function updateBeacon()
	local nextPoint = level.checkpoints[checkpoint + 1]
	beacon.Color = if nextPoint then Hud.Colors.mint else Hud.Colors.copper
	local pos = if nextPoint then nextPoint.pos else level.goal
	beacon.CFrame = CFrame.new(pos + Vector3.new(0, 80, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	Hud.progress(string.format("%s   %d / %d", level.name, checkpoint - 1, #level.checkpoints))
end

local function horizontal(v, fallback)
	local h = Vector3.new(v.X, 0, v.Z)
	return if h.Magnitude > 1e-3 then h.Unit else fallback
end

local function place()
	local cp = level.checkpoints[checkpoint]
	motor:reset(cp.pos + Vector3.new(0, 0.1, 0))
	previous, lag, respawnAt = motor.pos, 0, nil
	cam.roll, cam.dip, cam.dipVel, cam.turnLeft = 0, 0, 0, 0
	Controls.clear()
	-- The default camera keeps whatever direction it finds here.
	local camera = workspace.CurrentCamera
	local eye = cp.pos + Vector3.new(0, 4.5, 0)
	camera.CFrame = CFrame.lookAt(eye, eye + cp.face)
	Hud.hint(cp.hint)
	Hud.blink()
end

local function startCourse(id)
	if loading then
		return
	end
	loading = true
	playing = false
	Hud.loading("Loading " .. Levels[id].name)
	Graphics.load(Levels[id])
	Hud.loading(nil)
	loading = false
	level, motor = Levels[id], motors[id]
	checkpoint, clock = 1, 0
	runId += 1
	playing = true
	hands:show(true)
	Hud.hideMenu()
	updateBeacon()
	place()
	if remotes then
		remotes.StartRun:FireServer(id)
	end
end

local function openMenu(title, text, color)
	playing = false
	hands:show(false)
	Hud.showMenu(title, text, color)
end

local function finish()
	local time, id, thisRun = clock, level.id, runId
	local medal = Hud.medal(level, time)
	local line = Hud.format(time) .. (if medal then "   " .. medal .. " medal" else "")
	local color = if medal then Hud.Colors.medal[medal] else nil
	Audio.play("ping", 1)
	openMenu(level.name .. " clear", line, color)
	task.spawn(function()
		if not remotes then
			return
		end
		local ok, result = pcall(remotes.FinishRun.InvokeServer, remotes.FinishRun, id, time)
		if not ok or not result then
			if not playing and runId == thisRun then
				Hud.showMenu(level.name .. " clear", line .. "   (time not recorded)", color)
			end
			return
		end
		bests[tostring(id)] = result.best
		Hud.setBests(bests)
		if not playing and runId == thisRun then
			local extra = if result.isBest
				then (if result.previous then string.format("   new best, by %.2fs", result.previous - time) else "   first time set")
				else "   best " .. Hud.format(result.best)
			Hud.showMenu(level.name .. " clear", line .. extra, color)
		end
	end)
end

local function checkCourse()
	for i = #level.checkpoints, checkpoint + 1, -1 do
		local cp = level.checkpoints[i]
		if Levels.reached(motor.pos, cp.pos) then
			checkpoint = i
			Audio.play("ping", 1.4)
			Hud.hint(cp.hint)
			updateBeacon()
			break
		end
	end
	if Levels.reached(motor.pos, level.goal) then
		finish()
	end
end

local function onEvent(name)
	Audio.event(name)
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

Controls.onRespawn = function()
	if playing then
		place()
	end
end
Controls.onRestart = function()
	if playing then
		task.spawn(startCourse, level.id)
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
	Hud.setTier(Graphics.tierNames[tier])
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

-- Quick turn: rotate the camera before Roblox's camera script reads it.
RunService:BindToRenderStep("QuickTurn", Enum.RenderPriority.Camera.Value - 1, function(dt)
	if cam.turnLeft > 0 then
		local a = math.min(cam.turnLeft, math.pi * dt / 0.16)
		cam.turnLeft -= a
		local c = workspace.CurrentCamera
		c.CFrame = CFrame.new(c.CFrame.Position) * CFrame.Angles(0, a, 0) * c.CFrame.Rotation
	end
end)

local lastLook = Vector3.new(0, 0, -1)
RunService:BindToRenderStep("Runner", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	local look = horizontal(camera.CFrame.LookVector, lastLook)
	lastLook = look

	if playing then
		local input = Controls.read(look)
		if input.turnPressed and cam.turnLeft <= 0 then
			cam.turnLeft = math.pi
		end
		clock += dt
		lag = math.min(lag + dt, 0.1)
		while lag >= STEP and playing do
			previous = motor.pos
			motor:step(STEP, input)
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
			look = horizontal(camera.CFrame.LookVector, look)
		end
		Hud.update(clock, motor)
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
	local bob = 0
	if cam.sway and (motor.state == "Ground" or motor.state == "WallRun") then
		cam.bob += dt * math.clamp(speed * 0.34, 0, 14)
		bob = math.sin(cam.bob * 2) * 0.09 * math.clamp(speed / 40, 0, 1)
	end
	local eye = pos + Vector3.new(0, cam.eye + bob + (if cam.sway then cam.dip else 0), 0)
	local view = CFrame.lookAt(eye, eye + camera.CFrame.LookVector)
	camera.CFrame = view * CFrame.Angles(0, 0, cam.roll)
	camera.Focus = CFrame.new(eye)
	camera.FieldOfView = cam.fov
	if not playing then
		-- Behind the menu, drift over the course like a survey drone.
		local t = os.clock()
		local far = level.goal.Z - level.origin.Z
		local a = 0.45 + 0.4 * math.sin(t * 0.035)
		eye = level.origin + Vector3.new(14 * math.sin(t * 0.09), 52 + 5 * math.sin(t * 0.13), far * a)
		camera.CFrame = CFrame.lookAt(eye, eye + Vector3.new(0.35 * math.sin(t * 0.06), -0.22, -1))
		camera.Focus = CFrame.new(eye)
		camera.FieldOfView = 70
	end
	Graphics.update(dt, eye, camera.CFrame.LookVector, if playing then motor.vel else Vector3.zero, level.origin, motor.world)
	watchFrameRate(dt)
	if playing then
		hands:update(dt, camera.CFrame, motor)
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
Hud.start(Levels, {
	pick = startCourse,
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
Hud.setTier(Graphics.tierNames[Graphics.tier])
motor:reset(level.checkpoints[1].pos)
previous = motor.pos
Hud.loading("Building the city")
task.spawn(function()
	Graphics.load(level)
	loading = false
	Hud.loading(nil)
	openMenu()
end)
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

task.spawn(function()
	remotes = ReplicatedStorage:WaitForChild("Remotes")
	local ok, saved = pcall(remotes.GetBests.InvokeServer, remotes.GetBests)
	if ok and type(saved) == "table" then
		for k, v in saved do
			bests[k] = math.min(v, bests[k] or math.huge)
		end
		Hud.setBests(bests)
	end
end)
