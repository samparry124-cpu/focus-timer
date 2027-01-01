-- Night lighting, storm clouds, screen effects and lightning.
local Lighting = game:GetService("Lighting")
local Kit = require(script.Parent.Kit)

local Sky = { lightning = true, onThunder = nil }

local AMBIENT = Color3.fromRGB(122, 126, 160)
local OUTDOOR = Color3.fromRGB(142, 144, 188)
local FLASH = Color3.fromRGB(190, 200, 255)

local function effect(class, parent, props)
	local e = Instance.new(class)
	for k, v in props do
		e[k] = v
	end
	e.Parent = parent
	return e
end

local color, depth
local bolt = {}
local nextStrike, flash, thunderAt = 6, 0, nil

function Sky.start(camera)
	Lighting.ClockTime = 0.4
	Lighting.GeographicLatitude = 25
	Lighting.Brightness = 2.8
	Lighting.ExposureCompensation = 0.55
	Lighting.Ambient = AMBIENT
	Lighting.OutdoorAmbient = OUTDOOR
	Lighting.ColorShift_Top = Color3.fromRGB(90, 120, 200)
	Lighting.EnvironmentDiffuseScale = 0.4
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true
	effect("Sky", Lighting, { StarCount = 0, CelestialBodiesShown = false })
	effect("Atmosphere", Lighting, {
		Density = 0.3,
		Offset = 0.1,
		Color = Color3.fromRGB(132, 112, 186),
		Decay = Color3.fromRGB(62, 84, 148),
		Glare = 0,
		Haze = 1.7,
	})
	effect("Clouds", workspace.Terrain, { Cover = 0.86, Density = 0.75, Color = Color3.fromRGB(132, 112, 172) })
	effect("BloomEffect", Lighting, { Intensity = 0.6, Size = 26, Threshold = 1.2 })
	color = effect("ColorCorrectionEffect", Lighting, { Contrast = 0.08, Saturation = 0.14, TintColor = Color3.fromRGB(240, 244, 255) })
	depth = effect("DepthOfFieldEffect", Lighting, { FarIntensity = 0.12, NearIntensity = 0, FocusDistance = 60, InFocusRadius = 120 })
	for i = 1, 14 do
		bolt[i] = Kit.glow(camera, "Bolt", CFrame.new(0, -500, 0), Vector3.new(1.6, 1.6, 30), Color3.fromRGB(214, 222, 255), 1)
	end
end

function Sky.setTier(tier)
	depth.Enabled = tier >= 3
	Lighting.GlobalShadows = tier >= 2
end

-- Jagged line from the clouds to the skyline, somewhere ahead of the camera.
local function strike(eye, look)
	local angle = (math.random() - 0.5) * 1.6
	local dir = CFrame.Angles(0, angle, 0) * look
	local p = eye + Vector3.new(dir.X, 0, dir.Z).Unit * (330 + math.random() * 120) + Vector3.new(0, 330, 0)
	for _, part in bolt do
		local q = p + Vector3.new((math.random() - 0.5) * 34, -16 - math.random() * 14, (math.random() - 0.5) * 34)
		part.Size = Vector3.new(1.6, 1.6, (q - p).Magnitude + 1)
		part.CFrame = CFrame.lookAt((p + q) / 2, q)
		p = q
	end
end

-- One soft flash that fades out. No strobing.
function Sky.update(t, dt, eye, look)
	if Sky.lightning and t > nextStrike then
		nextStrike = t + 9 + math.random() * 14
		flash = 1
		thunderAt = t + 0.7 + math.random()
		strike(eye, look)
	end
	if thunderAt and t > thunderAt then
		thunderAt = nil
		if Sky.onThunder then
			Sky.onThunder()
		end
	end
	if flash > 0 then
		flash = math.max(flash - dt * 1.8, 0)
		local a = flash * flash
		Lighting.OutdoorAmbient = OUTDOOR:Lerp(FLASH, a * 0.7)
		color.Brightness = a * 0.07
		for _, part in bolt do
			part.Transparency = 1 - a
		end
	end
end

return Sky
