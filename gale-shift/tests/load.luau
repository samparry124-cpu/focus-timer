-- Loads the game's shared modules outside Roblox.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local cache = {}
local function load(name)
	if cache[name] == nil then
		local source = fs.readFile("src/shared/" .. name .. ".luau")
		local siblings = setmetatable({}, { __index = function(_, k) return k end })
		cache[name] = luau.load(source, {
			debugName = name,
			environment = {
				Vector3 = roblox.Vector3,
				CFrame = roblox.CFrame,
				script = { Parent = siblings },
				require = load,
			},
		})()
	end
	return cache[name]
end
return load
