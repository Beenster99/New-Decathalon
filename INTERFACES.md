# Interfaces for every build thread

The lead merges everything into `main`. If something here blocks you, message the lead thread with the change you want.

## Start

```
git clone https://github.com/Beenster99/New-Decathalon ~/game && cd ~/game    # attach it first: add_repo, access push
audio/fetch_licensed.sh       # sounds that may not be in a public repository
git config user.name "<area>"; git config user.email noreply@anthropic.com
tools/check.sh                # import, tests, one race without a screen
tools/get_main.sh             # later: rebase on the newest main
tools/deliver.sh <area>       # commit first; rebases, checks and hands area/<area> to the lead; then message the lead thread
tools/shot.sh out.png 6 --auto   # a real picture; needs: apt-get install -y mesa-vulkan-drivers
```

## Rules

- **Engine: Godot 4.7.2 stable.** Not 4.8. Typed GDScript, tabs, Jolt, Forward+.
- Work only inside your own folders. Only the lead changes shared files and pushes to `main`.
- Tests go in `<area>/tests/test_*.gd`. Each `test_` method returns "" when it passes and a sentence when it fails.
- **An original game.** Our own athletes, stadium, screens, event presentation and music. No real person's name or likeness, and nothing recreated from an older athletics game: no screens, characters or tunes.
- **No voice chat.** The person decided this.
- The title lives in `project.godot` (`application/config/name`) and nowhere else in the code. Read it from ProjectSettings.
- Text is plain, short British English. From stage 1, nothing a player sees in a delivered build is a placeholder.
- Assets are made here or carry a licence that allows use in a game. List each one in `CREDITS.md`.
- **The repository is public.** Commit only our own work and assets whose licence allows redistribution. Never commit names, addresses, keys or room codes.
- **ElevenLabs sounds never go into git.** Their terms forbid handing them out as loose files. Put them in `/mnt/project-files/audio-licensed/`, which `audio/fetch_licensed.sh` copies to `audio/licensed/`. Commit the script that makes them. Code must cope when they are missing.
- **The person does not test or approve stages.** They asked for work to be merged and carried on without them. So the checks have to be good: tests for what can be measured, pictures for what can only be seen, and a frank look at both before you deliver.
- ElevenLabs: about $11 at list price for the whole game. Stock voices only. Keep each prompt or line in a script beside the sound, so that it can be made again.
- No single file over 95 MB.
- Budget: 60 frames a second at 1080p on a GTX 1660, with 28 athletes and a full stadium.

## Who owns what

| Path | Thread | What others rely on |
| --- | --- | --- |
| `project.godot`, `core/`, `tools/`, this file | lead | `SportEvent`, `Scoring`, `Rivals`, `Heats`, `Contest`, `game.tscn` |
| `net/`, autoload `Net` | online | Signals and members in `net/net_session.gd` |
| `events/running/` | running | `RunDrive`, used by every run-up; computer rivals |
| `events/jumping/` | jumping | |
| `events/throwing/` | throwing | |
| `athletes/` | athletes | `Athlete.pose(move, progress, speed)`, `set_look(look)` |
| `stadium/` | stadium | `TrackPlan`: every line, pit and circle that an event measures from |
| `ui/`, autoload `Settings`; `audio/`, autoload `Audio` | screens and sound | Input actions, `get_value`, `Hud`, `Audio.cue(name, data)` |

Autoload order: Settings, Net, Audio.

## Conventions

- 1 unit = 1 metre. Seconds, metres and metres a second everywhere. Results are seconds for races, metres for field events, jumps included.
- The start of the home straight is z = 0 and athletes run towards -Z. x = 0 is the middle of the straight, y = 0 the track. Lanes count from 1.
- An athlete's origin is on the ground between the feet, facing -Z.
- Physics layers: 1 ground, 2 athletes, 3 equipment (hurdles, bars), 4 implements (shot, discus, javelin). 120 steps a second.
- Jolt moves hurdles, bars, falls, landings and loose things. Running speed and flight are our own code, so that a mark depends on the player. Never let a Jolt result decide a mark on two computers separately: the entrant's own computer decides and sends it.

## Events

Every event extends `SportEvent` in `core/sport_event.gd`. Its file name is already listed in `EVENTS` in `core/game.gd`, and it can be played as soon as the file exists: `-- --event=shot_put`. Everything else works with that class and never asks which event is running.

1. `setup(entrants, options)` places the athletes.
2. `start_at(clock)` sets the event clock. In races 0 is the gun.
3. `press` and `release` bring the local player's keys with the exact time they went down. Use that time, not the time of the step.
4. `advance(delta)` runs one fixed step.
5. `entrant_state`, `apply_entrant_state` and `apply_attempt` carry an athlete to and from other computers. `EventLink` in `net/` does all the sending. An event calls `record()` and emits `attempt_ended` and moments only for entrants of kind `local` and `rival`; EventLink records the remote ones. The exact rules are above each method.
6. `hud(entrant)` says what the screen should show, so that no screen needs to know the event. Screens and sound draw it in one style.
7. `autoplay(entrant, skill)` plays the event decently without a person. `tools/check.sh` runs every event this way and wants 400 to 1300 points.
8. `record(entrant, mark, status)` once each. The base class rounds, gives points and emits `finished`.

Field events: each player has the pit or circle to themselves on their own screen, all at the same moment. Others' marks arrive while you play, and between your attempts you watch one rival's or player's attempt. Three attempts. In the high jump and pole vault each player chooses the next height from one shared list and is out after three failures in a row. Every attempt must start within 30 seconds, so that nobody holds up the others.

In races `entrant_state` always has `d`, the metres covered: the display orders the runners by it. The option `gameplay/light_tapping` makes running ask for fewer taps, and `RunDrive` reads it.

`moment(name, data)` tells cameras, sound and commentary what happened. In use: `gun`, `false_start {id}`, `finish {id, mark}`. Agreed for later: `marks`, `set`, `attempt_start {id, attempt}`, `take_off {id}`, `landing {id, mark, shown}`, `release {id}`, `foul {id, why, shown}` (`shown` is false when that attempt is not the one on screen), `plant {id}`, `arch {id}`, `reach {id}`, `raise {id, height}`, `clearance {id, height}`, `bar_down {id}`, `hurdle_down {id}`, `lead_change {id}`, and in the 1500 m `bell` and `kick {id}`. `clearance` in the hurdles also carries `clean`. Add new names here.

Moves for `Athlete.pose`: `stand`, `set`, `run`; asked for by events when `Athlete.has_move(move)` says yes: `marks`, `dip`, `hurdle`, `stumble`, `tired_run`, `stand_start`, `lj_flight`, `lj_land`. Add new names here.

A picture of a move must come from `progress`, never from a clock of its own, so that every computer draws the same step.

## Online play

- One player hosts. Room codes, introductions through ntfy.sh, address finding, router opening and the connection test are copied from Venturer 0.9.2 and are already in `net/`. Voice files were left out on purpose. `net_session.gd` is a stand-in: stage 1 brings over joining, identity checks and rejoining from Venturer's, without stations, crew, patrols, votes or voice.
- Room codes use this game's own prefixes (`ndg-room-v1`, `nd`), so the two games never meet. ntfy.sh allows 250 messages a day from each home across both.
- Each computer runs its own player's athlete. The host sets one shared start moment, checks that marks are possible, and keeps the official list. Each computer times its own race from its own gun, so ping gives no advantage.
- Up to eight players. In field events everyone takes attempts at the same time.
- From stage 3 the host saves after every event.

## Rivals and heats

- Up to 20 computer rivals besides the players, chosen in number when a contest is set up. Each is an invented person with their own model and nationality: never a real athlete's name or likeness.
- `athletes/rivals.json` is the only list: name, country, figure, height, build, skin, hair, kit, and four skills from 0 to 1. The athletes thread makes a distinct model for each from it, and may add keys.
- `Rivals.mark()` in `core/` gives the mark a rival is good for. The event plays it out so that the athlete visibly runs, jumps or throws that mark, with its own small tactics on the way. It is the same on every computer; the host's list is official.
- `Heats.plan()` splits races in lanes into heats of eight, with all players in the first. Other heats are shown as results, and may be watched. The 1500 m is one race for all, up to 28 athletes, which is the hardest moment for speed: use simpler models at a distance.
- In field events rivals take attempts alongside the players and their marks arrive as they are made.

Races: a false start holds the runner for 0.7 s after the gun. Whoever is still running at the limit gets `dnf`: 30 s, 100 s for the 400 m, 40 s for the hurdles, 480 s for the 1500 m. The 1500 m clock runs at twice real time, so checks on elapsed time must use `event.race_clock()`. `hud()` also gives `place`, `field`, `standing [{id, name, lane, gap}]`, and in the 1500 m `laps` and `kick_ready`. Meter ids: `speed`, `energy`, `jump`, `power`, `release`.

## Stadium

One stadium is built at the start and kept for the whole contest. It is in group `stadium`. `show_on_screen(title, rows)` writes up to eight short rows on the big screen, `crowd.excite(level, seconds)` and `crowd.start_wave()` move the crowd, which also reacts by itself to moments passed to `Audio.cue()`.

The stadium also has `set_time(name)`, `set_weather(grey, rain)` and `set_quality(0, 1 or 2)`. It picks time and weather itself from the contest's seed, and weather never changes a mark. `Audio.cue("rain", {level})` arrives at every event start, 0 when dry.

## Contest

`Contest` in `core/contest.gd` holds the whole competition: players, rivals, the next event, results and `standings()`. `to_data()` and `from_data()` are what the host saves after each event and sends to a returning player. `Net.contest` is the one under way, the same on every computer: the host calls `Net.start_contest(options)`, then `Net.start_event()` for each event in turn, and results are already in it when `result_received` fires. An event only ever sees `field_for(event)` and `options_for(event)`.

## Flow

`Net.host_session` or `join_session`; host calls `Net.start_contest(options)` and `Net.start_event()`; every computer gets `event_starting`, loads, and calls `Net.report_loaded()`; `event_clock_set` starts the clock everywhere; each sends `send_result`; the host's list arrives as `result_received`.
