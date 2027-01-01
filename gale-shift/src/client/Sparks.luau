-- Hidden sparks on the current course. Ones already found are shown dimmed.
local Levels = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Levels"))

local Sparks = { taken = {} }

local GOLD = Color3.fromRGB(255, 214, 110)
local FOUND = Color3.fromRGB(90, 110, 150)
local folder = Instance.new("Folder")
folder.Name = "Sparks"
folder.Parent = workspace
local shown = {}

local function part(size, color, transparency)
	local p = Instance.new("Part")
	p.Name = "Spark"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Size, p.Color, p.Transparency = size, color, transparency
	p.Parent = folder
	return p
end

-- `found` is the saved set for this course, keyed by number as text.
function Sparks.set(level, found)
	folder:ClearAllChildren()
	table.clear(shown)
	Sparks.taken = {}
	for i, pos in level.sparks do
		local old = found and found[tostring(i)]
		local core = part(Vector3.new(0.9, 0.9, 0.9), if old then FOUND else GOLD, if old then 0.6 else 0)
		local shell = part(Vector3.new(1.7, 1.7, 1.7), if old then FOUND else GOLD, if old then 0.9 else 0.75)
		if not old then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness = GOLD, 14, 2
			light.Parent = core
		end
		shown[i] = { pos = pos, core = core, shell = shell, old = old }
	end
end

-- For a spark just touched: true, whether it is new to this player, and its number.
function Sparks.check(feet)
	for i, s in shown do
		if Levels.touches(feet, s.pos) then
			s.core:Destroy()
			s.shell:Destroy()
			shown[i] = nil
			Sparks.taken[i] = true
			return true, not s.old, i
		end
	end
	return false
end

function Sparks.clear()
	folder:ClearAllChildren()
	table.clear(shown)
end

function Sparks.update(t)
	for i, s in shown do
		local at = CFrame.new(s.pos + Vector3.new(0, 0.3 * math.sin(t * 2 + i), 0))
		s.core.CFrame = at * CFrame.Angles(t * 1.3, t * 1.7, 0.6)
		s.shell.CFrame = at * CFrame.Angles(-t * 0.7, t * 0.9, 0.8)
	end
end

return Sparks
