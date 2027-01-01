-- The runner's arms in front of the camera: a robot's plated forearms,
-- jointed fingers, a wrist strip that shows stamina, and the anchor clip for washing lines.
local Hands = {}
Hands.__index = Hands

local JACKET = Color3.fromRGB(38, 42, 60)
local PANEL = Color3.fromRGB(74, 80, 102)
local GLOVE = Color3.fromRGB(26, 27, 36)
local PLATE = Color3.fromRGB(112, 118, 138)
local FRESH = Color3.fromRGB(38, 208, 255)
local SPENT = Color3.fromRGB(255, 48, 140)

local M = Enum.Material

local function piece(parent, size, color, material, shape)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Parent = parent
	return p
end

-- Everything is measured from the wrist, with the fingers along -Z and palm down.
local function buildArm(model, side)
	local cylinder = Enum.PartType.Cylinder
	local along = CFrame.Angles(0, math.pi / 2, 0)
	local arm = { side = side, offset = CFrame.new(side, -3, -1), curl = 0.5, fixed = {}, fingers = {} }
	local function fix(part, cf, tint)
		table.insert(arm.fixed, { part = part, cf = cf, tint = tint })
		return part
	end
	-- Forearm: two plated shells with a bare rod and pistons between them, then the elbow
	local shell, dark = "shell", PANEL
	fix(piece(model, Vector3.new(0.5, 0.36, 0.36), JACKET, M.Metal, cylinder), CFrame.new(0, 0, 0.45) * along, shell)
	fix(piece(model, Vector3.new(0.34, 0.16, 0.16), PLATE, M.Metal, cylinder), CFrame.new(0, 0, 0.83) * along)
	for _, x in { -0.13, 0.13 } do
		fix(piece(model, Vector3.new(0.4, 0.06, 0.06), PLATE, M.Metal, cylinder), CFrame.new(x, -0.02, 0.83) * along)
	end
	fix(piece(model, Vector3.new(0.7, 0.44, 0.44), JACKET, M.Metal, cylinder), CFrame.new(0, -0.01, 1.32) * along, shell)
	fix(piece(model, Vector3.new(0.46, 0.34, 0.34), dark, M.Metal, cylinder), CFrame.new(0, -0.02, 1.8))
	fix(piece(model, Vector3.new(0.48, 0.14, 0.14), FRESH, M.Neon, cylinder), CFrame.new(0, -0.02, 1.8), "accent")
	fix(piece(model, Vector3.new(0.08, 0.42, 0.42), dark, M.Metal, cylinder), CFrame.new(0, 0, 0.2) * along)
	fix(piece(model, Vector3.new(0.05, 0.47, 0.47), dark, M.Metal, cylinder), CFrame.new(0, -0.01, 1) * along)
	fix(piece(model, Vector3.new(0.2, 0.06, 0.5), dark, M.Metal), CFrame.new(0, 0.22, 1.32))
	fix(piece(model, Vector3.new(0.05, 0.03, 0.46), FRESH, M.Neon), CFrame.new(side * 0.15, 0.2, 1.32), "accent")
	-- Wrist display
	fix(piece(model, Vector3.new(0.3, 0.07, 0.34), GLOVE, M.Metal), CFrame.new(0, 0.2, 0.3))
	arm.strip = piece(model, Vector3.new(0.22, 0.02, 0.26), FRESH, M.Neon)
	-- Glove
	fix(piece(model, Vector3.new(0.36, 0.17, 0.36), GLOVE, M.Leather), CFrame.new(0, 0, -0.16))
	fix(piece(model, Vector3.new(0.3, 0.05, 0.2), PLATE, M.Metal), CFrame.new(0, 0.1, -0.12))
	fix(piece(model, Vector3.new(0.34, 0.08, 0.08), PLATE, M.Metal), CFrame.new(0, 0.07, -0.32))
	for i = 0, 3 do
		local long = if i == 1 or i == 2 then 0.2 else 0.17
		table.insert(arm.fingers, {
			base = CFrame.new(-0.135 + i * 0.09, 0.01, -0.34),
			lengths = { long, long * 0.8 },
			bend = 1,
			parts = {
				piece(model, Vector3.new(0.078, 0.09, long), GLOVE, M.Leather),
				piece(model, Vector3.new(0.072, 0.08, long * 0.8), GLOVE, M.Leather),
			},
		})
	end
	table.insert(arm.fingers, {
		base = CFrame.new(-side * 0.2, -0.02, -0.1) * CFrame.Angles(0, side * 0.7, 0),
		lengths = { 0.18, 0.14 },
		bend = 0.5,
		parts = {
			piece(model, Vector3.new(0.09, 0.1, 0.18), GLOVE, M.Leather),
			piece(model, Vector3.new(0.08, 0.09, 0.14), GLOVE, M.Leather),
		},
	})
	return arm
end

-- The anchor clip: a hook for the line and a grip bar, joined by a line that runs
-- over the shoulder. A second line goes back to the socket it is kept in.
local HANG = 6 -- the line's height above the feet; zipHang in Motor
local REACH, THROW = 0.14, 0.32 -- seconds: hand behind the back, then up to the line
local GRIP = CFrame.new(0.72, -1.12, -1.6)
local SHOULDER, SOCKET = Vector3.new(1.6, 0.2, -0.35), Vector3.new(0.5, -1.9, 0.7)

local function buildClip(model)
	local cylinder = Enum.PartType.Cylinder
	local clip = {
		bar = piece(model, Vector3.new(0.95, 0.11, 0.11), GLOVE, M.Metal, cylinder),
		hook = {
			{ part = piece(model, Vector3.new(0.12, 0.1, 0.7), PLATE, M.Metal), cf = CFrame.new(0, 0.16, 0) },
			{ part = piece(model, Vector3.new(0.12, 0.5, 0.1), PLATE, M.Metal), cf = CFrame.new(0, -0.08, 0.3) },
			{ part = piece(model, Vector3.new(0.12, 0.5, 0.1), PLATE, M.Metal), cf = CFrame.new(0, -0.08, -0.3) },
			{ part = piece(model, Vector3.new(0.14, 0.1, 0.7), FRESH, M.Neon), cf = CFrame.new(0, -0.34, 0) },
		},
		lines = {},
	}
	for i = 1, 3 do
		clip.lines[i] = piece(model, Vector3.new(0.05, 0.05, 1), PLATE, M.Metal)
	end
	return clip
end

local function stretch(part, a, b)
	local d = b - a
	part.Size = Vector3.new(0.05, 0.05, math.max(d.Magnitude, 0.05))
	-- Nudged so that a line straight up still has a sideways direction.
	part.CFrame = CFrame.lookAt((a + b) / 2, b + Vector3.new(0.001, 0, 0.001))
end

function Hands.new()
	local model = Instance.new("Model")
	model.Name = "Hands"
	local self = setmetatable({ model = model, arms = {} }, Hands)
	for _, side in { -1, 1 } do
		table.insert(self.arms, buildArm(model, side))
	end
	self.clip = buildClip(model)
	self:stow()
	model.Parent = workspace.CurrentCamera
	return self
end

-- One arm of a run. `swing` goes from -1 (elbow driven back, hand by the hip) to 1
-- (hand up in front of the chest). The elbow stays bent the whole way, and the hand
-- travels on an arc and crosses slightly inwards at the front.
local function pump(side, swing, effort)
	local f = (swing + 1) / 2
	local front = Vector3.new(side * 0.42, -0.95 + 0.4 * effort, -1.5 - 0.3 * effort)
	local middle = Vector3.new(side * 0.8, -1.3, -1.25)
	local back = Vector3.new(side * (0.92 + 0.08 * effort), -1.35 - 0.45 * effort, -1.05 + 0.5 * effort)
	local at = back:Lerp(middle, f):Lerp(middle:Lerp(front, f), f)
	-- Forearm tips up as the hand comes forward; palms face each other, thumbs up.
	local pitch = 0.1 + (0.35 + 0.6 * effort) * f
	return CFrame.new(at) * CFrame.Angles(pitch, side * (0.1 + 0.3 * f), -side * 1.15)
end

-- Where the wrist is relative to the camera, and how far the fingers are curled
-- (0 flat, 1 fist). side: -1 left, 1 right. A foot lands each time `stride` passes
-- a multiple of pi, which is when the arms are at the ends of their swing.
local function pose(motor, side, stride)
	local state, t = motor.state, motor.stateTime
	local swing = math.cos(stride) * side
	if state == "Ground" then
		local effort = math.clamp(motor:speed() / 40, 0, 1)
		local breath = 0.03 * math.sin(motor.time * 1.8)
		local rest = CFrame.new(side * 0.98, -1.42 + breath, -1.2) * CFrame.Angles(0.25, side * 0.2, -side * 0.5)
		-- Arms come up into the run as soon as the runner gets going.
		return rest:Lerp(pump(side, swing, effort), math.clamp(effort * 3, 0, 1)), 0.35 + 0.35 * effort
	elseif state == "Slide" then
		return CFrame.new(side * 1.2, if side > 0 then -0.75 else -1.15, -1.25) * CFrame.Angles(0.25, -side * 0.45, side * 0.35), 0.15
	elseif state == "WallRun" then
		if side == motor.wallSide then
			return CFrame.new(side * 1.2, -0.15 + 0.12 * swing, -1.45 - 0.15 * swing) * CFrame.Angles(0.9, -side * 0.7, side * 0.3), 0
		end
		return pump(side, swing, 0.8), 0.6
	elseif state == "Climb" then
		local reach = math.sin(t * 14 + (if side > 0 then math.pi else 0))
		return CFrame.new(side * 0.6, 0.05 + 0.45 * reach, -1.35) * CFrame.Angles(1.2, 0, 0), 0.25
	elseif state == "Pipe" then
		-- Hand over hand, in time with the climb, one either side of the pipe.
		local reach = math.sin(motor.pos.Y * 0.95 + (if side > 0 then math.pi else 0))
		return CFrame.new(side * 0.56, 0.05 + 0.5 * reach, -1.3) * CFrame.Angles(1.15, side * 0.15, side * 0.9), 0.8
	elseif state == "Mantle" then
		local a = math.clamp(t / motor.mantle.time, 0, 1)
		return CFrame.new(side * 0.65, 0.15 - 1.4 * a, -1.4) * CFrame.Angles(0.4 - 0.5 * a, side * 0.2, 0), 0.3
	elseif state == "Zip" then
		-- Both hands end up on the bar, low and to the right, so the way ahead is clear.
		if side > 0 then
			if t < REACH then
				return CFrame.new(0.75, -1.5, 0.3) * CFrame.Angles(-0.9, 0.3, -0.6), 0.2
			elseif t < THROW then
				return CFrame.new(1.75, 0.2, -1.2) * CFrame.Angles(1, 0.1, -0.2), 0.8
			end
		end
		return GRIP * CFrame.new(side * 0.2, 0.05, 0.42) * CFrame.Angles(0.12, if side > 0 then 0.05 else -0.5, 0), 0.95
	end
	-- Air: arms spread, and windmill a little in a long fall.
	local fall = math.clamp(-motor.vel.Y / 70, 0, 1)
	local flail = math.sin(motor.time * 11 + side) * fall
	return CFrame.new(side * (1 + 0.25 * fall), -0.9 + 0.4 * flail, -1.35) * CFrame.Angles(0.45 + 0.3 * flail, -side * 0.15, side * 0.2), 0.1
end

-- Puts the clip away.
function Hands:stow()
	if self.clipOut == false then
		return
	end
	self.clipOut = false
	for _, p in { self.clip.bar, self.clip.lines[1], self.clip.lines[2], self.clip.lines[3] } do
		p.Transparency = 1
	end
	for _, h in self.clip.hook do
		h.part.Transparency = 1
	end
end

function Hands:anchor(camera, motor, feet)
	local t, clip = motor.stateTime, self.clip
	if t < REACH then
		return -- still behind the back
	end
	if not self.clipOut then
		self.clipOut = true
		for _, p in { clip.bar, clip.lines[1], clip.lines[2], clip.lines[3] } do
			p.Transparency = 0
		end
		for _, h in clip.hook do
			h.part.Transparency = 0
		end
	end
	local hand = camera * self.arms[2].offset * CFrame.new(-0.2, -0.05, -0.42)
	local bar = if t < THROW then hand else camera * GRIP
	clip.bar.CFrame = bar
	-- The hook flies up with the hand, then rides the line itself.
	local cable = feet + Vector3.new(0, HANG, 0)
	local hook = if t < THROW then hand.Position:Lerp(cable, math.clamp((t - REACH) / (THROW - REACH), 0, 1)) else cable
	local along = CFrame.lookAt(hook, hook + motor.vel)
	for _, h in clip.hook do
		h.part.CFrame = along * h.cf
	end
	local shoulder = camera * SHOULDER
	stretch(clip.lines[1], bar * Vector3.new(0.45, 0, 0), shoulder)
	stretch(clip.lines[2], shoulder, hook - Vector3.new(0, 0.38, 0))
	stretch(clip.lines[3], bar * Vector3.new(0.3, 0, 0), camera * SOCKET)
end

-- `feet` is where the runner is drawn this frame.
function Hands:update(dt, camera, motor, stride, feet)
	-- Ease into a new pose, then follow it closely so the swing keeps time with the feet.
	local k = 1 - math.exp(-(14 + 70 * math.clamp(motor.stateTime / 0.25, 0, 1)) * dt)
	local glow = if motor.exhausted then SPENT else FRESH
	for _, arm in self.arms do
		local target, curl = pose(motor, arm.side, stride)
		arm.offset = arm.offset:Lerp(target, k)
		arm.curl += (curl - arm.curl) * k
		local wrist = camera * arm.offset
		for _, f in arm.fixed do
			f.part.CFrame = wrist * f.cf
		end
		-- The strip empties towards the elbow as stamina runs out.
		local full = math.max(motor.stamina, 0.04)
		arm.strip.Size = Vector3.new(0.22, 0.02, 0.26 * full)
		arm.strip.CFrame = wrist * CFrame.new(0, 0.245, 0.43 - 0.13 * full)
		arm.strip.Color = glow
		for _, finger in arm.fingers do
			local joint = wrist * finger.base
			for i, part in finger.parts do
				joint *= CFrame.Angles(-(0.12 + arm.curl * 1.35) * finger.bend, 0, 0)
				part.CFrame = joint * CFrame.new(0, 0, -finger.lengths[i] / 2)
				joint *= CFrame.new(0, 0, -finger.lengths[i])
			end
		end
	end
	if motor.state == "Zip" then
		self:anchor(camera, motor, feet)
	else
		self:stow()
	end
end

-- Plating colours from an outfit in Progress.
function Hands:dress(outfit)
	local j, a = outfit.jacket, outfit.accent
	for _, arm in self.arms do
		for _, f in arm.fixed do
			if f.tint == "shell" then
				f.part.Color = Color3.fromRGB(j[1], j[2], j[3])
			elseif f.tint == "accent" then
				f.part.Color = Color3.fromRGB(a[1], a[2], a[3])
			end
		end
	end
end

function Hands:show(visible)
	self.model.Parent = if visible then workspace.CurrentCamera else nil
end

return Hands
