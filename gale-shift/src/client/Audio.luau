-- Sounds that ship inside the Roblox client, so nothing needs uploading.
local SoundService = game:GetService("SoundService")

local Audio = {}
local sounds = {}

local FILES = {
	step = { "rbxasset://sounds/action_footsteps_plastic.mp3", 0.35 },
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
	sounds.step.Looped = true
end

function Audio.play(name, pitch)
	local s = sounds[name]
	s.PlaybackSpeed = pitch or 1
	s.TimePosition = 0
	s:Play()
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
	local stepping = active and motor:speed() > 3 and (motor.state == "Ground" or motor.state == "WallRun")
	if stepping ~= sounds.step.Playing then
		sounds.step.Playing = stepping
	end
	sounds.step.PlaybackSpeed = 0.9 + motor:speed() / 45
end

return Audio
