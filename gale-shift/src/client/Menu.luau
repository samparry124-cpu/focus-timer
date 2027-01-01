-- The menu between runs: the city map, courses, today's jobs, outfits, fastest times, settings,
-- and what the last run earned.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local City = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("City"))
local Progress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progress"))
local Hud = require(script.Parent:WaitForChild("Hud"))

local Menu = {}
local C, make, label, corner = Hud.Colors, Hud.make, Hud.label, Hud.corner
local TABS = { "City", "Courses", "Jobs", "Outfits", "Fastest", "Settings" }
local PITCH = "A storm is coming in. Take to the roofs, or pick a shift and outrun it over the neon."

local menu, heading, detail, rankText, rankFill, streakText, tierButton
local pages, tabs, cards, jobs, outfits, rows = {}, {}, {}, {}, {}, {}
local levels, on, boardNote
local board, boardTicket = 1, 0
local all, order = {}, {} -- everything with a clock, by id and in menu order
local trials, hideouts, here, boardName = {}, {}, nil, nil
local resultLines, resultNext, resultUnlock, nextButton
local last = 1

local function rgb(c)
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function button(parent, x, y, w, h, text, color)
	local b = make("TextButton", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color or C.panel,
		Font = Enum.Font.GothamBold,
		Text = text,
		TextColor3 = C.text,
		TextSize = 15,
	}, parent)
	corner(b, 8)
	return b
end

local function text(parent, x, y, w, h, words, size, color, props)
	local l = label(parent, words, size, color, { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) })
	for k, v in props or {} do
		l[k] = v
	end
	return l
end

local function bar(parent, x, y, w, color)
	local back = make("Frame", {
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, 6),
		BackgroundColor3 = C.ink,
		BorderSizePixel = 0,
	}, parent)
	corner(back, 3)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, BorderSizePixel = 0 }, back)
	corner(fill, 3)
	return fill
end

local function open(name)
	for key, page in pages do
		page.Visible = key == name
	end
	for key, b in tabs do
		if key == "roam" then
			continue
		end
		b.BackgroundColor3 = if key == name then Color3.fromRGB(20, 96, 124) else C.panel
	end
	if name == "Fastest" then
		Menu.loadBoard(board)
	end
	if UserInputService.GamepadEnabled and menu.Visible then
		GuiService.SelectedObject = if name == "Result" then nextButton elseif name == "City" then tabs.roam elseif name == "Courses" then cards[1].button else tabs[name]
	end
end

-- The map is drawn from the same plots the runner stands on, north at the top.
local function cityPage(page)
	local SIZE = 264
	local scale = SIZE / 800
	local map = make("Frame", { Size = UDim2.fromOffset(SIZE, SIZE), BackgroundColor3 = C.ink, BackgroundTransparency = 0.2, BorderSizePixel = 0 }, page)
	corner(map, 8)
	local function place(pos)
		return SIZE / 2 + (pos.X - City.origin.X) * scale, SIZE / 2 + (pos.Z - City.origin.Z) * scale
	end
	local tint = {
		stacks = Color3.fromRGB(120, 84, 84),
		exchange = Color3.fromRGB(62, 88, 140),
		market = Color3.fromRGB(120, 60, 112),
		yard = Color3.fromRGB(60, 104, 104),
	}
	for _, plot in City.plots do
		local x, y = place(Vector3.new(plot.x, 0, plot.z))
		-- Taller is lighter; a pale outline means there is a way inside.
		local b = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(plot.hx * 2 * scale, plot.hz * 2 * scale),
			BackgroundColor3 = tint[plot.district]:Lerp(C.ink, 0.6 - math.clamp((plot.y + 12) / 160, 0, 0.6)),
			BorderSizePixel = 0,
		}, map)
		if plot.theme then
			make("UIStroke", { Color = C.text, Transparency = 0.45, Thickness = 1 }, b)
		end
	end
	local function dot(pos, words, color, size)
		local x, y = place(pos)
		local d = make("TextButton", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(size, size),
			BackgroundColor3 = color,
			Font = Enum.Font.GothamBold,
			Text = words,
			TextColor3 = C.ink,
			TextSize = 12,
			ZIndex = 3,
		}, map)
		corner(d, size // 2)
		return d
	end
	for i, h in City.hideouts do
		local d = dot(h.pos, "H", C.mint, 16)
		d.Activated:Connect(function()
			on.travel(h)
		end)
		local b = button(page, 284 + (i - 1) * 125, 236, 121, 30, h.name)
		b.TextSize = 12
		b.Activated:Connect(function()
			on.travel(h)
		end)
		hideouts[i] = { dot = d, button = b, hideout = h }
	end
	for i, trial in City.trials do
		local d = dot(trial.origin, tostring(i), C.cyan, 16)
		d.Activated:Connect(function()
			on.guide(trial)
		end)
		local y = 42 + (i - 1) * 24
		local b = button(page, 284, y, 410, 21, "")
		b.BackgroundTransparency = 0.3
		b.Activated:Connect(function()
			on.guide(trial)
		end)
		text(b, 10, 0, 220, 21, i .. "   " .. trial.name, 14, C.text)
		local best = text(b, 230, 0, 170, 21, "", 13, C.dim, { TextXAlignment = Enum.TextXAlignment.Right })
		local go = button(page, 700, y, 80, 21, "Run")
		go.TextSize = 13
		go.BackgroundColor3 = Color3.fromRGB(20, 96, 124)
		go.Activated:Connect(function()
			on.pick(trial.id)
		end)
		trials[i] = { dot = d, best = best, trial = trial }
	end
	here = dot(City.hideouts[1].pos, "", C.text, 9)
	here.ZIndex = 4
	tabs.roam = button(page, 284, 0, 200, 34, "Roam the city", Color3.fromRGB(122, 62, 24))
	tabs.roam.Activated:Connect(on.roam)
	text(page, 498, 0, 282, 34, "Pick a trial to be shown the way there, or Run to start it now.", 12, C.dim, { TextWrapped = true })
end

local function coursesPage(page)
	for i, level in ipairs(levels) do
		local card = button(page, (i - 1) * 265, 0, 250, 214, "")
		card.BackgroundTransparency = 0.12
		local accent = ({ C.cyan, C.pink, C.copper })[(i - 1) % 3 + 1]
		local outline = make("UIStroke", { Color = accent, Thickness = 1.5, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
		card.MouseEnter:Connect(function()
			outline.Transparency = 0
		end)
		card.MouseLeave:Connect(function()
			outline.Transparency = 0.5
		end)
		text(card, 18, 18, 214, 28, level.name, 24, C.text)
		text(card, 18, 50, 214, 40, level.blurb, 15, C.dim, {
			Font = Enum.Font.Gotham,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local best = text(card, 18, 100, 214, 22, "No time yet", 18, C.dim)
		local aim = text(card, 18, 126, 214, 18, "", 14, C.dim)
		local flow = text(card, 18, 154, 214, 18, "", 14, C.dim)
		local sparks = text(card, 18, 178, 214, 18, "", 14, C.medal.gold)
		card.Activated:Connect(function()
			on.pick(level.id)
		end)
		cards[level.id] = { button = card, best = best, aim = aim, flow = flow, sparks = sparks, level = level }
	end
	button(page, 0, 228, 250, 34, "Start a race", Color3.fromRGB(122, 62, 24)).Activated:Connect(on.race)
	button(page, 265, 228, 250, 34, "Invite friends").Activated:Connect(on.invite)
	text(page, 530, 228, 250, 34, "Runs with a friend here pay extra XP.", 13, C.dim, { TextWrapped = true })
end

local function jobsPage(page)
	for i = 1, 3 do
		local card = make("Frame", {
			Position = UDim2.fromOffset(0, (i - 1) * 72),
			Size = UDim2.fromOffset(780, 62),
			BackgroundColor3 = C.panel,
			BackgroundTransparency = 0.12,
			BorderSizePixel = 0,
		}, page)
		corner(card, 10)
		jobs[i] = {
			text = text(card, 18, 10, 500, 22, "", 18, C.text),
			state = text(card, 530, 10, 232, 22, "", 16, C.dim, { TextXAlignment = Enum.TextXAlignment.Right }),
			fill = bar(card, 18, 42, 744, C.mint),
		}
	end
	streakText = text(page, 2, 222, 776, 40, "", 15, C.dim, { TextWrapped = true })
end

local function outfitsPage(page)
	for i, outfit in Progress.Outfits do
		local column, row = (i - 1) % 4, (i - 1) // 4
		local b = button(page, column * 197, row * 80, 188, 72, "")
		local swatch = make("Frame", {
			Position = UDim2.fromOffset(12, 14),
			Size = UDim2.fromOffset(30, 44),
			BackgroundColor3 = rgb(outfit.jacket),
			BorderSizePixel = 0,
		}, b)
		corner(swatch, 6)
		make("Frame", {
			Position = UDim2.fromOffset(20, 4),
			Size = UDim2.fromOffset(4, 36),
			BackgroundColor3 = rgb(outfit.accent),
			BorderSizePixel = 0,
		}, swatch)
		text(b, 54, 14, 130, 20, outfit.name, 16, C.text)
		local state = text(b, 54, 36, 130, 20, "", 12, C.dim)
		local ring = make("UIStroke", { Color = rgb(outfit.accent), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Enabled = false }, b)
		b.Activated:Connect(function()
			on.wear(outfit.id)
		end)
		outfits[i] = { outfit = outfit, state = state, ring = ring, button = b }
	end
	text(page, 2, 242, 776, 20, "Colours your plating, and the trail other runners see. Looks only: nothing here makes you faster.", 13, C.dim)
end

local function boardPage(page)
	local function turn(by)
		Menu.loadBoard(order[(table.find(order, board) + by - 1) % #order + 1])
	end
	button(page, 0, 0, 60, 30, "<").Activated:Connect(function()
		turn(-1)
	end)
	boardName = text(page, 60, 0, 660, 30, "", 18, C.text, { TextXAlignment = Enum.TextXAlignment.Center })
	button(page, 720, 0, 60, 30, ">").Activated:Connect(function()
		turn(1)
	end)
	for i = 1, 10 do
		local x, y = if i <= 5 then 2 else 400, 44 + ((i - 1) % 5) * 36
		rows[i] = {
			name = text(page, x, y, 250, 24, "", 17, C.text, { TextTruncate = Enum.TextTruncate.AtEnd }),
			time = text(page, x + 255, y, 100, 24, "", 17, C.mint, { TextXAlignment = Enum.TextXAlignment.Right }),
		}
	end
	boardNote = text(page, 2, 236, 776, 24, "", 14, C.dim)
end

local function settingsPage(page)
	tierButton = button(page, 0, 0, 380, 40, "Graphics")
	tierButton.Activated:Connect(on.graphics)
	local spot = 1
	local function cycle(name, states, changed)
		local i = 1
		local b = button(page, (spot % 2) * 400, (spot // 2) * 52, 380, 40, name .. ": " .. states[1])
		spot += 1
		b.Activated:Connect(function()
			i = i % #states + 1
			b.Text = name .. ": " .. states[i]
			changed(i)
		end)
	end
	cycle("Ghost", { "my best run", "fastest runner", "off" }, on.ghost)
	cycle("Camera sway", { "on", "off" }, function(i)
		on.sway(i == 1)
	end)
	cycle("Lightning", { "on", "off" }, function(i)
		on.lightning(i == 1)
	end)
	cycle("Race invitations", { "on", "off" }, function(i)
		on.invitations(i == 1)
	end)
	cycle("Guide line in the city", { "on", "off" }, function(i)
		on.line(i == 1)
	end)
	local speeds = { 1, 1.5, 2, 0.5, 0.75 }
	cycle("Look speed", { "normal", "fast", "fastest", "slowest", "slow" }, function(i)
		on.sensitivity(speeds[i])
	end)
	text(page, 2, 208, 776, 18, "WASD move    SHIFT sprint    SPACE jump, climb    CTRL or C slide, roll    Q turn round", 15, C.text)
	text(page, 2, 228, 776, 18, "R last checkpoint and reset timer    T restart    E start a trial    J join a race    M menu", 15, C.dim)
	text(page, 2, 248, 776, 18, "Gamepad: L2 sprint, A jump, B slide, X turn, Y checkpoint, R1 trial, D-pad menu, restart, race", 15, C.dim)
end

local function resultPage(page)
	resultLines = text(page, 2, 0, 400, 214, "", 17, C.text, {
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.25,
	})
	resultNext = text(page, 430, 0, 350, 60, "", 19, C.text, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	resultUnlock = text(page, 430, 70, 350, 90, "", 16, C.medal.gold, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top })
	nextButton = button(page, 0, 224, 250, 40, "Run it again", Color3.fromRGB(20, 96, 124))
	nextButton.Activated:Connect(function()
		on.pick(last)
	end)
	button(page, 265, 224, 250, 40, "Next course").Activated:Connect(function()
		on.pick(last % #levels + 1)
	end)
end

function Menu.start(runs, callbacks)
	levels, on, all = runs.courses, callbacks, runs.byId
	for _, list in { runs.courses, runs.trials } do
		for _, level in ipairs(list) do
			table.insert(order, level.id)
		end
	end
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("GaleShift")
	-- Modal frees the mouse while the menu is open.
	menu = make("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.45,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		Modal = true,
		Visible = false,
	}, gui)
	local box = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(780, 410),
		BackgroundTransparency = 1,
	}, menu)
	local scale = make("UIScale", {}, box)
	local function fit()
		local s = workspace.CurrentCamera.ViewportSize
		scale.Scale = math.clamp(math.min(s.X / 830, s.Y / 470), 0.4, 1.5)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
	heading = text(box, 0, 0, 560, 54, "GALE SHIFT", 34, C.text, { Font = Enum.Font.Michroma })
	detail = text(box, 2, 58, 776, 24, "", 18, C.dim)
	rankText = text(box, 560, 8, 220, 20, "Rank 1", 16, C.text, { TextXAlignment = Enum.TextXAlignment.Right })
	rankFill = bar(box, 600, 34, 180, C.cyan)
	for i, name in TABS do
		tabs[name] = button(box, (i - 1) * 131, 94, 125, 32, name)
		tabs[name].Activated:Connect(function()
			open(name)
		end)
	end
	for name, build in { City = cityPage, Courses = coursesPage, Jobs = jobsPage, Outfits = outfitsPage, Fastest = boardPage, Settings = settingsPage, Result = resultPage } do
		pages[name] = make("Frame", {
			Position = UDim2.fromOffset(0, 142),
			Size = UDim2.fromOffset(780, 268),
			BackgroundTransparency = 1,
			Visible = false,
		}, box)
		build(pages[name])
	end
end

function Menu.setTier(name)
	tierButton.Text = "Graphics: " .. name
end

local function count(set)
	local n = 0
	for _ in set or {} do
		n += 1
	end
	return n
end

-- view = { profile, day, saved } as the server sends it
function Menu.profile(view)
	local p = view.profile
	local rank, into, need = Progress.rank(p.xp)
	rankText.Text = string.format("Rank %d   %d / %d XP", rank, into, need)
	rankFill.Size = UDim2.fromScale(into / need, 1)
	for id, card in cards do
		local t, level = p.bests[tostring(id)], card.level
		local medal = t and Progress.medal(level, t)
		card.best.Text = if t then "Best  " .. Hud.format(t) .. (if medal then "  " .. medal else "") else "No time yet"
		card.best.TextColor3 = if medal then C.medal[medal] elseif t then C.text else C.dim
		local aim = if not t or not medal then "bronze" elseif medal == "bronze" then "silver" elseif medal == "silver" then "gold" else nil
		card.aim.Text = if aim then "Next: " .. aim .. "  " .. Hud.format(level.medals[aim]) else "Gold. Now beat your ghost."
		card.flow.Text = "Best flow  " .. (p.flow[tostring(id)] or 0)
		card.sparks.Text = string.format("Sparks  %d / %d", count(p.sparks[tostring(id)]), #level.sparks)
	end
	for _, row in trials do
		local t = p.bests[tostring(row.trial.id)]
		local medal = t and Progress.medal(row.trial, t)
		local aim = if not medal then "bronze" elseif medal == "bronze" then "silver" elseif medal == "silver" then "gold" else nil
		row.best.Text = (if t then Hud.format(t) .. "   " else "") .. (if aim then aim .. " " .. Hud.format(row.trial.medals[aim]) else "gold")
		row.best.TextColor3 = if medal then C.medal[medal] else C.dim
		row.dot.BackgroundColor3 = if medal then C.medal[medal] else C.cyan
	end
	for _, h in hideouts do
		local known = p.hideouts[tostring(h.hideout.id)]
		h.button.Text = if known then h.hideout.name else "not found yet"
		h.button.BackgroundTransparency = if known then 0 else 0.5
		h.dot.BackgroundTransparency = if known then 0 else 0.6
	end
	for i, job in Progress.jobsFor(view.day) do
		local have = p.jobs.have[job.id] or 0
		jobs[i].text.Text = string.format(job.text, job.goal)
		jobs[i].fill.Size = UDim2.fromScale(math.clamp(have / job.goal, 0, 1), 1)
		jobs[i].state.Text = if p.jobs.paid[job.id] then "Done" else string.format("%d / %d    %d XP", have, job.goal, Progress.Pay.job)
		jobs[i].state.TextColor3 = if p.jobs.paid[job.id] then C.mint else C.dim
	end
	streakText.Text = string.format(
		"All three pay another %d XP. New jobs come at midnight UTC. Days played in a row: %d. Missing a day only takes one off.%s",
		Progress.Pay.allJobs,
		p.streak.count,
		if view.saved then "" else " Progress is not being saved in this server."
	)
	for _, o in outfits do
		local worn, unlocked = o.outfit.id == p.outfit, Progress.unlocked(p, o.outfit)
		o.ring.Enabled = worn
		o.button.BackgroundTransparency = if unlocked then 0.05 else 0.5
		o.state.Text = if worn
			then "Wearing"
			elseif unlocked then "Wear"
			elseif o.outfit.sparks then "Find " .. o.outfit.sparks .. " sparks"
			elseif o.outfit.trials then "All " .. o.outfit.trials .. " city trials"
			elseif o.outfit.streak then o.outfit.streak .. " days in a row"
			else "Rank " .. o.outfit.rank
	end
end

function Menu.loadBoard(id)
	board = id
	boardTicket += 1
	local mine = boardTicket
	boardName.Text = all[id].name
	boardNote.Text = "Loading"
	task.spawn(function()
		local result = on.board(id)
		if mine ~= boardTicket then
			return
		end
		for i, row in rows do
			local entry = result and result.rows[i]
			row.name.Text = if entry then i .. "   " .. entry.name else ""
			row.time.Text = if entry then Hud.format(entry.time) else ""
			row.name.TextColor3 = if entry and entry.userId == Players.LocalPlayer.UserId then C.mint else C.text
		end
		boardNote.Text = if not result then "These times could not be loaded."
			elseif #result.rows == 0 then "No times yet. Yours could be first."
			elseif result.global then "Fastest times from every server."
			else "Fastest times in this server."
	end)
end

function Menu.show(title, words, color)
	heading.Text = title or "GALE SHIFT"
	detail.Text = words or PITCH
	detail.TextColor3 = color or C.dim
	menu.Visible = true
	open("City")
end

-- Where the runner is on the map, or nil when not in the city.
function Menu.here(pos)
	here.Visible = pos ~= nil
	if pos then
		here.Position = UDim2.fromOffset(132 + (pos.X - City.origin.X) * 0.33, 132 + (pos.Z - City.origin.Z) * 0.33)
	end
end

-- Straight after a finish; Menu.earned fills it in when the server answers.
function Menu.result(level, time, words, color)
	last = level.id
	Menu.show(level.name .. " clear", words, color)
	resultLines.Text, resultUnlock.Text = "", ""
	local medal = Progress.medal(level, time)
	local aim = if not medal then "bronze" elseif medal == "bronze" then "silver" elseif medal == "silver" then "gold" else nil
	resultNext.Text = if aim then string.format("%.2fs away from %s.", time - level.medals[aim], aim) else "That is gold. Your ghost is the one to beat now."
	open("Result")
end

-- After finishing from a checkpoint with R: nothing to pay out.
function Menu.practice(level, time)
	last = level.id
	Menu.show(level.name .. " practice", time .. "   from your checkpoint. Full runs from the start are the ones that count.")
	resultLines.Text, resultUnlock.Text = "", ""
	resultNext.Text = "Ready? Take it from the top."
	open("Result")
end

function Menu.earned(result, before)
	local lines, total = {}, 0
	for _, e in result.earned do
		table.insert(lines, string.format("+%d  %s", e[2], e[1]))
		total += e[2]
	end
	table.insert(lines, "= " .. total .. " XP")
	resultLines.Text = table.concat(lines, "\n")
	-- Long lists shrink to fit above the buttons.
	resultLines.TextSize = if #lines > 9 then 13 else 17
	local news = {}
	local rank = Progress.rank(result.profile.xp)
	if before and rank > Progress.rank(before.xp) then
		table.insert(news, "Rank " .. rank .. " reached.")
	end
	for _, o in Progress.Outfits do
		if before and Progress.unlocked(result.profile, o) and not Progress.unlocked(before, o) then
			table.insert(news, "New outfit: " .. o.name .. ".")
		end
	end
	resultUnlock.Text = table.concat(news, "\n")
end

function Menu.say(words, color)
	detail.Text = words
	detail.TextColor3 = color or C.dim
end

function Menu.hide()
	menu.Visible = false
	GuiService.SelectedObject = nil
end

return Menu
