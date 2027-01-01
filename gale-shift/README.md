# Gale Shift

A first-person free-running game for Roblox. A storm is rolling in over a neon megacity,
and you cross the rooftops against the clock: wall-runs, vaults, slides, washing lines, drainpipes
and columns of rising air. Roam an open city of a hundred buildings, or run three set courses.

It is an original game, with its own setting, look and courses.

## Play it

1. Open `GaleShift.rbxlx` in Roblox Studio.
2. Press **Play** (F5). The city is built when the game starts, so the editor view is empty
   until then.

To save progress between sessions and get a fastest-times board across servers, publish the place and turn on **Game Settings →
Security → Enable Studio Access to API Services**.

| Move | Keyboard | Gamepad |
|---|---|---|
| Sprint (uses stamina) | Left Shift | L2 |
| Jump, climb, wall-run, leap | Space | A |
| Slide; tap just before a big landing to roll | Left Ctrl or C | B |
| Turn round | Q | X |
| Last checkpoint, and reset the timer | R | Y |
| Restart the course | T | D-pad up |
| Start a trial, or open the map in a hideout | E | R1 |
| Menu and city map | M | D-pad down |
| Join a race | J | D-pad right |

Just move the mouse to look. Look speed is in the settings.

A time from **R** part-way through is practice and is not recorded, because it covers only part of
the course. Falling puts you back at the checkpoint without touching the timer.

Phones and tablets get on-screen buttons, where sprint is a toggle. Low rails are vaulted and ledges are grabbed for you.

## What there is to do

- **The open city:** four districts of rooftops, every one linked to the next. Seventeen buildings
  can be run through: in at one side, over the counter, out at another, or up the vent to the roof.
- **Time trials:** eight in the city. Run to a marker, press E and touch each gate in order; the way
  between them is up to you. You carry on from the finish with no menu in the way. In a trial, R
  and T both take you back to the start with the timer at zero.
- **Washing lines:** empty ones are strung between the buildings. Jump for one to ride it, either way:
  fast downhill, and the clip winds you back up. Jump again to let go.
- **Skyscrapers:** 23 of them, and you can climb the outside. Jump between the window units (PTACs) and the
  cleaners' platforms, which have no cleaners on them, then take the pipe to the roof.
- **Pipes:** run or jump into one to hold on. Forward climbs, back climbs down, Jump pulls up faster, Slide
  drops. Look sideways or away and press Jump to leap off.
- **Guide line:** dashes of orange light show one way to where you are headed. It can be turned off.
- **Hideouts:** four. Find one on foot and you can travel back to it from the map.
- **Flow:** link different moves without stopping to build a multiplier, up to x4.
- **Ghosts:** race your own best run, or the fastest runner's.
- **Sparks:** five hidden on each course and 37 in the city, which are kept as soon as you touch them.
- **Ranks and outfits:** every finished run pays XP. Outfits change colours only, never speed.
- **Jobs:** three a day, the same for everyone, plus a bonus for playing on days in a row.
- **Races:** start one from the menu, or join when one opens. They need two runners.

The city is built by the game's own code from plain parts. Nothing comes from the Toolbox or the
web, so there are no outside scripts in the place.

The menu has a graphics setting (Low, Medium, High). The game also lowers it by itself if it
runs slowly, until you pick one.

## Change it

- `src/shared/Motor.luau`: how movement feels. Every number is in the table at the top.
- `src/shared/Levels.luau`: the courses, medals and hints.
- `src/shared/City.luau`: the open city as data. Roof heights, which buildings have an inside, what
  furnishes them, hideouts and trials are tables near the top and bottom; the links between roofs
  are worked out from the heights.
- `src/client/Roam.luau`: markers and the guide line.
- `src/client/Graphics/Sky.luau`: how bright the night is. `Ambient`, `OutdoorAmbient` and
  `ExposureCompensation` at the top do most of it.
- `src/client/Graphics/`: everything you see. `Kit` has the colours, `Course` dresses the route,
  `Skyline` and `Signs` build what surrounds it, `Town`, `Furniture` and `Climb` build the open city around
  the runner as they move, `Heli` flies the police helicopters and their searchlights, and `Sky`, `Rain` and `Traffic` bring it to life.
- `src/shared/Flow.luau` and `src/shared/Progress.luau`: what moves score, and XP, jobs and outfits.
- `src/server/`: saving, checking finished runs, the board and races.
- `src/client/`: camera, hands, sound, controls and menus.

Build with [Rojo](https://rojo.space), and test with [Lune](https://github.com/lune-org/lune):

```
rojo build default.project.json -o GaleShift.rbxlx
lune run tests/run.luau
lune run tests/city.luau            # or in parts side by side: links 1/3, links 2/3, links 3/3, trials
lune run tests/play.luau
```

`play.luau` plays the whole game, server and client, against stand-in Roblox services.
`city.luau` makes the bot run every link between two roofs, every trial, and then play carelessly to look
for places to get stuck. `run.luau` runs the real movement code. A bot has to finish every course from
every checkpoint, so they fail if a change makes a jump impossible. Move a course's `L.go`
waypoints along with its platforms.
