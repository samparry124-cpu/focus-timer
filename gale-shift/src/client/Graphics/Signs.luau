-- Lit signs, video screens and holograms. Every brand here is made up.
local Kit = require(script.Parent.Kit)

local Signs = {}

local WIDE = {
	{ "MIDNIGHT NOODLE", "hot bowls until sunrise" },
	{ "RAIN OR SHINE", "umbrella rental" },
	{ "VANTA CLINIC", "walk in. walk out new." },
	{ "ORRERY CREDIT", "your future, in instalments" },
	{ "SKYDOCK 9", "departures every 4 min" },
	{ "TIN MOTH", "bar / music / trouble" },
	{ "GLASS GARDEN", "real leaves. really." },
	{ "LOW ORBIT TEA", "steeped at 400 km" },
	{ "DREAM REPAIR", "no memory refused" },
	{ "HUSH", "noise cancelling homes" },
	{ "PAPER LANTERN", "late rooms" },
	{ "FERN & FUSE", "parts, plants, advice" },
}
local TALL = { "夜市", "拉麺", "電気街", "茶館", "HOTEL", "NOODLE", "SYNTH", "ARCADE", "LOANS", "TEA", "24H" }
local FONTS = { Enum.Font.GothamBlack, Enum.Font.Michroma, Enum.Font.SciFi, Enum.Font.Arcade }

local function surface(part, face, pixels)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixels
	gui.LightInfluence = 0
	gui.Brightness = 2.2
	gui.MaxDistance = 650
	gui.ClipsDescendants = true
	return gui
end

local function frame(parent, x, y, w, h, color, transparency)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency or 0
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.Parent = parent
	return f
end

local function text(parent, str, x, y, w, h, color, font)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = font
	t.Text = str
	t.TextColor3 = color
	t.TextScaled = true
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.Parent = parent
	return t
end

local function pale(color)
	return color:Lerp(Color3.new(1, 1, 1), 0.45)
end

-- Steel frame with neon tubes round a board. `cf` faces out along -Z.
local function board(ctx, cf, w, h, color)
	local back = color:Lerp(Kit.Colors.dark, 0.88)
	Kit.part(ctx.base, "SignFrame", cf * CFrame.new(0, 0, 0.45), Vector3.new(w + 1.2, h + 1.2, 0.5), Kit.Colors.metal, Enum.Material.Metal)
	local face = Kit.part(ctx.base, "Sign", cf, Vector3.new(w, h, 0.5), back)
	for _, s in { -1, 1 } do
		Kit.glow(ctx.base, "Tube", cf * CFrame.new(0, s * (h / 2 + 0.2), -0.25), Vector3.new(w + 0.8, 0.35, 0.35), color)
		Kit.glow(ctx.detail, "Tube", cf * CFrame.new(s * (w / 2 + 0.2), 0, -0.25), Vector3.new(0.35, h + 0.4, 0.35), color)
	end
	return face
end

-- Wide shop sign with a name, a line of small print and an accent block.
function Signs.wide(ctx, cf, w, h, color)
	local rng, ad = ctx.rng, Kit.pick(ctx.rng, WIDE)
	local face = board(ctx, cf, w, h, color)
	local gui = surface(face, Enum.NormalId.Front, 12)
	frame(gui, 0, 0, 0.05, 1, color)
	local name = text(gui, ad[1], 0.09, 0.12, 0.86, 0.5, pale(color), Kit.pick(rng, FONTS))
	text(gui, ad[2], 0.09, 0.68, 0.86, 0.2, color, Enum.Font.GothamMedium)
	gui.Parent = face
	Kit.light(face, "SurfaceLight", color, 44, 2.5, { Face = Enum.NormalId.Front, Angle = 120 })
	-- A few have a bad tube.
	if Kit.chance(rng, 0.25) then
		local nextAt, on = 0, true
		ctx.animate(function(t)
			if t > nextAt then
				on = not on
				name.TextTransparency = if on then 0 else 0.75
				nextAt = t + (if on then 0.3 + math.random() * 5 else 0.04 + math.random() * 0.12)
			end
		end)
	end
end

-- Narrow sign standing out from a wall, readable from both directions.
function Signs.blade(ctx, cf, h, color)
	local rng = ctx.rng
	local w = h * 0.24
	local face = Kit.part(ctx.base, "Sign", cf, Vector3.new(w, h, 1), color:Lerp(Kit.Colors.dark, 0.86))
	for _, s in { -1, 1 } do
		Kit.glow(ctx.base, "Tube", cf * CFrame.new(s * (w / 2 + 0.15), 0, 0), Vector3.new(0.35, h + 0.3, 1.2), color)
		Kit.glow(ctx.detail, "Tube", cf * CFrame.new(0, s * (h / 2 + 0.15), 0), Vector3.new(w, 0.35, 1.2), color)
	end
	local letters = {}
	for _, code in utf8.codes(Kit.pick(rng, TALL)) do
		table.insert(letters, utf8.char(code))
	end
	local font = Kit.pick(rng, FONTS)
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = surface(face, side, 12)
		for i, letter in letters do
			text(gui, letter, 0.1, 0.03 + (i - 1) * 0.94 / #letters, 0.8, 0.9 / #letters, pale(color), font)
		end
		gui.Parent = face
	end
	Kit.light(face, "PointLight", color, 34, 1.6)
end

-- Big screen playing an abstract advert: drifting colour, rising bars, a slogan.
function Signs.screen(ctx, cf, w, h, color, other)
	local rng, ad = ctx.rng, Kit.pick(ctx.rng, WIDE)
	local face = board(ctx, cf, w, h, color)
	local gui = surface(face, Enum.NormalId.Front, 8)
	local sky = frame(gui, 0, 0, 1, 1, Color3.new(1, 1, 1))
	local wash = Instance.new("UIGradient")
	wash.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(Kit.Colors.dark, 0.35)),
		ColorSequenceKeypoint.new(0.5, Kit.Colors.dark),
		ColorSequenceKeypoint.new(1, other:Lerp(Kit.Colors.dark, 0.35)),
	})
	wash.Rotation = 35
	wash.Parent = sky
	local disc = frame(gui, 0.56, 0.12, 0.5 * h / w, 0.5, pale(other), 0.1)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = disc
	local bars = {}
	for i = 1, 12 do
		bars[i] = frame(gui, (i - 1) / 12 + 0.01, 0.7, 0.065, 0.3, color:Lerp(other, i / 12), 0.15)
	end
	text(gui, ad[1], 0.05, 0.1, 0.55, 0.28, Color3.new(1, 1, 1), Enum.Font.GothamBlack)
	text(gui, ad[2], 0.05, 0.4, 0.5, 0.12, pale(color), Enum.Font.GothamMedium)
	gui.Parent = face
	Kit.light(face, "SurfaceLight", color:Lerp(other, 0.5), 60, 3, { Face = Enum.NormalId.Front, Angle = 130 })

	local phase, nextAt = rng:NextNumber() * 10, 0
	ctx.animate(function(t)
		if t < nextAt then
			return
		end
		nextAt = t + 1 / 15
		local a = t + phase
		wash.Offset = Vector2.new(math.sin(a * 0.5) * 0.4, 0)
		disc.Position = UDim2.fromScale(0.56 + math.sin(a * 0.3) * 0.08, 0.12 + math.cos(a * 0.4) * 0.05)
		for i, bar in bars do
			local v = 0.12 + 0.22 * math.abs(math.sin(a * 1.7 + i * 0.8) * math.sin(a * 0.6 + i * 1.9))
			bar.Position = UDim2.fromScale((i - 1) / 12 + 0.01, 1 - v)
			bar.Size = UDim2.fromScale(0.065, v)
		end
	end)
end

-- The Tin Moth's mascot: a giant moth of light beating its wings over a roof.
function Signs.moth(ctx, cf, size, color, other)
	local wings = {}
	local body = Kit.glow(ctx.base, "Holo", cf, Vector3.new(0.1, 0.55, 0.1) * size, Kit.Colors.white, 0.35)
	for _, s in { -1, 1 } do
		Kit.glow(ctx.base, "Holo", cf * CFrame.new(s * 0.09 * size, 0.38 * size, 0) * CFrame.Angles(0, 0, -s * 0.5), Vector3.new(0.02, 0.28, 0.02) * size, color, 0.35)
		for _, def in {
			{ 0.34, 0.2, 0.62, 0.34, 0.5, color, 0.5 },
			{ 0.42, 0.24, 0.3, 0.16, 0.5, Kit.Colors.white, 0.45 },
			{ 0.25, -0.16, 0.42, 0.26, -0.5, other, 0.5 },
			{ 0.29, -0.19, 0.2, 0.11, -0.5, Kit.Colors.white, 0.5 },
		} do
			local offset = CFrame.new(s * def[1] * size, def[2] * size, 0) * CFrame.Angles(0, 0, s * def[5])
			local p = Kit.glow(ctx.base, "Holo", cf * offset, Vector3.new(def[3] * size, def[4] * size, 0.3), def[6], def[7])
			table.insert(wings, { part = p, side = s, offset = offset })
		end
	end
	Kit.shaft(body, Vector3.new(0, -size * 0.9, 0), Vector3.new(0, size * 0.5, 0), size * 0.2, size * 1.3, color, 0.55)
	ctx.animate(function(t, _, eye)
		if (cf.Position - eye).Magnitude > 420 then
			return
		end
		local beat = 0.55 * math.sin(t * 2.6)
		local hover = cf * CFrame.new(0, math.sin(t * 1.3) * size * 0.04, 0)
		body.CFrame = hover
		for _, w in wings do
			w.part.CFrame = hover * CFrame.Angles(0, w.side * beat, 0) * w.offset
		end
	end)
end

-- Slowly counter-turning rings of light.
function Signs.rings(ctx, pos, radius, color, other)
	local rings = {}
	for r = 1, 3 do
		local list, rr = {}, radius * (0.5 + r * 0.25)
		for i = 0, 9 do
			local offset = CFrame.Angles(0, i * math.pi / 5, 0) * CFrame.new(0, 0, rr)
			local p = Kit.glow(ctx.base, "Holo", CFrame.new(pos) * offset, Vector3.new(rr * 0.42, 0.9, 0.3), if r == 2 then other else color, 0.35)
			table.insert(list, { part = p, offset = offset })
		end
		rings[r] = list
	end
	ctx.animate(function(t, _, eye)
		if (pos - eye).Magnitude > 420 then
			return
		end
		for r, list in rings do
			local spin = CFrame.new(pos) * CFrame.Angles(0.25 * math.sin(t * 0.4 + r), t * (if r == 2 then -0.5 else 0.35), 0.2 * r)
			for _, s in list do
				s.part.CFrame = spin * s.offset
			end
		end
	end)
end

return Signs
