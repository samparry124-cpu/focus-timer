-- Sounds that ship inside the Roblox client, so nothing needs uploading.
local SoundService = game:GetService("SoundService")

local Audio = {}
local sounds = {}

local FILES = {
	foot = { "rbxasset://sounds/action_jump_land.mp3", 0.2 },
	jump = { "rbxasset://sounds/action_jump.mp3", 0.35 },
	land = { "rbxasset://sounds/action_jump_land.mp3", 0.5 },
	wind = { "rbxasset://sounds/action_falling.mp3", 0 },
	swoosh = { "rbxasset://sounds/swoosh.wav", 0.35 },
	thunder = { "rbxasset://sounds/action_jump_land.mp3", 0.9 },
	ping = { "rbxasset://sounds/electronicpingshort.wav", 0.4 },
}

function Audio.start()
	for name, def in FILES do
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = def[1]
		s.Volume = def[2]
		s.Parent = SoundService
		sounds[name] = s
	end
	sounds.wind.Looped = true
	sounds.wind:Play()
end

function Audio.play(name, pitch)
	local s = sounds[name]
	s.PlaybackSpeed = pitch or 1
	s.TimePosition = 0
	s:Play()
end

-- One footfall, called as each foot lands so it keeps time with the arms.
local left = false
function Audio.foot(speed, onWall)
	left = not left
	sounds.foot.Volume = 0.1 + 0.16 * math.clamp(speed / 42, 0, 1)
	Audio.play("foot", (if onWall then 1.9 else 1.6) + (if left then 0.12 else 0))
end

local EVENTS = {
	jump = { "jump", 1 },
	walljump = { "swoosh", 1.2 },
	land = { "land", 1.1 },
	roll = { "swoosh", 0.8 },
	hardland = { "land", 0.6 },
	slide = { "swoosh", 0.7 },
	vault = { "swoosh", 1.3 },
	mantle = { "swoosh", 1 },
	zip = { "ping", 0.8 },
	pipe = { "ping", 0.55 },
	updraft = { "swoosh", 0.55 },
	dead = { "land", 0.45 },
	exhausted = { "ping", 0.5 },
}

function Audio.event(name)
	local e = EVENTS[name]
	if e then
		Audio.play(e[1], e[2])
	end
end

function Audio.update(motor, active)
	local speed = motor.vel.Magnitude
	sounds.wind.Volume = if active then math.clamp((speed - 22) / 60, 0, 0.6) else 0
	sounds.wind.PlaybackSpeed = 0.8 + math.clamp(speed / 120, 0, 0.6)
end

return Audio
