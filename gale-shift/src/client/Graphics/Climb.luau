-- What hangs on the outside of a building: window units, cleaners' platforms and pipes.
-- Anything orange is part of a way up.
local Kit = require(script.Parent.Kit)

local Climb = {}

local M = Enum.Material
local C = Kit.Colors
local CASE = { Color3.fromRGB(186, 184, 174), Color3.fromRGB(164, 170, 178), Color3.fromRGB(196, 186, 164) }
local PIPE = Color3.fromRGB(206, 210, 218)

-- A PTAC: the heating and cooling box under a hotel window. Out of the wall is +Z.
function Climb.unit(ctx, b)
	local s, cf, rng = b.size, b.cf, ctx.rng
	local case = Kit.pick(rng, CASE)
	Kit.part(ctx.base, "Ptac", cf, s, case, M.Metal)
	local front = cf * CFrame.new(0, 0, s.Z / 2)
	Kit.part(ctx.base, "Grille", front * CFrame.new(-0.5, -0.1, 0.03), Vector3.new(s.X * 0.72, s.Y * 0.66, 0.1), C.dark, M.Metal)
	for i = -1, 1 do
		Kit.part(ctx.detail, "Slat", front * CFrame.new(-0.5, -0.1 + i * s.Y * 0.17, 0.1), Vector3.new(s.X * 0.72, 0.16, 0.12), case, M.Metal)
	end
	Kit.glow(ctx.detail, "Status", front * CFrame.new(s.X * 0.41, s.Y * 0.22, 0.05), Vector3.new(0.3, 0.3, 0.1), C.air)
	local ends: { number } = if b.look == "route" then { -1, 1 } else {}
	for _, x in ends do
		Kit.part(ctx.detail, "Bracket", cf * CFrame.new(x * s.X * 0.36, -s.Y / 2 - 0.5, -s.Z * 0.2) * CFrame.Angles(-0.5, 0, 0), Vector3.new(0.3, 0.3, s.Z * 0.7), C.metal, M.Metal)
	end
	-- The window it serves.
	local wall = cf * CFrame.new(0, s.Y / 2, -s.Z / 2)
	Kit.part(ctx.detail, "Frame", wall * CFrame.new(0, 3.6, 0.08), Vector3.new(s.X + 0.6, 5.6, 0.12), C.metal, M.Metal)
	Kit.glow(ctx.base, "Lit", wall * CFrame.new(0, 3.6, 0.14), Vector3.new(s.X - 0.2, 4.9, 0.14), Kit.pick(rng, Kit.Windows):Lerp(C.dark, Kit.between(rng, 0, 0.45)))
	if b.look == "route" then
		Kit.glow(ctx.base, "Lip", cf * CFrame.new(0, s.Y / 2 - 0.15, s.Z / 2 + 0.05), Vector3.new(s.X, 0.3, 0.12), C.guide)
		for _, x in { -1, 1 } do
			Kit.glow(ctx.base, "Lip", cf * CFrame.new(x * (s.X / 2 + 0.05), s.Y / 2 - 0.15, 0), Vector3.new(0.12, 0.3, s.Z), C.guide)
		end
	end
end

-- A window cleaners' platform on its ropes. Nobody is on it.
function Climb.cradle(ctx, b)
	local s, cf = b.size, b.cf
	local top = cf * CFrame.new(0, s.Y / 2, 0)
	Kit.part(ctx.base, "Deck", cf, s, Color3.fromRGB(150, 156, 168), M.DiamondPlate)
	Kit.glow(ctx.base, "Lip", top * CFrame.new(0, -0.2, s.Z / 2 + 0.06), Vector3.new(s.X, 0.3, 0.12), C.guide)
	for _, x in { -1, 1 } do
		Kit.glow(ctx.base, "Lip", top * CFrame.new(x * (s.X / 2 + 0.06), -0.2, 0), Vector3.new(0.12, 0.3, s.Z), C.guide)
		-- Ropes up to an arm on the roof.
		local rope = b.top - b.cf.Position.Y
		local foot = CFrame.new(x * (s.X / 2 - 0.3), 0, s.Z / 2 - 0.3)
		Kit.part(ctx.base, "Rope", cf * foot * CFrame.new(0, rope / 2 + 0.5, 0), Vector3.new(0.14, rope + 1, 0.14), C.dark)
		Kit.part(ctx.detail, "Davit", cf * CFrame.new(x * (s.X / 2 - 0.3), rope + 1, -0.6), Vector3.new(0.5, 0.5, s.Z + 2), C.metal, M.Metal)
	end
	if s.X < 15 then
		-- A rail where nobody has to come in from the front.
		for _, y in { 1.8, 3.4 } do
			Kit.part(ctx.detail, "Rail", top * CFrame.new(0, y, s.Z / 2 - 0.1), Vector3.new(s.X, 0.16, 0.16), C.white, M.Metal)
		end
	end
	Kit.column(ctx.detail, "Bucket", top * CFrame.new(-s.X * 0.3, 0.6, s.Z * 0.34), 0.55, 1.2, Kit.Neon[2]:Lerp(C.dark, 0.3))
	local lamp = Kit.glow(ctx.base, "WorkLamp", top * CFrame.new(0, 0.3, s.Z * 0.44), Vector3.new(2, 0.5, 0.3), C.white)
	if s.X > 15 then -- one to a climb, on the platform it starts from
		Kit.light(lamp, "PointLight", Color3.fromRGB(255, 238, 210), 40, 3)
	end
end

-- The frame at the far end of a platform, with the hoist that winds it up and down.
function Climb.hoist(ctx, b)
	local s, cf = b.size, b.cf
	for _, z in { -1, 1 } do
		Kit.part(ctx.base, "Hoist", cf * CFrame.new(0, 0, z * (s.Z / 2 - 0.25)), Vector3.new(s.X, s.Y, 0.5), C.metal, M.Metal)
	end
	for _, y in { -0.1, 0.48 } do
		Kit.part(ctx.base, "Hoist", cf * CFrame.new(0, y * s.Y, 0), Vector3.new(s.X, 0.5, s.Z), C.metal, M.Metal)
	end
	Kit.part(ctx.base, "Mesh", cf, Vector3.new(0.15, s.Y, s.Z), Color3.fromRGB(150, 160, 180), M.DiamondPlate, 0.45)
	Kit.part(ctx.detail, "Winch", cf * CFrame.new(0, 1.6, 0), Vector3.new(0.9, 1.8, 1.6), Kit.Colors.guideDark, M.Metal)
end

function Climb.pipe(ctx, p)
	local at = CFrame.lookAt(p.foot, p.foot + p.n)
	local tall = p.top - p.foot.Y - 0.3
	Kit.column(ctx.base, "Pipe", at * CFrame.new(0, tall / 2, 0), 0.5, tall, PIPE)
	-- Bends into the wall at both ends, so it is plain where it starts and stops.
	for _, y in { 0, tall } do
		Kit.tube(ctx.base, "Elbow", at * CFrame.new(0, y, 0.45) * CFrame.Angles(0, math.pi / 2, 0), 0.56, 1.3, PIPE)
	end
	for y = 2, tall - 1, 6 do
		Kit.column(ctx.base, "Collar", at * CFrame.new(0, y, 0), 0.62, 0.4, C.guide, M.Neon)
		Kit.part(ctx.detail, "Clamp", at * CFrame.new(0, y, 0.5), Vector3.new(1.9, 0.5, 0.5), C.metal, M.Metal)
	end
end

return Climb
