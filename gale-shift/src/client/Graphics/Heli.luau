-- Police helicopters. Each circles the runner and sweeps a searchlight over the roofs.
-- They only light the way; nobody is being chased.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared:WaitForChild("World"))
local Kit = require(script.Parent.Kit)

local Heli = {}

local M = Enum.Material
local WHITE, NAVY = Color3.fromRGB(208, 214, 226), Color3.fromRGB(34, 44, 82)
local RED, BLUE = Color3.fromRGB(255, 52, 64), Color3.fromRGB(56, 120, 255)
local BEAM = Color3.fromRGB(232, 240, 255)
local DOWN = Vector3.new(0, -1, 0)
local LENS = Vector3.new(0, -2.5, -4)
local THROW = 46 -- a spotlight reaches 60 studs at most, so the lamp itself rides this far from the ground

local craft = {}
local shown = 2

local function build(folder, phase)
	local here = CFrame.new(0, -900, 0)
	local h = { phase = phase, parts = {}, offsets = {}, rotors = {} }
	local function add(part, offset)
		table.insert(h.parts, part)
		table.insert(h.offsets, offset)
		return part
	end
	local along = CFrame.Angles(0, math.pi / 2, 0)
	add(Kit.part(folder, "Body", here, Vector3.new(4.6, 4.4, 9), NAVY, M.Metal), CFrame.new())
	add(Kit.part(folder, "Band", here, Vector3.new(4.7, 1.1, 9.1), WHITE, M.Metal), CFrame.new(0, -0.3, 0))
	add(Kit.wedge(folder, "Cockpit", here, Vector3.new(4.2, 3, 3.6), Kit.Colors.glass, M.Glass), CFrame.new(0, 0.5, -6.2))
	add(Kit.part(folder, "Chin", here, Vector3.new(4.2, 1.4, 3.4), NAVY, M.Metal), CFrame.new(0, -1.5, -6))
	add(Kit.tube(folder, "Boom", here, 0.7, 13, NAVY, M.Metal), CFrame.new(0, 0.9, 10.5) * along)
	add(Kit.part(folder, "Fin", here, Vector3.new(0.4, 4.4, 2.4), WHITE, M.Metal), CFrame.new(0, 2.4, 16.4))
	add(Kit.part(folder, "Mast", here, Vector3.new(1.2, 1.6, 1.8), Kit.Colors.metal, M.Metal), CFrame.new(0, 2.8, 0))
	for _, s in { -1, 1 } do
		add(Kit.tube(folder, "Skid", here, 0.22, 10, Kit.Colors.metal, M.Metal), CFrame.new(s * 2.5, -3.7, -0.5) * along)
		add(Kit.part(folder, "Strut", here, Vector3.new(0.3, 1.8, 0.3), Kit.Colors.metal, M.Metal), CFrame.new(s * 2.3, -2.9, 0))
	end
	h.red = add(Kit.glow(folder, "Red", here, Vector3.new(1.4, 0.5, 1), RED), CFrame.new(-1.5, 2.4, -2.6))
	h.blue = add(Kit.glow(folder, "Blue", here, Vector3.new(1.4, 0.5, 1), BLUE), CFrame.new(1.5, 2.4, -2.6))
	h.flash = Kit.light(h.parts[1], "PointLight", RED, 36, 3)
	for i = 0, 1 do
		table.insert(h.rotors, { part = Kit.part(folder, "Blade", here, Vector3.new(24, 0.14, 1), Kit.Colors.dark, M.Metal, 0.35), at = CFrame.new(0, 3.8, 0), turn = i * math.pi / 2 })
	end
	table.insert(h.rotors, { part = Kit.part(folder, "Blade", here, Vector3.new(0.12, 4, 0.5), Kit.Colors.dark, M.Metal, 0.3), at = CFrame.new(0.5, 3, 16.6), tail = true, turn = 0 })
	-- The lamp, its shaft through the rain, and where it falls.
	h.lens = Kit.glow(folder, "Lens", here, Vector3.new(1.6, 1.6, 0.6), BEAM)
	h.shaft = Kit.shaft(h.lens, Vector3.zero, Vector3.new(0, 0, -60), 1.4, 15, BEAM, 0.5)
	h.lamp = Kit.part(folder, "Lamp", here, Vector3.one * 0.2, BEAM, nil, 1)
	h.spot = Kit.light(h.lamp, "SpotLight", BEAM, 60, 9, { Face = Enum.NormalId.Front, Angle = 46 })
	h.pool = Kit.column(folder, "Pool", here, 10, 0.05, BEAM, M.Neon, 0.9)
	return h
end

function Heli.start()
	local folder = Kit.folder("Helicopters", workspace)
	for i = 1, 2 do
		craft[i] = build(folder, i * math.pi)
	end
end

function Heli.setTier(tier)
	shown = if tier >= 2 then 2 else 1
	for _, h in craft do
		h.spot.Enabled = tier >= 2
		h.flash.Enabled = tier >= 3
	end
end

local function floorUnder(world, p, depth)
	local hit = World.ray(world:column(p), p, DOWN, depth)
	return hit and hit.point.Y
end

local AWAY = CFrame.new(0, -900, 0)

-- `city` says the towers are in `world`; beside a course they are only scenery, so
-- there the helicopters keep to the canyon.
function Heli.update(t, dt, eye, world, city)
	for i, h in craft do
		if i > shown then
			if not h.gone then
				h.gone = true
				for _, list in { h.parts, { h.lens, h.lamp, h.pool, h.rotors[1].part, h.rotors[2].part, h.rotors[3].part } } do
					for _, p in list do
						p.CFrame = AWAY
					end
				end
			end
			continue
		end
		h.gone = false
		-- Follows loosely, so it drifts in behind a fast runner and catches up.
		if not h.home or (h.home - eye).Magnitude > 300 then
			h.home, h.y = eye, nil
		end
		h.home = h.home:Lerp(eye, 1 - math.exp(-0.7 * dt))
		local a = t * 0.13 + h.phase
		local around = if city then Vector3.new(math.cos(a) * 72, 0, math.sin(a) * 72) else Vector3.new(math.cos(a) * 20, 0, math.sin(a) * 46 - 60)
		local at = h.home + around
		local top = city and floorUnder(world, Vector3.new(at.X, 400, at.Z), 500)
		local y = math.max(h.home.Y + 44 + 4 * math.sin(t * 0.4 + i), (top or -1000) + 22)
		h.y = if h.y then h.y + (y - h.y) * (1 - math.exp(-1.2 * dt)) else y
		at = Vector3.new(at.X, h.y, at.Z)
		local heading = if city then -a else -a * 0.2
		local hull = CFrame.new(at) * CFrame.Angles(0, heading + math.pi, 0) * CFrame.Angles(-0.1, 0, if city then 0.14 else 0.05 * math.sin(a))
		for k, p in h.parts do
			p.CFrame = hull * h.offsets[k]
		end
		for _, r in h.rotors do
			r.part.CFrame = hull * r.at * (if r.tail then CFrame.Angles(t * 23, 0, 0) else CFrame.Angles(0, t * 19 + r.turn, 0))
		end
		-- Red and blue take turns, about once a second and softly.
		local k = 0.5 + 0.5 * math.sin(t * 5 + i)
		h.red.Transparency, h.blue.Transparency = 0.7 * (1 - k), 0.7 * k
		h.flash.Color = BLUE:Lerp(RED, k)

		-- The light wanders over the roofs around the runner.
		local b = t * 0.31 + i * 2.4
		local aim = h.home + Vector3.new(math.cos(b) * 30, 0, math.sin(b * 0.8) * 30 - (if city then 0 else 25))
		local ground = floorUnder(world, aim + Vector3.new(0, 24, 0), 90)
		local target = Vector3.new(aim.X, ground or eye.Y - 30, aim.Z)
		h.target = if h.target and (h.target - target).Magnitude < 200 then h.target:Lerp(target, 1 - math.exp(-5 * dt)) else target
		local from = hull * LENS
		local way = h.target - from
		local look = CFrame.lookAt(from, h.target + Vector3.new(0.01, 0, 0.01))
		h.lens.CFrame = look
		h.shaft.Attachment1.Position = Vector3.new(0, 0, -way.Magnitude)
		h.lamp.CFrame = CFrame.lookAt(h.target - way.Unit * math.min(THROW, way.Magnitude), h.target + Vector3.new(0.01, 0, 0.01))
		h.pool.CFrame = if ground then CFrame.new(aim.X, ground + 0.09, aim.Z) * CFrame.Angles(0, 0, math.pi / 2) else AWAY
	end
end

return Heli
