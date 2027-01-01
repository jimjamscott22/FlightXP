# FlightXP: Design

- **Status:** approved by Jamie on 2026-12-30, with small clarifications made while planning (section 16)
- **Date:** 2026-12-30
- **Next document:** `IMPLEMENTATION_PLAN.md`

> FlightXP is a game. Its numbers and checklists are simplified and must never be used to fly a real aircraft.

## 1. Intent

FlightXP is a small, retro-styled flight game where the way to win is to do what the airplane's real pilot would do: the right controls, in the right order, at the right speeds.

The inspiration is the original early-1980s flight simulator: simple shapes outside the window, a big instrument panel, a small Cessna. That game let you fly without caring much whether you flew properly. FlightXP's twist is that it cares, and it makes caring fun.

It is for Jamie's personal use. No app store release is planned.

### Goals

1. A fun, gamified experience: short missions, grades, stars, ranks.
2. Real procedures for one specific plane, a Cessna 172S with round gauges.
3. Mistakes that have believable, memorable consequences.
4. A playable game early, improved in stages.

### Non-goals

- Real flight training or certified accuracy
- Photorealistic graphics, real-world maps, or live weather
- Multiplayer, accounts, or online features
- Air traffic control
- Phone, tablet, or browser versions

### Anti-goals

These would make it a failure even if everything technically worked:

- **It feels like a form.** Ticking boxes with no plane reacting is homework.
- **It fails you without saying why.** Every lost point must be explained in the debrief.
- **Realism beats fun.** When they conflict, fun wins.

## 2. Who decided what

**Jamie decided:**

- The player follows the real procedures of the specific plane
- Fun and gamified, for personal use
- The original flight simulator is the template
- Godot (the repo was created with a Godot `.gitignore`)
- Cockpit approach C: flat panel first, with room for a 3D cockpit later

**Proposed in conversation, no objection raised:**

- One plane, the Cessna 172
- An instructor who coaches early and goes quiet as the player ranks up
- Keyboard and mouse first, gamepad later
- First playable version: cold start, takeoff, one lap, landing, and a grade

**Claude's calls, made in this document.** Change any of them:

- The 172**S** variant with round gauges (section 5)
- No taxiing in the first version (section 4)
- Coaching pauses the game for beginners (section 7)
- Switches start in the wrong position at higher ranks (section 7)
- Instructor speaks in on-screen text, not recorded audio (section 7)
- Score weights, star cutoffs, and rank names (section 8)
- Fictional airport, calm clear weather (section 9)
- Windows 11 and Linux desktop builds (section 12)

## 3. Approaches considered

### Engine

| Option | Trade-off |
|---|---|
| **Godot 4 with GDScript (chosen)** | Visual editor for the panel, free, text-based scene files. A new editor to learn. |
| Three.js | Opens from a link, but menus, sound, and saves are more manual. |
| Ursina | Pure Python, but a smaller ecosystem and performance risk. |
| Unity | Capable, but heavy for a retro solo game. |
| Bevy | Rust, with the steepest climb and frequent breaking changes. |

### Cockpit

| Option | Trade-off |
|---|---|
| A. Flat panel, 3D world | Fastest and clearest, less immersive. |
| B. Full 3D cockpit | Most immersive, but months of modeling before the game is fun. |
| **C. Start with A, leave room for B (chosen)** | Playable early. Costs some discipline: the simulation must never depend on the panel. |

### Flight physics

| Option | Trade-off |
|---|---|
| Godot's physics engine with added forces | Free collisions, but awkward to test without running a scene. |
| **Our own small flight model (Claude's call)** | One plane over flat ground needs no general physics engine. It can be tested quickly without graphics. |
| A professional flight model library | Realistic, but a large integration for accuracy we don't need. |

## 4. What it's like to play

### The screen

```
+------------------------------------------------------+
|  "Forgetting something? Fuel shutoff, push it in."   |
|                                                      |
|            sky / horizon / runway (3D)               |
|                                                      |
+------------------------------------------------------+
| (AIRSPEED) (ATTITUDE) (ALTIMETER) (RPM) | CHECKLIST  |
| (TURN)     (HEADING)  (CLIMB)   (engine | Start      |
|                                  gauges)| [x] Beacon |
|-----------------------------------------| [x] Pump   |
| [MASTER][AVIONICS][PUMP][LIGHTS] (KEY)  | [>] Mixture|
| THROTTLE ===|---   MIXTURE =====|       | [ ] Start  |
| FLAPS [0|10|20|30] TRIM  FUEL  [BRAKE]  | [MAP]      |
+------------------------------------------------------+
```

### A mission, start to finish

1. **Press Play** on the title screen, then **pick a mission** from the logbook. It shows the best grade so far.
2. **Read a short briefing:** the goal, the key speeds, and one tip.
3. **Fly it.** Work the checklist, use the controls, watch the gauges.
4. **Get a debrief:** grade, stars, and a timeline of what went well and what cost points, with the real reason each step matters.
5. **Retry or move on.** Retry must take one click.

### Missions

| # | Mission | Starts | Ends | Length |
|---|---|---|---|---|
| 1 | **Wake Her Up** | Parked, everything off | **Line Up** is pressed after the run-up and before-takeoff checks | 5 min |
| 2 | **Up We Go** | Engine running, run-up done, before-takeoff checks still to do | Level at 1,000 ft above the ground | 5 min |
| 3 | **Back to Earth** | In the air, 3 miles out on final approach | Stopped on the runway | 5 min |
| 4 | **Once Around** | Parked, everything off | Landed, shut down, and secured | 15 min |
| 5 | **It's Gotten Quiet** (second release) | Mid-flight | Engine restarted, or landed without it | 5–10 min |

Missions 1–4 make up the **first playable version**. There is also an unscored **Free Flight** mode from the runway.

**Taxiing is skipped.** The plane starts on a pad beside the runway. A **Line Up** button puts it on the centerline, and becomes available whenever the engine is running. Pressing it before the checks are complete is allowed, and is a mistake the game notices. After landing and stopping, a **Clear Runway** button returns the plane to the pad for the final checklists.

### Unlocking

- Mission 1 is open from the start.
- Missions 2, 3, and 4 each need at least one star on the mission before.
- Mission 5 needs the Private Pilot rank. Choosing more help there is allowed, with the usual two-star cap.
- Free Flight is always open.

## 5. The airplane

A **Cessna 172S with round gauges.** Its published numbers are easy to find, and its fuel-injected engine has a satisfying start routine. It has no carburetor heat and no manual primer.

### Speeds the game teaches

All are indicated airspeed in knots, at maximum weight and sea level.

| Meaning | Value |
|---|---|
| Stall, full flaps | 40 |
| Stall, no flaps | 48 |
| Lift the nose for takeoff | 55 |
| Best angle of climb | 62 |
| Best rate of climb | 74 |
| Best glide | 68 |
| Maximum with flaps 10° | 110 |
| Maximum with flaps 20–30° | 85 |
| Top of normal range | 129 |
| Never exceed | 163 |

### Lap targets

| Leg | Power | Flaps | Speed |
|---|---|---|---|
| Climb | Full | 0° | 74 |
| Downwind | 2,000–2,200 RPM | 0° | 95 |
| Beside the landing point | About 1,500 RPM | 10° | 85 |
| Base | As needed | 20° | 75 |
| Final | As needed | 30° | 65 |

Lap height is 1,000 ft above the ground.

### Controls and gauges

**Controls:** master switch, avionics switch, fuel pump, beacon, landing, taxi, navigation, and strobe lights, ignition key (Off, Right, Left, Both, Start), throttle, mixture, flaps (0, 10, 20, 30), trim, fuel selector (Left, Both, Right), fuel shutoff (In = on, Out = off), parking brake, yoke, rudder, wheel brakes.

**Gauges:** airspeed, attitude, altimeter, turn coordinator, heading, vertical speed, RPM, left and right fuel, fuel flow, oil temperature, oil pressure, vacuum, ammeter.

**Simplifications:** the real split master switch is one switch, and the real pair of avionics switches is one switch.

### Systems and consequences

Systems are simulated, so consequences happen because the plane works that way. They are not scripted punishments. Exact timings below are tuned for play, not taken from the real airplane.

| If you... | Then... |
|---|---|
| Leave the fuel shutoff out | The engine starts on fuel left in the lines, then quits after about 40 seconds at idle, or about 15 at full power |
| Skip priming | The starter turns, but the engine won't catch |
| Prime too long (over 10 seconds) | The engine floods. Mixture to cut-off and wait 20 seconds to clear it |
| Leave the master off | No starter, flaps, fuel gauges, or lights |
| Turn the master off in flight | The engine keeps running, but flaps, fuel gauges, and lights stop |
| Leave the key on Left or Right | The engine runs with roughly 100 fewer RPM |
| Pull the mixture to cut-off | The engine stops |
| Take off with full flaps | The plane lifts early and climbs very poorly |
| Leave the parking brake on | Long, slow takeoff roll, possibly off the end of the runway |
| Exceed a flap speed limit for 3 seconds | Flaps jam where they are |
| Exceed 163 knots for 3 seconds | The airplane breaks up. Mission over |
| Hit a building, a tree, or the water tower | Crash. Mission over |
| Fly too slowly | Stall horn from 5–10 knots above the stall, then the nose drops |

## 6. Procedures

Short names for what the player does, in order. The wording is our own. Items marked **(look)** mean clicking the gauge or control to confirm it. Items marked **(!)** are critical.

1. **Before start:** parking brake set (!), seats and belts, avionics off, fuel shutoff in (!), fuel selector Both (!)
2. **Engine start:** master on (!), beacon on, throttle slightly open, mixture at cut-off, pump on, mixture rich until fuel flow holds for 3–5 seconds, mixture back to cut-off, pump off, key to Start (!), mixture rich as it catches (!), oil pressure rising within 30 seconds (look) (!)
3. **After start:** avionics on, flaps up, altimeter (look)
4. **Run-up:** mixture rich, 1,800 RPM, key to Right (look at RPM), Both, Left (look at RPM), Both (!), engine gauges and vacuum (look), throttle to idle, then 1,000 RPM
5. **Before takeoff:** controls free, trim set for takeoff, fuel selector Both (look) (!), flaps 0° (!), landing and strobe lights on, parking brake off (!), then **Line Up**
6. **Takeoff:** full throttle, airspeed rising (look), lift the nose at 55, climb at 74
7. **Climb and lap:** hold the legs in the section 5 table
8. **Before landing:** fuel selector Both (look), mixture rich (!), landing light on (look), flaps in stages
9. **Landing:** touch down in the first third of the runway, throttle to idle, brake to a stop, then **Clear Runway**
10. **After landing:** flaps up, strobe and landing lights off, trim set for takeoff
11. **Shutdown:** parking brake set (!), throttle 1,000 RPM, avionics off, mixture to cut-off (!), key off (!), master off (!)
12. **Engine failure (second release):** 68 knots (!), fuel shutoff in, selector Both, mixture rich, pump on, key Both, or Start if the propeller has stopped. If it won't restart: pump off, pick a field, 70 knots flaps up or 65 flaps down, then fuel, mixture, key, and master off before touchdown

In the magneto check, a drop of more than 150 RPM on either side, or a difference of more than 50 between them, is a fault. The game's plane is always healthy in the first release.

### How a step is judged

There are three kinds of step:

- **Do:** counts once the plane reaches the required state. It stays counted, so priming still counts after the mixture goes back to cut-off.
- **Hold:** must still be true when the phase ends, such as fuel selector on Both.
- **Look:** the player clicks the gauge or control while its reading is correct. Clicking while it's wrong tells the player so and doesn't count.

Each phase says whether order matters. In an **ordered** phase (engine start, run-up, takeoff, shutdown), skipping ahead costs only the step that was skipped: it earns half credit if done later, nothing if never done. One slip never drags down the steps after it. In an **any-order** phase, sequence is ignored.

Each phase ends on a **trigger** taken from what the player does, not from the checklist being full. Turning on the master switch ends the pre-start checks, ready or not. Some phases also end as soon as every step is done. Unfinished steps at that point become misses. In the air, triggers are positions and actions: passing 1,000 ft, turning onto each leg, being beside the landing point, and touching down.

### Procedures are data

Checklists live in data files, not code, so a second airplane can be added later by writing new files.

```json
{
  "id": "before_start",
  "title": "Before start",
  "ordered": false,
  "ends_when": { "key": "master", "op": "==", "value": true },
  "steps": [
    {
      "id": "fuel_shutoff_in",
      "text": "Fuel shutoff: push in",
      "kind": "hold",
      "critical": true,
      "when": { "key": "fuel_shutoff_in", "op": "==", "value": true },
      "control": "fuel_shutoff",
      "catch": "Forgetting something? Fuel shutoff, push it in.",
      "why": "With the shutoff out, the engine only has the fuel left in the lines."
    }
  ]
}
```

Conditions support comparisons, `all` and `any` groups, and an optional `for_seconds`. A broken file must fail loudly at startup, naming the file and the step.

## 7. The instructor

The instructor speaks in short on-screen captions with a soft chime. Dry humor is welcome. Mockery is not.

| Rank | Before a step | When you miss a critical step | Checklist |
|---|---|---|---|
| **Student** | Highlights the next control and says why | Pauses the game, points at the control | Always shown, with a lap map |
| **Solo** | Nothing | Speaks up, no pause | Always shown, with a lap map |
| **Private** | Nothing | Nothing. The plane does the talking | Opens on request |

- A **miss** is noticed when the phase trigger happens.
- A step fixed within 10 seconds of the instructor's catch earns half credit. The timer stops while the game is paused.
- At Student and Solo, the instructor also speaks up when speed or height stays outside the target band for 3 seconds. These callouts cost nothing by themselves, since the Flying score already covers it.
- While paused, the controls still work. The game resumes when the step is fixed, or when the player clicks **Continue anyway**.
- The player may choose *more* help than their rank gives. Doing so caps that attempt at two stars.
- From Solo rank up, missions that start parked have two or three controls in the wrong starting position, so checklists can't be done on autopilot. The parking brake is never one of them.

## 8. Scoring and progress

Each attempt is graded out of 100.

| Part | What it measures |
|---|---|
| **Procedure** | Steps completed. Critical steps weigh three times as much as others |
| **Flying** | Time spent within the target speed and height for each leg |
| **Landing** | Touchdown gentleness, position, and centerline |

| Mission | Procedure | Flying | Landing |
|---|---|---|---|
| 1 Wake Her Up | 100 | – | – |
| 2 Up We Go | 40 | 60 | – |
| 3 Back to Earth | 25 | 35 | 40 |
| 4 Once Around | 50 | 25 | 25 |
| 5 It's Gotten Quiet | 50 | 25 | 25 |

If mission 5 ends in a successful restart, the landing points move to Procedure.

**Flying bands.** Each leg has a 15-second settling-in period before it counts. Full credit inside the band, sliding to zero at twice its width:

- Climb, base, and final speed: ±5 knots
- Downwind speed: ±10 knots
- Downwind height: ±100 ft

**Landing.**

- Gentleness, half the landing points: full at 150 ft per minute or less, zero at 500
- Position, a quarter: full in the first third of the runway, zero past halfway
- Centerline, a quarter: full within 10 ft, zero at 40 ft

**Mission 5 landings** away from the runway earn full position and centerline points inside any of the marked fields, and none elsewhere.

**Stars:** one at 60, two at 75, three at 90. Any crash gives no stars, but still gets a full debrief.

**A crash is** touching down faster than 700 ft per minute, touching down with a wing or the nose, touching down off the airport grounds outside mission 5, or exceeding 163 knots for 3 seconds. Leaving the runway on the ground is not a crash. It scores zero for landing.

**Ranks,** from total best stars on missions 1–4 (12 available):

| Rank | Stars |
|---|---|
| Student | 0 |
| Solo | 4 |
| Private Pilot | 8 |
| Captain | All 12. A title and bragging rights |

Captain uses the same instructor behavior as Private Pilot. Ranks are never lost.

## 9. World, look, and sound

- **One fictional airport** at sea level on flat ground, with a 5,000 × 100 ft runway numbered 09/27. All missions use runway 09 with left turns.
- **Landmarks for judging turns:** a lake, a small town, a road, a water tower, and fields.
- **Weather:** calm, clear, daytime.
- **Look:** flat colors, simple shapes, visible horizon, crisp readable gauges. It should feel like a loving nod to the early 1980s, not a copy.
- **View:** forward by default, with keys to look left, right, and behind. Looking left matters, because that's where the runway is during the lap. The panel stays visible.
- **Sound:** engine pitch that follows RPM, starter, wind, stall horn, switch clicks, tire chirp, chime.

The repository is public. Every asset must be original or openly licensed, with its source recorded. Nothing comes from the original flight simulator.

## 10. Controls

| Action | Keys |
|---|---|
| Pitch and roll | Arrow keys |
| Rudder | Z / X |
| Throttle | Page Up / Page Down |
| Mixture | Home / End |
| Flaps up / down | F / V |
| Trim nose down / up | T / G |
| Wheel brakes | B (hold) |
| Look left / right / behind | Q / E / S (hold) |
| Checklist | C |
| Pause | Esc |

- Every panel control works by mouse. The mouse wheel also adjusts throttle, mixture, and trim.
- Down arrow pulls the nose up, as in a real yoke. An option inverts it.
- Held keys ease the yoke in and it re-centers on release, so keyboard flying isn't twitchy.
- **Turn assist** is on by default and coordinates the rudder. It never costs points.
- Keys can be remapped later. A gamepad comes after the first version.

## 11. How it's built

The rule that makes cockpit approach C work: **the simulation never knows the panel exists.**

```
 Keyboard / panel clicks
          |
          v  commands ("set fuel_shutoff_in to true")
 +-------------------- SIMULATION -------------------+
 |  Systems (fuel, electrics, engine) -> Flight model |
 |                      |                             |
 |                      v                             |
 |               Airplane state                       |
 |                      |                             |
 |      Referee -> Instructor      Scorekeeper        |
 +----------------------|-----------------------------+
                        v  state and events (read only)
      Panel    Outside view    Sound    Debrief
```

| Part | Job | Must not |
|---|---|---|
| **Airplane state** | Holds every control position and reading | Contain rules |
| **Systems** | Turns controls into fuel, power, and engine behavior | Know about missions |
| **Flight model** | Turns power, controls, and air into motion | Know about switches |
| **Referee** | Judges the procedure files against state and commands | Change the airplane |
| **Instructor** | Decides what to say, based on rank and the referee's findings | Judge anything itself |
| **Scorekeeper** | Turns findings and flight history into points and debrief lines | Change the airplane |
| **Mission runner** | Sets the start, runs the clock, ends the mission | Draw anything |
| **Panel, view, sound** | Show state and send commands | Hold game rules |

- The simulation is plain GDScript that doesn't depend on scenes or nodes, so it runs in tests without graphics.
- It advances in fixed steps. The same commands always give the same flight. Random starting switches come from a recorded seed.
- The panel changes the airplane only by sending commands. Replacing it with a 3D cockpit later means a new way to send the same commands and show the same state.

### Flight model

A rigid airplane with lift, drag, thrust, gravity, stall behavior, and simple wheel contact on flat ground.

The game treats indicated airspeed as true at sea level. That makes some lift values look higher than a textbook's, which is fine because the player sees the right numbers.

Starting values. A quick calculation puts climb, glide, top speed, stall, and takeoff roll inside the targets below:

| Value | Start with |
|---|---|
| Mass | 1,157 kg (2,550 lb), constant |
| Wing area / span | 16.2 m² / 11.0 m |
| Maximum lift coefficient | 1.88 flaps up, 2.70 full flaps |
| Base drag coefficient | 0.035 |
| Extra drag from an idling or stopped propeller | 0.015 |
| Lift-induced drag efficiency | 0.75 |
| Engine | 180 hp |
| Propeller efficiency | About 0.60 at 74 knots, 0.78 at 120 |

The separate propeller drag is what lets the plane match both its cruise and its glide.

**It must hit these targets.** The climb, cruise, glide ratio, and takeoff roll figures are approximate and set for feel. The builder may adjust starting values to meet them.

| Test | Target |
|---|---|
| Stall, flaps up / full flaps | 48 / 40 knots, ±2 |
| Climb rate at 74 knots, full power | 730 ft per minute, ±100 |
| Best glide speed, engine off | 68 knots, ±4 |
| Glide ratio at 68 knots | About 9 to 1, ±1 |
| Top level speed | 122 knots, ±6 |
| Takeoff roll, no flaps | 1,000 ft, ±250 |
| Downwind, 2,100 RPM, level | 95 knots, ±8 |

### Saved progress

Best grade and stars per mission, rank, and settings are saved locally in one versioned file. If the file is damaged, the game keeps a backup, starts fresh, and tells the player.

## 12. Platform and testing

- **Engine:** Godot 4.8, with GDScript. The exact version is pinned in the README.
- **Targets:** Windows 11 and Linux desktop, 1280 × 720 and up, 60 frames per second on a typical laptop.
- **Tests run from the command line** without graphics and return a failing exit code when something breaks.

What to test:

1. **Flight targets:** every row in the table above.
2. **Systems:** every row in the consequences table.
3. **Referee:** done, early, missed, caught, and fixed steps, and each kind of step.
4. **Procedure files:** all load, and every control and state name exists.
5. **A scripted perfect pilot** completes missions 1–4 with three stars.
6. **A scripted careless pilot** leaves the fuel shutoff out, and the engine quits.

The scripted pilots double as proof that every mission can be beaten.

## 13. Build order

Each stage ends with something playable.

| Stage | You can... |
|---|---|
| **1. Cold start** | Sit at the panel, work the switches, start the engine, and be graded. Mission 1 |
| **2. First flight** | Fly freely around the airport with working gauges |
| **3. Takeoff and landing** | Play missions 2 and 3, graded on flying |
| **4. The full lap** | Play mission 4 with ranks, the fading instructor, and the full debrief. **First playable version** |
| **5. Engine failure** | Play mission 5 |

Stage 1 comes first on purpose. It tests whether procedures are fun before any effort goes into flying.

**Later ideas, not designed here:** 3D cockpit, gamepad, wind and weather, taxiing, night flying, random faults, a second airplane.

## 14. Left to the builder

- File and folder layout, class names, and Godot scene structure
- Exact art, colors, fonts, and gauge drawing, within section 9
- Instructor lines and debrief wording, within section 7
- Simulation step rate and math method, as long as section 12 passes
- Test tooling

## 15. References

Used for facts only. No text is copied.

- [University of Dubuque: Cessna 172S normal and emergency checklists](https://www.dbq.edu/media/Academics/Aviation/Forms/Cessna-172S---Normal-and-Emergency-Checklists.pdf)
- [University of Dubuque: C172-SP operating procedures](https://dbq.edu/media/Academics/VPAcademicAffairs/AcademicDepartments/Aviation/C172S-Private-and-Commercial-SOP.pdf)
- [Leading Edge Aviation: Cessna 172S checklist and speeds](https://leaviation.com/wp-content/uploads/2016/11/Cessna_172S_Checklist_revised_11-2-12.pdf)
- [Fly Away Simulation: 172 speeds by model](https://flyawaysimulation.com/ask/answers/cessna-172-model-v-speeds-limitations/)
- [Godot: command line reference](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html)

## 16. Clarifications made while planning

These were found while working out the details, after Jamie approved the design:

1. **Pre-start checks end at the master switch,** not the key. The master, fuel pump, and priming steps all come before the key, so the old trigger made two phases overlap.
2. **Out-of-order steps cost only the skipped step.** Under the old wording, forgetting the beacon would have halved the credit for every step after it.
3. **Some phases end once every step is done,** so the player isn't left waiting.
4. **Flying legs get 15 seconds to settle** before scoring, because no one changes speed instantly.
5. **Mission 5 field landings** needed a position rule, since there is no centerline in a field.
