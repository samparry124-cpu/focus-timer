# Gale Shift

A first-person free-running game for Roblox. A storm is rolling in over a neon megacity,
and you cross the rooftops against the clock: wall-runs, vaults, slides, cables and columns
of rising air.

It is an original game, with its own setting, look and courses.

## Play it

1. Open `GaleShift.rbxlx` in Roblox Studio.
2. Press **Play** (F5). The city is built when the game starts, so the editor view is empty
   until then.

To save best times between sessions, publish the place and turn on **Game Settings →
Security → Enable Studio Access to API Services**.

| Move | Keyboard | Gamepad |
|---|---|---|
| Sprint (uses stamina) | Left Shift | L2 |
| Jump, climb, wall-run, leap | Space | A |
| Slide; tap just before a big landing to roll | Left Ctrl or C | B |
| Turn round | Q | X |
| Last checkpoint | R | Y |
| Restart the course | T | D-pad up |
| Menu | M | D-pad down |

Phones and tablets get on-screen buttons, where sprint is a toggle. Low rails are vaulted and ledges are grabbed for you.

The city is built by the game's own code from plain parts. Nothing comes from the Toolbox or the
web, so there are no outside scripts in the place.

The menu has a graphics setting (Low, Medium, High). The game also lowers it by itself if it
runs slowly, until you pick one.

## Change it

- `src/shared/Motor.luau`: how movement feels. Every number is in the table at the top.
- `src/shared/Levels.luau`: the courses, medals and hints.
- `src/client/Graphics/`: everything you see. `Kit` has the colours, `Course` dresses the route,
  `Skyline` and `Signs` build the city, and `Sky`, `Rain` and `Traffic` bring it to life.
- `src/client/`: camera, hands, sound, controls and menus.

Build with [Rojo](https://rojo.space), and test with [Lune](https://github.com/lune-org/lune):

```
rojo build default.project.json -o GaleShift.rbxlx
lune run tests/run.luau
```

The tests run the real movement code without Roblox. A bot has to finish every course from
every checkpoint, so they fail if a change makes a jump impossible. Move a course's `L.go`
waypoints along with its platforms.
