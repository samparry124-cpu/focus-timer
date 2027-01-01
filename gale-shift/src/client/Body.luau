-- Takes the Roblox character over: no Humanoid physics, just a body that is
-- placed where the motor says, with animations other players can see.
local Body = {}
Body.__index = Body

-- Roblox's stock R15 animations.
local ANIMATIONS = {
	idle = "rbxassetid://507766388",
	run = "rbxassetid://507767714",
	jump = "rbxassetid://507765000",
	fall = "rbxassetid://507767968",
	climb = "rbxassetid://507765644",
}
local FOR_STATE = {
	Air = "fall",
	WallRun = "run",
	Climb = "climb",
	Mantle = "climb",
	Pipe = "climb",
	Slide = "jump",
	Zip = "fall",
}

function Body.new(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root then
		return nil
	end
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	humanoid.BreakJointsOnDeath = false
	local animate = character:FindFirstChild("Animate")
	if animate then
		animate.Enabled = false
	end
	for _, name in { "Running", "Jumping", "Landing", "FreeFalling", "Climbing", "GettingUp" } do
		local sound = root:FindFirstChild(name)
		if sound and sound:IsA("Sound") then
			sound.Volume = 0
		end
	end

	-- The player's own body is hidden from their own camera; only the hands show.
	local hidden = {}
	local function hide(d)
		if d:IsA("BasePart") then
			d.CastShadow = false
			hidden[d] = true
		elseif d:IsA("Decal") then
			hidden[d] = true
		elseif d:IsA("Trail") then
			d.Enabled = false -- only other players see it
		end
	end
	character.DescendantAdded:Connect(hide)
	character.DescendantRemoving:Connect(function(d)
		hidden[d] = nil
	end)
	for _, d in character:GetDescendants() do
		hide(d)
	end

	local self = setmetatable({ hidden = hidden, humanoid = humanoid, root = root, tracks = {} }, Body)
	local r15 = humanoid.RigType == Enum.HumanoidRigType.R15
	self.hip = if r15 then humanoid.HipHeight + root.Size.Y / 2 else 3
	if r15 then
		local animator = humanoid:WaitForChild("Animator", 5)
		for name, id in pairs(if animator then ANIMATIONS else {}) do
			local animation = Instance.new("Animation")
			animation.AnimationId = id
			local ok, track = pcall(animator.LoadAnimation, animator, animation)
			if ok then
				track.Looped = true
				track.Priority = Enum.AnimationPriority.Movement
				self.tracks[name] = track
			end
		end
	end
	return self
end

function Body:animate(name, speed)
	local track = self.tracks[name]
	if track ~= self.playing then
		if self.playing then
			self.playing:Stop(0.12)
		end
		if track then
			track:Play(0.12)
		end
		self.playing = track
	end
	if track then
		track:AdjustSpeed(speed)
	end
end

function Body:update(motor, pos, look)
	-- Every frame, because Roblox's camera scripts also write this value.
	for d in self.hidden do
		d.LocalTransparencyModifier = 1
	end
	if not self.root.Parent then
		return
	end
	local at = pos + Vector3.new(0, self.hip, 0)
	local cf = CFrame.lookAt(at, at + look)
	if motor.state == "Slide" then
		cf = cf * CFrame.new(0, -self.hip * 0.6, 0) * CFrame.Angles(math.rad(60), 0, 0)
	end
	self.root.CFrame = cf
	self.root.AssemblyLinearVelocity = motor.vel
	self.root.AssemblyAngularVelocity = Vector3.zero

	local speed = motor:speed()
	if motor.state == "Ground" then
		self:animate(if speed > 2 then "run" else "idle", if speed > 2 then speed / 18 else 1)
	else
		self:animate(FOR_STATE[motor.state], if motor.state == "WallRun" then 1.8 else 1)
	end
end

return Body
