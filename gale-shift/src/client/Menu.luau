-- The menu between runs: courses, today's jobs, outfits, fastest times, settings,
-- and what the last run earned.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Progress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progress"))
local Hud = require(script.Parent:WaitForChild("Hud"))

local Menu = {}
local C, make, label, corner = Hud.Colors, Hud.make, Hud.label, Hud.corner
local TABS = { "Courses", "Jobs", "Outfits", "Fastest", "Settings" }
local PITCH = "A storm is coming in. Pick a shift and outrun it over the neon."

local menu, heading, detail, rankText, rankFill, streakText, tierButton
local pages, tabs, cards, jobs, outfits, rows = {}, {}, {}, {}, {}, {}
local levels, on, boardNote
local board, boardTicket = 1, 0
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
		b.BackgroundColor3 = if key == name then Color3.fromRGB(20, 96, 124) else C.panel
	end
	if name == "Fastest" then
		Menu.loadBoard(board)
	end
	if UserInputService.GamepadEnabled and menu.Visible then
		GuiService.SelectedObject = if name == "Result" then nextButton elseif name == "Courses" then cards[1].button else tabs[name]
	end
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
	for i, level in ipairs(levels) do
		button(page, (i - 1) * 197, 0, 188, 30, level.name).Activated:Connect(function()
			Menu.loadBoard(level.id)
		end)
	end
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
	local speeds = { 1, 1.5, 2, 0.5, 0.75 }
	cycle("Look speed", { "normal", "fast", "fastest", "slowest", "slow" }, function(i)
		on.sensitivity(speeds[i])
	end)
	text(page, 2, 176, 776, 20, "WASD move    SHIFT sprint    SPACE jump, climb    CTRL or C slide, roll    Q turn round", 15, C.text)
	text(page, 2, 200, 776, 20, "R last checkpoint and reset timer    T restart course    J join a race    M menu", 15, C.dim)
	text(page, 2, 224, 776, 20, "Gamepad: L2 sprint, A jump, B slide, X turn, Y checkpoint, D-pad menu, restart, race", 15, C.dim)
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

function Menu.start(allLevels, callbacks)
	levels, on = allLevels, callbacks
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
		tabs[name] = button(box, (i - 1) * 157, 94, 149, 32, name)
		tabs[name].Activated:Connect(function()
			open(name)
		end)
	end
	for name, build in { Courses = coursesPage, Jobs = jobsPage, Outfits = outfitsPage, Fastest = boardPage, Settings = settingsPage, Result = resultPage } do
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
			elseif o.outfit.streak then o.outfit.streak .. " days in a row"
			else "Rank " .. o.outfit.rank
	end
end

function Menu.loadBoard(id)
	board = id
	boardTicket += 1
	local mine = boardTicket
	boardNote.Text = levels[id].name .. ": loading"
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
		boardNote.Text = levels[id].name
			.. ": "
			.. (
				if not result then "could not be loaded."
				elseif #result.rows == 0 then "no times yet. Yours could be first."
				elseif result.global then "fastest times from every server."
				else "fastest times in this server."
			)
	end)
end

function Menu.show(title, words, color)
	heading.Text = title or "GALE SHIFT"
	detail.Text = words or PITCH
	detail.TextColor3 = color or C.dim
	menu.Visible = true
	open("Courses")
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
