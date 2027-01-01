-- First-person free-running controller. Call step(dt, input) at a fixed rate.
-- input = { move, look (horizontal Vector3s), sprint, jump, jumpPressed, crouch, crouchPressed, turnPressed }
-- `pos` is the runner's feet. `events` collects names for sound, camera and animation.

local World = require(script.Parent.World)

local Motor = {}
Motor.__index = Motor

-- Distances in studs, times in seconds.
local T = {
	gravity = 100,
	shortHopGravity = 60, -- extra gravity when jump is let go early
	jump = 38,
	coyote = 0.12,
	jumpBuffer = 0.14,

	runSpeed = 26,
	maxSpeed = 42, -- only while sprinting
	launchAccel = 90,
	sprintAccel = 30,
	coast = 14, -- how gently extra speed fades when the sprint ends

	sprintTime = 5, -- seconds of sprint in a full stamina bar
	restTime = 4, -- seconds to refill it
	restDelay = 0.5,
	recovered = 0.3, -- after running dry, sprint comes back at this level

	brake = 80,
	turnRate = 12,
	airAccel = 45,
	crouchSpeed = 11,

	radius = 0.95,
	stepHeight = 1.2,
	crouchStep = 0.6,
	vaultReach = 4.3,
	ledgeReach = 7.5,

	slideMin = 18,
	slideBoost = 4,
	slideFriction = 9,

	wallReach = 1.9,
	wallRunMin = 16,
	wallRunSpeed = 31,
	wallRunTime = 1.6,
	wallRunGravity = 22,
	wallJumpOut = 20,
	wallJumpUp = 36,

	climbSpeed = 30,
	climbGravity = 48,
	clingTime = 0.7,

	zipReach = 3,
	zipHang = 6,
	zipMax = 55,
	zipClimb = 36, -- the clip winds itself up a line that slopes the other way

	pipeReach = 2.9, -- from the runner's middle to the pipe
	pipeSide = 2.2,
	pipeHold = 1.5,
	pipeClimb = 22,
	pipeSurge = 38, -- each press of jump is a quick pull upwards
	pipeDown = 18,
	pipeSlide = 36,

	draftAccel = 260,
	draftMax = 42,

	rollFall = 62, -- landing faster than this needs a roll
	crashFall = 108, -- nobody walks away from this
	rollWindow = 0.45,
}
Motor.Tuning = T

local UP = Vector3.new(0, 1, 0)
local ZERO = Vector3.new(0, 0, 0)

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function unit(v)
	return if v.Magnitude > 1e-4 then v.Unit else ZERO
end

function Motor.new(boxes, zips, killY, pipes)
	local self = setmetatable({}, Motor)
	self.world = World.new(boxes)
	self.zips = zips or {}
	self.pipes = pipes or {}
	self.killY = killY or -math.huge
	self:reset(ZERO)
	return self
end

function Motor:reset(pos)
	self.pos, self.vel = pos, ZERO
	self.state, self.stateTime, self.time = "Air", 0, 0
	self.low, self.dead = false, false
	self.jumpBuffer, self.coyote, self.rollBuffer, self.stun = 0, 0, 0, 0
	self.wallBox, self.climbBox = nil, nil
	self.wallNormal, self.wallSide = ZERO, 0
	self.cling, self.clinging = 0, false
	self.zipCooldown, self.pipeCooldown, self.rising = 0, 0, false
	self.stamina, self.exhausted, self.sprinting, self.restIn = 1, false, false, 0
	self.events = {}
	self.near = {}
end

function Motor:emit(name)
	table.insert(self.events, name)
end

function Motor:set(state)
	if self.state ~= state then
		self.state, self.stateTime = state, 0
	end
end

function Motor:speed()
	return flat(self.vel).Magnitude
end

-- Body as a stack of spheres that floats one step above the feet.
local function spheres(low)
	if low then
		return { T.crouchStep + T.radius }
	end
	return { T.stepHeight + T.radius, 3.1, 4.05 }
end

function Motor:clear(pos, low)
	for _, y in spheres(low) do
		for _, b in self.near do
			if World.overlap(b, pos + UP * y, T.radius - 0.05) then
				return false
			end
		end
	end
	return true
end

function Motor:move(dt)
	self.pos += self.vel * dt
	for _ = 1, 3 do
		local hit = false
		for _, y in spheres(self.low) do
			for _, b in self.near do
				local depth, n = World.overlap(b, self.pos + UP * y, T.radius)
				if depth then
					hit = true
					-- Walkable surfaces are the ground ray's job; don't let them stop a run.
					self.pos += n * depth
					local into = self.vel:Dot(n)
					if into < 0 then
						self.vel -= n * into
					end
				end
			end
		end
		if not hit then
			break
		end
	end
end

-- Highest walkable surface under the feet, from `up` above them to `down` below.
function Motor:ground(up, down)
	local best
	local r = T.radius * 0.7
	for i = 0, 4 do
		local off = if i == 0
			then ZERO
			else Vector3.new(if i == 1 then r elseif i == 2 then -r else 0, 0, if i == 3 then r elseif i == 4 then -r else 0)
		local hit = World.ray(self.near, self.pos + off + UP * up, -UP, up + down)
		if hit and hit.normal.Y > 0.7 and (not best or hit.point.Y > best.point.Y) then
			best = hit
		end
	end
	return best
end

function Motor:tryStand()
	if self.low and self:clear(self.pos, false) then
		self.low = false
	end
	return not self.low
end

function Motor:resetWalls()
	self.wallBox, self.climbBox = nil, nil
	self.cling = T.clingTime
end

-- Look for a ledge just ahead whose top is within `reach` of the feet. `out` is how
-- much further off the wall than usual the runner is.
function Motor:tryLedge(dir, reach, out)
	if dir.Magnitude < 0.5 then
		return false
	end
	local probe = self.pos + dir * (T.radius + 0.9 + (out or 0))
	local hit, inside = World.ray(self.near, probe + UP * reach, -UP, reach - T.stepHeight)
	if inside or not hit or hit.normal.Y < 0.7 or hit.box.kind == "hoist" then
		return false
	end
	local to = Vector3.new(probe.X, hit.point.Y + 0.05, probe.Z) + dir * 0.3
	if not self:clear(to, false) then
		return false
	end
	local rise = to.Y - self.pos.Y
	local quick = rise <= T.vaultReach
	local speed = self:speed()
	self.mantle = {
		from = self.pos,
		to = to,
		time = math.clamp(rise / 22, 0.12, 0.34),
		exit = dir * (if quick then math.max(speed, 14) else 15),
	}
	self.low = false
	self.vel = dir * speed
	self:set("Mantle")
	self:emit(if quick then "vault" else "mantle")
	return true
end

function Motor:tryWallRun(input)
	local speed = self:speed()
	if speed < T.wallRunMin or input.move:Dot(input.look) < 0.3 or self.vel.Y < -35 then
		return false
	end
	local right = input.look:Cross(UP)
	for _, side in { 1, -1 } do
		local hit = World.ray(self.near, self.pos + UP * 3, right * side, T.radius + T.wallReach)
		if hit and math.abs(hit.normal.Y) < 0.2 and hit.box ~= self.wallBox then
			local n = unit(flat(hit.normal))
			local dir = unit(flat(self.vel))
			local along = dir - n * dir:Dot(n)
			if along.Magnitude > 0.6 and dir:Dot(n) < 0.35 then
				self.wallBox, self.wallNormal, self.wallSide = hit.box, n, side
				self.vel = along.Unit * math.max(speed, T.wallRunSpeed) + UP * math.clamp(self.vel.Y, 12, 18)
				self.climbBox = nil
				self:set("WallRun")
				self:emit("wallrun")
				return true
			end
		end
	end
	return false
end

function Motor:tryClimb(input)
	if input.move:Dot(input.look) < 0.3 or self.vel.Y < -45 then
		return false
	end
	local hit = World.ray(self.near, self.pos + UP * 3, input.look, T.radius + 1)
	if not hit or math.abs(hit.normal.Y) > 0.2 or hit.box == self.climbBox or hit.box.kind == "hoist" then
		return false
	end
	local n = unit(flat(hit.normal))
	if input.look:Dot(n) > -0.75 then
		return false
	end
	self.climbBox, self.wallNormal = hit.box, n
	self.wallBox = nil
	self.cling, self.clinging = T.clingTime, false
	self.vel = UP * math.max(self.vel.Y, T.climbSpeed)
	self:set("Climb")
	self:emit("climb")
	return true
end

-- A washing line hangs in a shallow curve. Where it is a fraction `k` of the way along.
function Motor.onLine(z, k)
	return z.a:Lerp(z.b, k) - UP * ((z.sag or 0) * 4 * k * (1 - k))
end

-- Lines can be ridden both ways: towards whichever end the runner is looking at.
function Motor:tryZip(input)
	if self.zipCooldown > 0 then
		return false
	end
	local hands = self.pos + UP * T.zipHang
	for _, z in self.zips do
		local ab = z.b - z.a
		local len = ab.Magnitude
		local k = math.clamp((hands - z.a):Dot(ab) / (len * len), 0, 1)
		if (Motor.onLine(z, k) - hands).Magnitude < T.zipReach then
			local facing = input.look:Dot(unit(flat(ab)))
			local way = if facing > 0 then 1 else -1
			local left = if way > 0 then (1 - k) * len else k * len
			if left > 6 and math.abs(facing) > 0.25 then
				self.zip = { line = z, way = way, len = len, k = k, speed = math.max(self.vel:Dot(ab / len) * way, 20) }
				self:resetWalls()
				self:set("Zip")
				self:emit("zip")
				return true
			end
		end
	end
	return false
end

-- A pipe is { foot, top, n }: its lowest point, the height it ends at, and the way out
-- from the wall it is fixed to.
-- On foot, only walking squarely into one takes hold of it.
function Motor:tryPipe(input, onFoot)
	if self.pipeCooldown > 0 then
		return false
	end
	local wish = unit(input.move)
	for _, p in self.pipes do
		local d = flat(p.foot - self.pos)
		if d.Magnitude < 4 and wish:Dot(p.n) < (if onFoot then -0.75 else -0.3) and self.pos.Y + 3 > p.foot.Y and self.pos.Y < p.top - 2 then
			local off = -d:Dot(p.n)
			if off > -0.5 and off < (if onFoot then 1.8 else T.pipeReach) and (d + p.n * off).Magnitude < (if onFoot then 1.2 else T.pipeSide) then
				self.pipe = p
				self:resetWalls()
				self.vel = UP * math.clamp(self.vel.Y, T.pipeClimb, T.pipeSurge)
				self:set("Pipe")
				self:emit("pipe")
				return true
			end
		end
	end
	return false
end

function Motor:jumpUp(vy)
	self.vel = flat(self.vel) + UP * vy
	self.jumpBuffer, self.coyote, self.rising = 0, 0, true
	self:set("Air")
	self:emit("jump")
end

function Motor:land(hit)
	local fall = -self.vel.Y
	self.pos = Vector3.new(self.pos.X, hit.point.Y, self.pos.Z)
	local speed = flat(self.vel)
	self:resetWalls()
	self:set("Ground")
	if fall > T.crashFall then
		self.dead = true
		self:emit("dead")
	elseif fall > T.rollFall then
		if self.rollBuffer > 0 then
			self:emit("roll")
		else
			speed *= 0.25
			self.stun = 0.45
			self:emit("hardland")
		end
	else
		self:emit("land")
	end
	self.vel = speed
end

-- Turn the horizontal velocity towards `wish` and return the new direction and alignment.
local function steer(dir, wish, k)
	if dir.Magnitude < 0.5 then
		return wish, 1
	end
	local align = dir:Dot(wish)
	local nd = unit(dir + wish * k)
	return if nd.Magnitude < 0.5 then wish else nd, align
end

function Motor:stepGround(dt, input)
	local wish = unit(input.move)
	local speed = self:speed()
	local dir = unit(flat(self.vel))

	if self.jumpBuffer > 0 and self:tryStand() then
		self:jumpUp(T.jump)
		self:stepAir(dt, input)
		return
	end
	if input.crouch and speed > T.slideMin and self.stun <= 0 then
		self.low = true
		self.vel = dir * math.min(speed + T.slideBoost, math.max(speed, T.maxSpeed + 4))
		self:set("Slide")
		self:emit("slide")
		return
	end
	if input.crouch then
		self.low = true
	else
		self:tryStand()
	end

	self.sprinting = input.sprint == true
		and not self.exhausted
		and not self.low
		and self.stun <= 0
		and wish:Dot(input.look) > 0.3
	local cap, slow = if self.sprinting then T.maxSpeed else T.runSpeed, T.coast
	if self.low then
		cap, slow = T.crouchSpeed, T.brake * 0.5
	elseif self.stun > 0 then
		cap, slow = 10, T.brake * 0.5
	elseif wish:Dot(input.look) < 0.3 then
		cap, slow = T.runSpeed * 0.8, T.brake * 0.5
	end
	if wish.Magnitude > 0.5 then
		local align = dir:Dot(wish)
		if align < -0.2 and speed > 6 then
			-- Reversing: plant the feet and stop first, so the turn stays on the spot.
			self.vel = dir * math.max(speed - T.brake * 2 * dt, 0)
			self:move(dt)
			self.vel = flat(self.vel)
			self:stick()
			return
		elseif align < -0.2 then
			-- Stopped: set off the new way. Steering alone can't turn exactly round.
			dir, align = wish, 1
		else
			dir, align = steer(dir, wish, T.turnRate * dt)
		end
		if align < 0.9 then
			speed = math.max(speed - (1 - align) * 50 * dt, 0)
		end
		if speed > cap then
			speed = math.max(speed - slow * dt, cap)
		else
			local accel = if speed < T.runSpeed then T.launchAccel else T.sprintAccel
			speed = math.min(speed + accel * dt, cap)
		end
	else
		speed = math.max(speed - T.brake * dt, 0)
	end
	self.vel = dir * speed

	if not self.low and wish.Magnitude > 0.5 and (self:tryPipe(input, true) or self:tryLedge(wish, T.vaultReach)) then
		return
	end
	self:move(dt)
	self.vel = flat(self.vel)
	self:stick()
end

-- Keep the feet on the surface, or start falling when it ends.
function Motor:stick()
	local hit = self:ground(T.stepHeight, T.stepHeight)
	if hit then
		self.pos = Vector3.new(self.pos.X, hit.point.Y, self.pos.Z)
		self.normal = hit.normal
		return true
	end
	self.coyote, self.rising = T.coyote, false
	self:set("Air")
	return false
end

function Motor:stepSlide(dt, input)
	local speed = self:speed()
	local dir = unit(flat(self.vel))
	if self.jumpBuffer > 0 and self:tryStand() then
		self:jumpUp(T.jump)
		return
	end
	if (not input.crouch and self:tryStand()) or speed < T.crouchSpeed then
		self:set("Ground")
		return
	end
	if input.move.Magnitude > 0.5 then
		dir = steer(dir, unit(input.move), 2 * dt)
	end
	local slope = flat(self.normal or UP)
	self.vel = dir * math.max(speed - T.slideFriction * dt, 0) + slope * T.gravity * 0.7 * dt
	if self:speed() > T.zipMax then
		self.vel = self.vel.Unit * T.zipMax
	end
	self:move(dt)
	self.vel = flat(self.vel)
	self:stick()
end

function Motor:stepAir(dt, input)
	self:tryStand()
	if self.jumpBuffer > 0 and self.coyote > 0 then
		self:jumpUp(T.jump)
	end
	local vy = self.vel.Y
	if self.world:inUpdraft(self.pos + UP * 2) then
		vy = math.min(vy + T.draftAccel * dt, math.max(vy, T.draftMax))
		self:resetWalls()
		self.rising = false
		if not self.drafting then
			self:emit("updraft")
		end
		self.drafting = true
	else
		self.drafting = false
		local g = T.gravity
		if self.rising and not input.jump and vy > 0 then
			g += T.shortHopGravity
		end
		vy -= g * dt
	end
	if vy <= 0 then
		self.rising = false
	end

	local h = flat(self.vel)
	local limit = math.max(h.Magnitude, T.runSpeed)
	h += unit(input.move) * T.airAccel * dt
	if h.Magnitude > limit then
		h = h.Unit * limit
	end
	self.vel = h + UP * vy

	if self:tryZip(input) then
		return
	end
	local wish = unit(input.move)
	if vy < 30 and wish:Dot(input.look) > 0.3 and self:tryLedge(wish, T.ledgeReach) then
		return
	end
	-- Not in the instant after a ledge grab, or the wall behind a narrow ledge would
	-- carry the runner straight off the end of it.
	if self:tryPipe(input) or self.coyote <= 0 and (self:tryWallRun(input) or self:tryClimb(input)) then
		return
	end

	local before = self.pos.Y
	self:move(dt)
	if self.vel.Y <= 0 then
		local hit = self:ground(T.stepHeight + math.max(before - self.pos.Y, 0), 0)
		if hit then
			self:land(hit)
		end
	end
end

function Motor:wallJump(input)
	local n = self.wallNormal
	local out
	if input.look:Dot(n) > 0.2 then
		-- Looking away from the wall: leap where the runner is looking.
		out = input.look * math.max(self:speed(), 30)
	else
		out = flat(self.vel) + n * T.wallJumpOut
	end
	self.vel = out
	self:jumpUp(T.wallJumpUp)
	self:emit("walljump")
end

function Motor:stepWallRun(dt, input)
	local n = self.wallNormal
	if self.jumpBuffer > 0 then
		self:wallJump(input)
		return
	end
	local hit = World.ray(self.near, self.pos + UP * 3, -n, T.radius + T.wallReach + 0.3)
	-- The side ray can find a wall a hair before the runner is level with it.
	local lost = not hit and self.stateTime > 0.1
	if lost or self.stateTime > T.wallRunTime or input.move.Magnitude < 0.3 or input.crouchPressed then
		self.coyote, self.rising = T.coyote, false
		self:set("Air")
		return
	end
	if self:tryLedge(unit(flat(self.vel)), T.ledgeReach) then
		return
	end
	-- Hold the runner a fixed distance from the wall.
	self.vel = Vector3.new(self.vel.X, self.vel.Y - T.wallRunGravity * dt, self.vel.Z)
	if hit then
		self.pos += n * (T.radius + 0.15 - hit.t) * math.min(12 * dt, 1)
	end
	local before = self.pos.Y
	self:move(dt)
	if self:speed() < T.wallRunMin * 0.5 then
		self:set("Air")
		return
	end
	if self.vel.Y <= 0 then
		local floor = self:ground(T.stepHeight + before - self.pos.Y, 0)
		if floor then
			self:land(floor)
		end
	end
end

function Motor:stepClimb(dt, input)
	local n = self.wallNormal
	if self.jumpBuffer > 0 then
		self:wallJump(input)
		return
	end
	if input.crouchPressed then
		self:set("Air")
		return
	end
	self.clinging = input.look:Dot(n) > 0.2 or self.turning > 0
	if self.clinging and self.cling > 0 then
		-- Turned round on the wall: hang on briefly to line up the leap.
		self.cling -= dt
		self.vel = ZERO
		return
	end
	self.vel = UP * (self.vel.Y - T.climbGravity * dt)
	if input.move.Magnitude > 0.3 and self:tryLedge(-n, T.ledgeReach) then
		return
	end
	local hit = World.ray(self.near, self.pos + UP * 3, -n, T.radius + 1.4)
	if not hit or self.vel.Y < -4 or self.clinging or input.move.Magnitude < 0.3 then
		self:set("Air")
		return
	end
	self:move(dt)
end

function Motor:stepMantle(dt)
	local m = self.mantle
	local a = math.min(self.stateTime / m.time, 1)
	local rise, across = 1 - (1 - a) ^ 2, a ^ 1.5
	self.pos = Vector3.new(
		m.from.X + (m.to.X - m.from.X) * across,
		m.from.Y + (m.to.Y - m.from.Y) * rise,
		m.from.Z + (m.to.Z - m.from.Z) * across
	)
	if a >= 1 then
		self.vel = m.exit
		self:resetWalls()
		self.coyote, self.rising = T.coyote, false
		self:set("Air")
	end
end

function Motor:leavePipe()
	self.pipeCooldown = 0.35
	self.coyote, self.rising = 0, false
	self:set("Air")
end

-- Forwards climbs, back climbs down, crouch slides down, and jump is a quick pull up.
-- Look along the wall or away from it and jump to leap that way.
function Motor:stepPipe(dt, input)
	local p = self.pipe
	local n, look = p.n, input.look
	local away = look:Dot(n)
	if self.jumpBuffer > 0 then
		local along = look - n * away
		if away > 0.2 then
			self.pipeCooldown, self.wallNormal = 0.35, n
			self.vel = ZERO
			self:wallJump(input)
			return
		elseif along.Magnitude > 0.6 then
			self.pipeCooldown = 0.35
			self.vel = along.Unit * 22 + n * 3
			self:jumpUp(T.jump)
			return
		end
		self.jumpBuffer = 0
		self.vel = UP * T.pipeSurge
	end
	local into = -unit(input.move):Dot(n)
	local vy = self.vel.Y
	if input.crouch then
		vy = -T.pipeSlide
	elseif away > 0.2 then
		vy = 0 -- turned round: hang on and line up the leap
	elseif into > 0.3 then
		vy = if vy > T.pipeClimb then math.max(vy - 50 * dt, T.pipeClimb) else math.min(vy + 150 * dt, T.pipeClimb)
		if self:tryLedge(-n, T.ledgeReach, T.pipeHold - 0.8) then
			return
		end
	else
		vy = if into < -0.3 then -T.pipeDown else 0
	end
	local y = self.pos.Y + vy * dt
	if y > p.top - 2.2 then
		y, vy = math.max(p.top - 2.2, self.pos.Y), 0
	end
	self.vel = UP * vy
	local at = flat(self.pos):Lerp(flat(p.foot) + n * T.pipeHold, math.min(14 * dt, 1))
	self.pos = at + UP * y
	if vy < 0 then
		local floor = self:ground(T.stepHeight, 0)
		if floor then
			self.pipeCooldown = 0.35
			self.vel = ZERO
			self:land(floor)
			return
		end
	end
	if y + 3 < p.foot.Y then
		self:leavePipe()
	end
end

function Motor:stepZip(dt)
	local z = self.zip
	local line = z.line
	local from = Motor.onLine(line, z.k)
	local slope = (line.b.Y - line.a.Y) / z.len * z.way
	local cap = T.zipMax + (T.zipClimb - T.zipMax) * math.clamp(slope * 3, 0, 1)
	z.speed = if z.speed > cap then math.max(z.speed - 60 * dt, cap) else math.min(z.speed + 35 * dt, cap)
	z.k = math.clamp(z.k + z.way * z.speed * dt / z.len, 0, 1)
	local at = Motor.onLine(line, z.k)
	self.vel = unit(at - from) * z.speed
	self.pos = at - UP * T.zipHang
	if self.jumpBuffer > 0 then
		self.zipCooldown = 0.5
		self:jumpUp(26)
	elseif z.k == 0 or z.k == 1 then
		self.zipCooldown = 0.5
		self.vel, self.coyote = unit(flat(line.b - line.a)) * z.way * math.min(z.speed, 42), 0
		self:set("Air")
	end
end

function Motor:updateStamina(dt)
	if self.sprinting then
		self.stamina = math.max(self.stamina - dt / T.sprintTime, 0)
		self.restIn = T.restDelay
		if self.stamina == 0 then
			self.exhausted = true
			self:emit("exhausted")
		end
	elseif self.restIn > 0 then
		self.restIn -= dt
	else
		self.stamina = math.min(self.stamina + dt / T.restTime, 1)
		if self.stamina >= T.recovered then
			self.exhausted = false
		end
	end
end

function Motor:step(dt, input)
	if self.dead then
		return
	end
	self.time += dt
	self.stateTime += dt
	for _, k in { "jumpBuffer", "coyote", "rollBuffer", "stun", "zipCooldown", "pipeCooldown" } do
		self[k] = math.max(self[k] - dt, 0)
	end
	self.turning = math.max((self.turning or 0) - dt, 0)
	if input.jumpPressed then
		self.jumpBuffer = T.jumpBuffer
	end
	if input.crouchPressed then
		self.rollBuffer = T.rollWindow
	end
	if input.turnPressed then
		self.turning = 0.3
	end
	self.near = self.world:near(self.pos + UP * 3, 10)
	self.sprinting = false
	self["step" .. self.state](self, dt, input)
	self:updateStamina(dt)
	if self.pos.Y < self.killY and not self.dead then
		self.dead = true
		self:emit("dead")
	end
end

return Motor
