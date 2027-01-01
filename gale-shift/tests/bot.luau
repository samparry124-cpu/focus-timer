-- The scripted runner: turns a course's route into input, one step at a time.
local Vector3 = require("@lune/roblox").Vector3

local DT = 1 / 120
local Bot = {}
Bot.__index = Bot

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

function Bot.new(level, from, noSprint)
	return setmetatable({
		route = level.route,
		-- A checkpoint start skips the waypoints that lie before it.
		i = if from > 1 then level.resume[from] else 1,
		look = level.checkpoints[from].face,
		hold = 0,
		turned = 0,
		noSprint = noSprint,
	}, Bot)
end

-- Nil once the route has run out. `note` is called as waypoints are passed.
function Bot:input(m, note)
	local wp = self.route[self.i]
	if not wp then
		return nil
	end
	-- A wall-run can carry the runner past a foothold to one further up.
	if wp.step and m.state == "Ground" then
		for j = self.i + 1, math.min(self.i + 3, #self.route) do
			local later = self.route[j]
			if later.step and math.abs(later.pos.Y - m.pos.Y) < 1 and flat(later.pos - m.pos).Magnitude < 7 then
				self.i, wp = j, later
			end
		end
		-- Fell short of it: jump again from here.
		local off = flat(wp.pos - m.pos).Magnitude
		if wp.pos.Y - m.pos.Y > 4 and off < 9 and off > 5 and self.hold <= 0 then
			self.look = flat(wp.pos - m.pos).Unit
			self.hold, self.holdKey = 0.4, "jump"
			return { jumpPressed = true, crouchPressed = false, turnPressed = false, look = self.look, move = self.look, sprint = false, jump = true }
		end
	end
	local input = { jumpPressed = false, crouchPressed = false, turnPressed = false }
	local function press(key, hold)
		input[key .. "Pressed"], self.hold, self.holdKey = true, hold, key
		self.i += 1
	end
	local to = flat(wp.pos - m.pos)
	if wp.act == "rise" and self.rising then
		-- Ride the air straight up, and only then move on.
		input.look, input.move, input.sprint, input.jump = self.look, Vector3.new(), false, true
		if m.pos.Y > wp.pos.Y then
			self.rising = false
			self.i += 1
		end
		return input
	end
	if self.turned > 0 then
		self.turned -= DT
		if self.turned <= 0 then
			press("jump", 0.4)
		end
	else
		if wp.act == "turnjump" then
			-- Face the wall squarely, as a player would, whatever the drift.
			self.look = flat(wp.pos - self.route[self.i - 1].pos).Unit
		elseif to.Magnitude > 0.5 then
			self.look = to.Unit
		end
		local near = to.Magnitude < (wp.radius or if wp.act == "turnjump" then 4 else 1.2)
		if wp.act == "roll" then
			-- Timed by the fall, as a player would.
			near = m.state == "Air" and m.vel.Y < -52
		end
		if near and (not wp.wait or m.state == wp.wait) then
			if wp.act == "turnjump" then
				-- Keep climbing for a moment, then turn and leap.
				if m.vel.Y < 12 then
					input.turnPressed, self.turned = true, 0.2
					self.look = flat(self.route[self.i + 1].pos - m.pos).Unit
				end
			else
				if note then
					note(self.i, wp)
				end
				if wp.act == "jump" then
					press("jump", 0.4)
				elseif wp.act == "rise" then
					press("jump", 0.4)
					self.i -= 1
					self.rising = true
				elseif wp.act == "slide" or wp.act == "roll" then
					press("crouch", wp.hold)
				else
					self.i += 1
				end
			end
		end
	end
	self.hold = math.max(self.hold - DT, 0)
	input.look, input.move, input.sprint = self.look, self.look, not self.noSprint
	input.jump = self.holdKey == "jump" and self.hold > 0
	input.crouch = self.holdKey == "crouch" and self.hold > 0
	return input
end

return Bot
