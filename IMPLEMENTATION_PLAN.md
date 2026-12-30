# FlightXP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a retro Cessna 172S game that grades the player on following the real pilot's procedures.

**Architecture:** A scene-free simulation (`src/sim`) advances in fixed 1/120 s ticks and changes only through commands. A rules layer (`src/rules`) reads simulation state and judges data-driven checklists. The Godot panel, 3D view, and sound (`src/ui`) send commands and display state, and hold no game rules.

**Tech Stack:** Godot 4.8, GDScript with static typing, JSON data files. No add-ons.

**Spec:** [`SPEC.md`](SPEC.md). Read both. Where they differ on a number, the spec wins, except that the flight coefficients in Task 9 replace the spec's starting values.

## Global Constraints

- Godot **4.8**, GDScript only. State the exact version in `README.md`.
- Windows 11 and Linux desktop, 1280 × 720 and up, 60 frames per second on a typical laptop.
- Nothing in `src/sim` or `src/rules` may extend `Node`, use autoloads, or read `Input`, `Time`, or the scene tree. Use `RefCounted`.
- `src/ui` changes the airplane only through `Simulation.command()`, `Simulation.look()`, `Simulation.line_up()`, and `Simulation.clear_runway()`.
- The same seed and commands must give the same flight. Randomness comes only from a seeded `RandomNumberGenerator`.
- Every asset is original or openly licensed and listed in `ASSETS.md` with its source. Nothing comes from the original flight simulator.
- Every lost point has a plain-language reason in the debrief.
- The title screen says: "A game, not flight training. Never use it to fly a real aircraft."

## Review Focus

Situations the spec implies but doesn't spell out, most likely first. Each has a test in the named task.

1. **The window loses focus while a key is held.** Flight inputs release and the game pauses, so the plane doesn't keep rolling. (Task 11)
2. **The player bounces on landing.** The hardest touchdown is scored, not the last gentle one. (Task 12)
3. **The engine quits mid-checklist and is restarted.** The mission can still be finished. (Task 5)
4. **The player turns the wrong way on the lap.** Landing still moves the mission forward. Missed legs score zero and nothing gets stuck. (Task 14)
5. **The computer hitches for several seconds.** The simulation drops the lost time instead of racing to catch up. (Task 1)

## File Structure

```
project.godot  README.md  ASSETS.md
src/sim/
  airplane_state.gd    every control position and reading; no rules
  systems.gd           electrics, fuel, engine, flaps, gauges
  flight_model.gd      forces and motion
  simulation.gd        commands, fixed ticks, line up / clear runway
src/rules/
  condition.gd         evaluates JSON conditions
  procedure.gd         Procedure and Step data
  data_loader.gd       loads and validates JSON
  referee.gd           judges steps and phases
  instructor.gd        chooses captions, pauses, highlights
  scorekeeper.gd       points, stars, debrief lines
  crash_rules.gd       what counts as a crash
  mission_runner.gd    start, tick order, end
  progress.gd          save file, ranks, unlocks
src/ui/
  main.tscn/.gd        screen switching
  logbook, briefing, debrief, flight   (.tscn/.gd each)
  panel/               panel.tscn/.gd, gauge.gd, panel_switch.gd, checklist.gd, lap_map.gd
  world/               world.tscn/.gd
  flight_input.gd      keys to smoothed inputs
  sound_board.gd
data/procedures/*.json   data/missions/*.json   data/world.json
tests/run_tests.gd  tests/test_case.gd  tests/test_*.gd  tests/scripted_pilot.gd
```

## Running tests

```bash
godot --headless --import                       # once, and after adding a class_name
godot --headless -s tests/run_tests.gd          # everything
godot --headless -s tests/run_tests.gd -- referee   # files whose name contains "referee"
```

"Run the tests" below means the second command. **Pass** means the last line is `N passed, 0 failed` and the exit code is 0.

---

# Stage 1: Cold start

### Task 1: Project, test runner, airplane state, commands

**Files:**
- Create: `project.godot`, `README.md`, `ASSETS.md`, `src/sim/airplane_state.gd`, `src/sim/simulation.gd`, `tests/run_tests.gd`, `tests/test_case.gd`, `tests/test_simulation.gd`

**Interfaces — Produces:**
- `class_name TestCase extends RefCounted`: `check(ok: bool, message: String)`, `near(actual: float, expected: float, tolerance: float, message: String)`, `done()`
- `class_name AirplaneState extends RefCounted`: a typed variable for each key below; `get_value(key: String) -> Variant`; `static func has_key(key: String) -> bool`; `static func is_control(key: String) -> bool`
- `class_name Simulation extends RefCounted`: `state: AirplaneState`, `const TICK := 1.0 / 120.0`, `time: float`, `command(key: String, value: Variant) -> bool`, `look(key: String)`, `take_looks() -> Array[String]` (returns and clears), `tick()`, `advance(delta: float) -> int` (ticks run)

**Control keys**

| Key | Type | Values |
|---|---|---|
| `master`, `avionics`, `fuel_pump`, `beacon`, `landing_light`, `taxi_light`, `nav_light`, `strobe`, `parking_brake`, `wheel_brakes`, `belts_fastened`, `fuel_shutoff_in` | bool | |
| `ignition` | String | `OFF` `R` `L` `BOTH` `START` |
| `fuel_selector` | String | `LEFT` `BOTH` `RIGHT` |
| `flaps_lever` | int | 0, 10, 20, 30 |
| `throttle`, `mixture` | float | 0 to 1 |
| `trim`, `pitch_input`, `roll_input`, `rudder_input` | float | −1 to 1. Positive is nose up, right, right |

**Reading keys**

- Motion: `airspeed_kt`, `altitude_ft` (above ground, 0 when parked), `vertical_speed_fpm`, `heading_deg`, `pitch_deg`, `bank_deg`, `turn_rate_dps`, `slip`, `east_ft`, `north_ft`, `on_ground`, `stalled`, `stall_horn`
- Engine: `rpm`, `engine_running`, `power_fraction`, `fuel_flow_gph`, `oil_pressure_psi`, `oil_temp_f`, `vacuum_inhg`, `ammeter_a`
- Fuel and flaps: `fuel_left_gal`, `fuel_right_gal`, `fuel_left_gauge`, `fuel_right_gauge`, `flaps_deg`, `flaps_jammed`
- Events: `lined_up`, `cleared_runway`, `touchdown_count`, `broken_up`
- Not available to conditions: `position`, `velocity`, `basis`, `angular_velocity`, and engine internals

- [x] **Step 1: Create the project.** Main scene `src/ui/main.tscn` (an empty `Control` for now), window 1280 × 720 with stretch mode `canvas_items`, aspect `expand`.

- [x] **Step 2: Write the runner.** `run_tests.gd` extends `SceneTree` and works in `_initialize()`. It runs every `test_*` method on a new instance of each `tests/test_*.gd` file (skipping `test_case.gd`), reads the filter from `OS.get_cmdline_user_args()`, and calls `quit(1)` on any failure.

  GDScript runtime errors abandon a function without failing the process, so **every test must end with `done()`, and the runner fails any test that didn't reach it.** A file that doesn't load, or a filter that matches nothing, is also a failure.

- [x] **Step 3: Prove the runner can fail.** Temporarily add one test with `check(false, "x")` and one that calls a method on `null`. Expected: both reported as failed, exit code 1. Remove them.

- [x] **Step 4: Write the failing tests** in `tests/test_simulation.gd`

```gdscript
func test_command_sets_a_control():
	var sim := Simulation.new()
	check(sim.command("master", true), "accepted")
	check(sim.state.master, "master is on")
	done()

func test_bad_commands_are_refused():
	var sim := Simulation.new()
	check(not sim.command("airspeed_kt", 100.0), "readings can't be set")
	check(not sim.command("no_such_key", true), "unknown key")
	check(not sim.command("ignition", "SIDEWAYS"), "unknown position")
	check(not sim.command("flaps_lever", 15), "no such detent")
	done()

func test_ranges_are_clamped():
	var sim := Simulation.new()
	sim.command("throttle", 4.0)
	near(sim.state.throttle, 1.0, 0.0, "throttle tops out at 1")
	done()

func test_a_long_hitch_is_dropped():
	var sim := Simulation.new()
	check(sim.advance(5.0) == 30, "at most 0.25 s of catch-up")
	check(sim.advance(0.0) == 0, "the rest was discarded")
	done()
```

- [x] **Step 5: Run the tests.** Expected: these four fail.
- [x] **Step 6: Implement `AirplaneState` and `Simulation`.** `advance` accumulates time, caps the accumulator at 0.25 s, and calls `tick()`. For now `tick()` only adds `TICK` to `time`.
- [x] **Step 7: Run the tests.** Expected: pass.
- [x] **Step 8: Commit** `add project, test runner, and simulation commands`

---

### Task 2: Electrics, fuel, and engine

**Files:** Create `src/sim/systems.gd`, `tests/test_systems.gd`. Modify `src/sim/simulation.gd`.

**Interfaces**
- Consumes: `AirplaneState`, `Simulation.command`, `Simulation.tick`
- Produces: `class_name Systems extends RefCounted`: `step(state: AirplaneState, dt: float)`, called from `Simulation.tick()`; `static func full_rpm(airspeed_kt: float) -> float`; `static func idle_rpm(airspeed_kt: float) -> float`. Also `Simulation.run_for(seconds: float)`, which ticks for that long.

**Engine rules.** `k` is airspeed in knots.

| Item | Rule |
|---|---|
| Full-throttle RPM | `2300 + 3.3 k` |
| Idle RPM | `700 + 5 k` |
| Target RPM | `idle + throttle × (full − idle)`, approached with a 0.5 s time constant |
| Key on L or R | Target RPM −100, power × 0.95. OFF stops the engine |
| Power fraction | `(rpm² − idle²) / (full² − idle²)`, clamped 0 to 1, × mixture factor |
| Mixture factor | 0.05 or less: engine stops. 0.05 to 0.6: rises from 0.3 to 1. Above 0.6: 1 |
| Fuel in the lines | 40 units. Refills instantly when the shutoff is in and a selected tank has fuel. Otherwise drains at `1 + 1.67 × throttle` units per second. Empty: engine stops |
| Priming | Counts time with master on, pump on, mixture ≥ 0.95, fuel in the lines, and the engine stopped. Fuel flow reads 8 gph. Ready at 3 s, flooded past 10 s |
| Flooded | Clears after 20 s with mixture ≤ 0.05, and leaves the engine primed |
| Starting | Master on and key at START: 200 RPM. Catches after 1 s if primed, not flooded, and fuel is in the lines. Then mixture must reach 0.5 within 3 s or it dies. Catching uses up the prime |
| Restart in the air | Above 50 knots the propeller windmills at `8 k` RPM. The engine catches after 2 s with fuel in the lines, mixture ≥ 0.5, and key on L, R, or BOTH |
| Fuel | 26.5 gal per side. Burns `10 × power_fraction + 1` gph while running, split evenly on BOTH |

**Other rules.** Master off: no starter, pump, lights, or flap motion, and fuel gauges read 0. Flaps move at 5° per second. Oil pressure approaches 60 psi (5 s time constant) while running, else 0. Oil temperature approaches 180 °F (120 s) from 60. Vacuum is 5.0 while RPM exceeds 900, else 0. The ammeter reads +5 running with master on, −10 with master on and engine stopped, else 0.

- [x] **Step 1: Write the failing tests.** Add a shared helper `start_engine(sim)` to `TestCase`: shutoff in, selector BOTH, master on, throttle 0.1, pump on, mixture 1 for 4 s, mixture 0, pump off, START for 1.5 s, mixture 1, key BOTH, then 2 s.

| Test | Assertion |
|---|---|
| `test_correct_start` | `engine_running`, and RPM is 860 ± 30 |
| `test_no_prime_no_start` | Skip priming, hold START for 5 s: not running, RPM 200 |
| `test_flooded_engine` | Prime for 11 s: won't start. Cut-off for 20 s: starts |
| `test_master_off_no_starter` | START gives 0 RPM |
| `test_shutoff_out_quits_at_idle` | Running with throttle 0, pull the shutoff out: running at 38 s, stopped at 42 s |
| `test_shutoff_out_quits_at_full_power` | Same with throttle 1: running at 13 s, stopped at 17 s |
| `test_one_magneto_drop` | At 1,800 RPM, key to R drops RPM by 100 ± 15 |
| `test_mixture_cutoff_stops_engine` | Stopped within 1 s |
| `test_master_off_in_flight` | Engine keeps running, gauges read 0, flap lever to 10 leaves `flaps_deg` at 0 |
| `test_empty_selected_tank` | Selector LEFT with the left tank at 0: engine stops. Set BOTH at 90 knots: running again within 5 s |

- [x] **Step 2: Run the tests.** Expected: the new tests fail.
- [x] **Step 3: Implement `Systems.step`** from the tables, and call it from `Simulation.tick()`.
- [x] **Step 4: Run the tests.** Expected: pass.
- [x] **Step 5: Commit** `simulate electrics, fuel, and engine`

---

### Task 3: Conditions and procedure files

**Files:** Create `src/rules/condition.gd`, `src/rules/procedure.gd`, `src/rules/data_loader.gd`, `tests/test_data_loader.gd`, and `data/procedures/` files `before_start.json`, `engine_start.json`, `after_start.json`, `run_up.json`, `before_takeoff.json`.

**Interfaces — Produces**
- `class_name Condition extends RefCounted`: `static func parse(data: Dictionary, errors: Array[String], where: String) -> Condition`; `update(state: AirplaneState, dt: float) -> bool`; `reset()`
- `class_name Procedure extends RefCounted`: `id`, `title`, `ordered: bool`, `ends_when: Condition`, `ends_when_complete: bool`, `starts_when: Condition` (or null), `skip_if: Condition` (or null), `steps: Array[Step]`, `targets: Array[Dictionary]`
- `Procedure.Step`: `id`, `text`, `kind` (`do`, `hold`, `look`), `critical: bool`, `when: Condition`, `control: String`, `catch_line: String`, `why: String`
- `class_name DataLoader extends RefCounted`: `load_procedure(path: String) -> Procedure`, `errors: Array[String]`. Returns null and adds errors on failure.

**Condition format:** `{"key", "op", "value"}` with `== != < <= > >=`; `{"key", "between": [low, high]}`; `{"all": [...]}`; `{"any": [...]}`. Any of them may add `"for_seconds"`, which restarts when the condition turns false.

**Step content.** Order, wording, and critical marks come from SPEC section 6. Every step also needs a `why`, and critical steps need a `catch`. Exact conditions:

| Phase | Settings | Conditions, in order |
|---|---|---|
| `before_start` | any order; ends when `master` is on | `parking_brake`; `belts_fastened`; `avionics` off (hold); `fuel_shutoff_in` (hold); `fuel_selector` BOTH (hold) |
| `engine_start` | ordered; ends when complete, `engine_running` for 40 s, or `lined_up` | `master`; `beacon`; `throttle` 0.03–0.15; `mixture` ≤ 0.05; `fuel_pump`; `fuel_flow_gph` ≥ 5 with the engine stopped, for 3 s; `mixture` ≤ 0.05; `fuel_pump` off; `ignition` START; `mixture` ≥ 0.95 with the engine running; look `oil_pressure_psi` ≥ 25 |
| `after_start` | any order; ends when complete, `rpm` ≥ 1500, or `lined_up` | `avionics` on; `flaps_deg` ≤ 1; look `altitude_ft` |
| `run_up` | ordered; ends when complete, or `lined_up` | `mixture` ≥ 0.95; `rpm` 1700–1900 for 2 s; `ignition` R; look `rpm` while R; `ignition` BOTH; `ignition` L; look `rpm` while L; `ignition` BOTH (critical); look `oil_pressure_psi` 50–90; look `vacuum_inhg` 4.5–5.5; `rpm` ≤ 850; `rpm` 950–1100 for 2 s |
| `before_takeoff` | any order; ends when `lined_up` | controls free: four steps, one for each of `pitch_input` and `roll_input` at ≥ 0.9 and ≤ −0.9; `trim` between −0.1 and 0.1; look `fuel_selector` BOTH; `flaps_deg` ≤ 1 (hold); `landing_light`; `strobe`; `parking_brake` off (hold) |

- [x] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_operators_and_groups` | Each operator, `between`, `all`, and `any` gives the right answer |
| `test_for_seconds_restarts` | True for 2 s, false for one tick, true for 2 s: a 3-second condition stays false |
| `test_unknown_key_is_reported` | The error contains the file name, the step id, and the bad key |
| `test_broken_json_is_reported` | The error contains the file name and line number |
| `test_missing_field_is_reported` | A step without `why`, or a critical step without `catch`, is refused |
| `test_all_shipped_files_load` | Every file in `data/procedures` loads with no errors, and every `control` is a real key |

- [x] **Step 2: Run the tests.** Expected: the new tests fail.
- [x] **Step 3: Implement the three classes, then write the five data files.** Use `JSON.new().parse()` so `get_error_line()` is available.
- [x] **Step 4: Run the tests.** Expected: pass.
- [x] **Step 5: Commit** `add checklist files and their loader`

---

### Task 4: Referee

**Files:** Create `src/rules/referee.gd`, `tests/test_referee.gd`.

**Interfaces**
- Consumes: `Procedure`, `Condition`, `AirplaneState`
- Produces: `class_name Referee extends RefCounted`
  - `setup(phases: Array[Procedure], state: AirplaneState)`
  - `update(state: AirplaneState, looks: Array[String], dt: float) -> Array[Dictionary]`
  - `recheck(state: AirplaneState, looks: Array[String]) -> Array[Dictionary]`: only re-tests caught steps, for use while paused
  - `open_catch(step_id: String)`, `close_catch(step_id: String)`
  - `current_phase() -> Procedure` (null when finished), `expected_step() -> Procedure.Step`, `finish(state: AirplaneState)`
  - `results: Dictionary`, keyed by `"phase_id/step_id"`, each `pending`, `done`, `late`, `fixed`, or `missed`
  - Findings are `{"type", "phase", "step", "time"}`, with type `done`, `late`, `missed`, `fixed`, `look_wrong`, `phase_started`, or `phase_ended`

**How an ordered phase works.** Keep a cursor on the expected step. On each tick, do at most one of these, in this order:

1. If the expected step is satisfied, mark it `done` and advance the cursor to the next pending step.
2. Otherwise, if a step after the cursor *became* satisfied on this tick (it wasn't on the last one), mark it `done` and move the cursor past it. If several did, take the nearest. The steps jumped over stay `pending`.
3. Otherwise, if a jumped-over step is satisfied, mark it `late`.

Update every step's "was satisfied last tick" value on every tick. This is what lets `ignition` BOTH appear twice in the run-up without both being ticked at once.

**Other rules**
- A `look` step is satisfied only on a tick where `looks` contains its `control` and its condition is true. One look satisfies one step. A look at a pending step's control with a false condition gives `look_wrong`.
- In an any-order phase, every satisfied step becomes `done`, including those already true when the phase begins.
- On each tick, judge steps first, then check whether the phase ends. At most one phase ends per tick.
- When a phase ends, `hold` steps that are no longer true become `missed`, and so do all `pending` steps.
- `finish` judges the current phase one last time, then marks everything left as `missed`.
- If a later phase's `starts_when` is true, end every phase before it and start that one. If a phase's `skip_if` is true when it would begin, drop it from the results.
- After `open_catch`, a missed step that becomes satisfied within 10 s of simulated time becomes `fixed`.

- [x] **Step 1: Write the failing tests** with small procedures built in the test

| Test | Assertion |
|---|---|
| `test_in_order_all_done` | A, B, C in order: all `done` |
| `test_skip_costs_only_the_skipped_step` | A, C, B: A and C `done`, B `late` |
| `test_never_done_is_missed` | A, C, then the phase ends: B `missed` |
| `test_repeated_position` | R, BOTH, L, BOTH: the second BOTH stays `pending` until after L |
| `test_already_true_waits_its_turn` | A later step already true at the start isn't `done` until the cursor reaches it |
| `test_hold_broken_before_end` | True, then false when the phase ends: `missed` |
| `test_look` | Wrong reading gives `look_wrong` and stays `pending`. Right reading gives `done` |
| `test_priming_still_counts` | Mixture back to cut-off leaves the prime step `done` |
| `test_catch_fixed_in_time` | Fixed at 9 s: `fixed`. At 11 s: `missed` |
| `test_starts_when_jumps_ahead` | Middle phases' steps become `missed` and the later phase is current |

- [x] **Step 2: Run the tests.** Expected: the new tests fail.
- [x] **Step 3: Implement `Referee`.**
- [x] **Step 4: Run the tests.** Expected: pass.
- [x] **Step 5: Commit** `add the referee`

---

### Task 5: Mission 1, scoring, and the scripted pilot

**Files:** Create `src/rules/mission_runner.gd`, `src/rules/scorekeeper.gd`, `data/missions/1_wake_her_up.json`, `tests/scripted_pilot.gd`, `tests/test_mission_1.gd`, `tests/test_scorekeeper.gd`. Modify `src/rules/data_loader.gd`, `src/sim/simulation.gd`.

**Interfaces**
- `DataLoader.load_mission(path: String) -> Dictionary` with `id`, `number`, `title`, `briefing`, `tip`, `speeds`, `start`, `phases`, `weights`, and optionally `ends_when` with `ends_from_phase`. A mission ends when its last phase ends. If `ends_when` is given, it can also end that way, but only once `ends_from_phase` (default: the first phase) has begun.
- `Simulation.line_up() -> bool`: true and sets `lined_up` only when on the ground, engine running, and not already lined up. `Simulation.reset(start: Dictionary)`: applies control and reading values from mission data.
- `class_name Scorekeeper extends RefCounted`: `procedure_score(results: Dictionary, phases: Array[Procedure]) -> float` (0 to 100); `grade(parts: Dictionary, weights: Dictionary) -> int`; `static func stars(grade: int, crashed: bool, cap: int) -> int`; `debrief_lines() -> Array[Dictionary]`, each `{"time", "text", "why", "points_lost"}`
- `class_name MissionRunner extends RefCounted`: `sim`, `referee`, `scorekeeper`, `start(mission: Dictionary, rng_seed: int)`, `advance(delta: float)`, `finished: bool`, `outcome: Dictionary` (`grade`, `stars`, `crash_reason`, `lines`)
- `class_name ScriptedPilot extends RefCounted`: `fly(runner: MissionRunner, careless := false)`

**Scoring.** Critical steps weigh 3, others 1. `done` earns 1, `late` and `fixed` earn 0.5, `missed` earns 0. Grades round down. Stars at 60, 75, and 90. A crash gives 0.

**Cold start values.** Everything off or 0, with these exceptions: `parking_brake` on, `fuel_selector` RIGHT, `fuel_shutoff_in` false, and both tanks full. This gives a new player real things to fix.

- [x] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_weights` | One critical `done` and one ordinary `missed`: 75.0 |
| `test_star_cutoffs` | 59, 60, 75, and 90 give 0, 1, 2, and 3. 100 with a crash gives 0. 100 with cap 2 gives 2 |
| `test_perfect_pilot` | Mission 1: grade 100, 3 stars, no debrief line loses points |
| `test_careless_pilot` | Shutoff left out: the engine quits, and the debrief names the shutoff with its `why` |
| `test_engine_restart_mid_checklist` | Cut the mixture during after-start, restart, and finish: the mission ends with a grade |
| `test_line_up_early` | Lining up right after engine start ends the mission, with the run-up steps `missed` |
| `test_same_seed_same_result` | Two runs give identical outcomes and final RPM |
| `test_lost_points_add_up` | Points lost across all lines equal 100 minus the unrounded grade, ± 0.01 |

- [x] **Step 2: Run the tests.** Expected: the new tests fail.
- [x] **Step 3: Implement.** Each tick runs in this order: simulation, referee, scorekeeper, mission end check. The scripted pilot acts only through commands, looks, and buttons. For checklists it waits at least 0.2 s between actions.
- [x] **Step 4: Run the tests.** Expected: pass.
- [x] **Step 5: Commit** `make mission 1 playable by script`

---

### Task 6: Instructor

**Files:** Create `src/rules/instructor.gd`, `tests/test_instructor.gd`. Modify `src/rules/mission_runner.gd`.

**Interfaces**
- `class_name Instructor extends RefCounted`: `enum Help { COACH, SPEAK, QUIET }`, `help: Help`, `react(findings: Array[Dictionary], state: AirplaneState, referee: Referee) -> void`, `caption: String`, `highlight: String` (a control key or empty), `wants_pause: bool`, `continue_anyway()`
- `MissionRunner.start(mission: Dictionary, rng_seed: int, help := Instructor.Help.COACH)`

| | COACH | SPEAK | QUIET |
|---|---|---|---|
| Before a step | Highlights `expected_step().control` and shows its text and `why` | Nothing | Nothing |
| Critical step missed | Shows `catch`, highlights, pauses, opens a catch | Shows `catch`, opens a catch | Nothing |

Several misses at once are handled one at a time, in checklist order. While paused, the simulation doesn't tick, commands still apply, and the runner calls `referee.recheck()`. In an any-order phase, `expected_step()` returns the first pending step.

From this task on, scripted-pilot tests pass `QUIET` unless they are testing the instructor, so a pause can't stall them.

- [x] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_coach_pauses_and_resumes` | Master on with the shutoff out: paused, caption is the `catch` text, time stands still. Push it in: resumes, step `fixed` |
| `test_continue_anyway` | Resumes, step stays `missed` |
| `test_two_misses_queue` | Shutoff and selector both wrong: two catches, one after the other |
| `test_speak_does_not_pause` | Caption shown, time moves |
| `test_quiet_says_nothing` | No caption, no highlight, step `missed` |

- [x] **Step 2: Run the tests.** Expected: the new tests fail.
- [x] **Step 3: Implement.**
- [x] **Step 4: Run the tests.** Expected: pass.
- [x] **Step 5: Commit** `add the instructor`

---

### Task 7: The panel

**Files:** Create `src/ui/flight.tscn/.gd`, `src/ui/panel/panel.tscn/.gd`, `gauge.gd`, `panel_switch.gd`, `checklist.gd`, `tests/test_panel.gd`.

**Interfaces**
- Consumes: `MissionRunner`, `Simulation.command`, `Simulation.look`, `Instructor.caption`, `Instructor.highlight`
- Produces: `Panel.bind(runner: MissionRunner)`, `Panel.widget_for(key: String) -> Control`, `Flight.begin(mission: Dictionary, help: Instructor.Help)`, signal `Flight.finished(outcome: Dictionary)`
- `class_name Gauge extends Control`: exported `key`, `label`, `min_value`, `max_value`, `start_angle`, `sweep`, `green: Vector2`, `yellow: Vector2`, `red_line: float`, `smoothing`

Layout follows the sketch in SPEC section 4: view on top (flat sky color for now), panel below, checklist at the right.

- [x] **Step 1: Write the failing tests.** `test_every_control_has_a_widget`: `widget_for` returns a widget for every control key except the four flight inputs and `wheel_brakes`, and for every `control` named in any procedure. `test_clicking_sends_a_command`: pressing the master widget turns `state.master` on. `test_key_springs_back`: pressing Start sends START, and releasing sends BOTH.
- [x] **Step 2: Run the tests.** Expected: the new tests fail.
- [x] **Step 3: Build the panel.** Draw gauges in `_draw()`. Clicking any gauge or control label calls `look(key)`. The mouse wheel moves throttle, mixture, and trim by 0.05 (0.01 with Shift). Add buttons for seat belts, **Line Up**, and **Continue anyway**. Until Task 11 adds keyboard flying, a small on-screen yoke pad handles the controls-free check.
- [x] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Play mission 1 with the mouse only.** Check: every label is readable at 1280 × 720, the highlight is obvious, and a wrong look tells you so.
- [x] **Step 6: Commit** `add the instrument panel`

---

### Task 8: Logbook, debrief, and saving

**Files:** Create `src/rules/progress.gd`, `tests/test_progress.gd`, and scenes `logbook`, `briefing`, `debrief` in `src/ui`. Modify `src/ui/main.tscn/.gd`.

**Interfaces — Produces:** `class_name Progress extends RefCounted`: `load_from(path: String)`, `save_to(path: String) -> bool`, `record(mission_id: String, grade: int, stars: int)`, `best(mission_id: String) -> Dictionary`, `is_unlocked(number: int) -> bool`, `settings: Dictionary`, `notice: String`. The game uses `user://save.json`, with `{"version": 1, "missions": {}, "settings": {}}`.

- [x] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_round_trip` | Save, then load: same values |
| `test_worse_run_keeps_best` | 90, then 60: best stays 90 with 3 stars |
| `test_damaged_file` | Garbage file: a `.bak` copy exists, progress is empty, `notice` is set |
| `test_newer_version` | Version 99 is treated like a damaged file, so it is backed up rather than overwritten |
| `test_missing_file` | Fresh progress with no notice |
| `test_unlocks` | Only mission 1 is open. One star on it opens mission 2 |

- [x] **Step 2: Run the tests.** Expected: the new tests fail.
- [x] **Step 3: Implement `Progress`, then the screens.** Save by writing a temporary file and renaming it. The debrief shows grade, stars, and each line with its reason, with **Retry** (one click, same mission) and **Logbook**. Add the "not flight training" notice to the title screen.
- [x] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Play the loop:** logbook, briefing, mission 1, debrief, retry, quit, reopen. The best grade is still there.
- [x] **Step 6: Commit** `add logbook, debrief, and saved progress`

> **Stop here and play it.** The spec puts cold start first to learn whether procedures are fun. If they aren't, fix that before building Stage 2.

---

## Changes made while building Stage 1

**Stage 1 is built.** Where this section differs from Tasks 1–8, this section and the code win. Later tasks should follow it.

- **The coach recovers from mistakes.** `RestartGuide.advise(state)` gives the next move whenever the engine should be running and isn't. `tests/coached_pilot.gd` plays using only the coach's words. Extend it, and `tests/test_beginner.gd`, with every new phase.
- **New optional step fields:** `only_if` (the step makes no sense when this is false, so it's never coached and never holds a phase open), `no_skip_to` (can become true by accident, so it never moves the cursor), `needs_engine`, `takes_time` (its catch doesn't stop the clock), and `needs` (what a look step wants first, each with `when`, `text`, `control`).
- **New optional phase fields:** `needs_engine`, `next_text`, and `next_control`.
- **Skipping ahead** now takes a deliberate move. A look never does it. Steps that were already right when jumped over count as `done`, and the rest become `late` only when the player does them.
- **`open_catch` refuses** when there is nothing to put right, so a check nobody did can't be "fixed" by itself.
- **`key_start`** completes when the engine catches. **`after_start`** ends when the key moves to Right or Left, not at 1,500 RPM.
- **The player has 6 s, not 3,** to bring the mixture in after the engine catches. One hand on one mouse needs it.
- **The mission waits to end** while a catch has the clock stopped.
- **Class names:** the panel is `Panel172`, because Godot already has a `Panel`. Pausing on lost focus is already done.
- **Still to do in Task 11:** the front view is a flat stand-in (`windshield.gd`), and there is no sound.

---

# Stage 2: First flight

### Task 9: Flight model in the air

**Files:** Create `src/sim/flight_model.gd`, `tests/test_flight_targets.gd`. Modify `src/sim/simulation.gd`, `tests/scripted_pilot.gd`.

**Interfaces — Produces**
- `class_name FlightModel extends RefCounted`: `step(state: AirplaneState, dt: float)`, called after `Systems.step`
- `Simulation.place(east_m: float, north_m: float, height_m: float, heading_deg: float, airspeed_kt: float, pitch_deg: float)`
- `ScriptedPilot` helpers, each called once per tick: `hold_speed(kt)`, `hold_height(ft)`, `hold_heading(deg)`, `hold_bank(deg)`

**This model was prototyped before planning and met every target below.** Use it as written, then tune only if a test fails.

*Axes.* World is x north, y east, z down, in meters. The runway 09 threshold is the origin, and the runway runs toward +y. Body is x forward, y right, z down. `position` is the center of mass. Convert to Godot only in the view: `Vector3(y, -z, -x)`.

*Constants.* Air 1.225 kg/m³, area `S` 16.2, span `b` 11.0, chord `c` 1.49, mass 1157, gravity 9.81. Inertia: 1285, 1825, 2667 kg·m².

*Air angles.* `V` is total speed, `α = atan2(w, u)`, `β = asin(v / V)`, `q = ½ρV²`. Airspeed is `V` in knots. Rates `p̂ = pb/2V`, `q̂ = qc/2V`, `r̂ = rb/2V`. Treat `α` and `β` as 0 below 3 m/s.

*Flap tables,* interpolated by `flaps_deg`:

| Flaps | 0 | 10 | 20 | 30 |
|---|---|---|---|---|
| Added lift | 0 | 0.30 | 0.55 | 0.75 |
| Added drag | 0 | 0.010 | 0.025 | 0.045 |
| Maximum lift | 1.88 | 2.22 | 2.50 | 2.70 |

*Coefficients.* `e`, `a`, `d` are pitch, roll, and rudder inputs, and `t` is trim.

```
base   = 0.40 + added lift
αs     = (maximum lift − base) / 5.0              stall angle
CL     = max(base + 5.0 α, −1.0)                  when α ≤ αs
       = max(maximum lift − 3 (α − αs), 0.7)      when stalled
K      = 1 / (π · (b²/S) · 0.75)                  below 11 m height h, multiply by
         16g²/(1 + 16g²), where g = clamp(h/b, 0.1, 1)
CD     = 0.035 + added drag + K·CL² + 0.015 (1 − clamp(power_fraction / 0.2, 0, 1))
         + 0.8 (α − αs) when stalled
CY     = −0.31 β + 0.0524 d
Cpitch = 0.05 + 0.20 t + 0.45 e − 0.9 α − 12.4 q̂ − 0.6 (α − αs) when stalled
Croll  = −0.089 β − 0.47 p̂ + 0.096 r̂ + 0.0534 a
Cyaw   = 0.065 β − 0.03 p̂ − 0.099 r̂ + 0.0184 d − 0.003 a
```

*Thrust,* in newtons, with `f = power_fraction` and `u` the forward speed in m/s:

```
u ≤ 15:  2800 f (1 − 0.01 u)
u > 15:  min(2800 f, 134226 f · eff / u)
eff = 0.60 k/74 below 74 knots, else min(0.60 + (k − 74) · 0.18/46, 0.78)
```

*Motion.* Lift acts at right angles to the airflow and drag along it. Roll and yaw moments scale with `qSb`, pitch with `qSc`. Update velocity, then rotation rate, then position and orientation, and orthonormalize the basis on every tick. The stall horn sounds when `α > αs − 0.10`, and `stalled` is `α > αs`.

- [ ] **Step 1: Write the failing tests.** Average over 30 s after 60 s of settling.

| Test | Target | Prototype gave |
|---|---|---|
| `test_climb` at 74 knots, full power | 730 ± 100 ft/min | 741 |
| `test_full_flap_climb` at 60 knots | Below 450 ft/min | 316 |
| `test_best_glide`, sweeping 60–76 by 2 | Best at 68 ± 4 | 68 |
| `test_glide_ratio` at 68 | 9 ± 1 | 9.4 |
| `test_top_speed`, level | 122 ± 6 knots | 125.4 |
| `test_downwind_power`, level at 2,100 RPM | 95 ± 8 knots | 90.4 |
| `test_stall`, pitch rising 0.35° per second from 70 knots, power off | 48 and 40 ± 2 knots | 47.6 and 39.5 |
| `test_stall_horn` | First sounds 5–10 knots above the stall | Not measured. Adjust the 0.10 margin |
| `test_hands_off` | From 80 knots, throttle 0.6, no inputs for 120 s: speed range in the last 20 s under 10 knots | 0 |
| `test_wild_inputs`, random full inputs every 0.5 s for 60 s, 12 seeds | All values finite, rotation under 10 rad/s | 4.9 at most |

- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Implement `FlightModel` and the pilot helpers.** These pilot gains worked: pitch input `3 × error − pitch rate + integral` (0.8 per second), roll input `2 × bank error − 0.6 × roll rate`, bank target `1.2 × heading error` up to 25°, all in radians.
- [ ] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Commit** `add the flight model`

---

### Task 10: Ground, takeoff, limits, and crashes

**Files:** Create `src/rules/crash_rules.gd`, `data/world.json`, `tests/test_ground.gd`, `tests/test_limits.gd`. Modify `flight_model.gd`, `systems.gd`, `simulation.gd`.

**Interfaces — Produces**
- `CrashRules.check(state: AirplaneState, world: Dictionary, fields_allowed: bool) -> String`, empty when fine
- `AirplaneState.touchdowns: Array[Dictionary]`, each `{"fpm", "east_ft", "north_ft", "airspeed_kt", "bank_deg", "pitch_deg"}`
- `Simulation.clear_runway() -> bool`: true only when stopped on the ground after landing
- `line_up()` now places the plane 30 m past the threshold, on the centerline, heading 090

`world.json` holds the runway (5,000 × 100 ft), the airport grounds (800 ft each side, 1,000 ft past each end), the pad, landmarks, and three fields for Task 17.

**Wheels.** Contact points in body meters: nose (1.2, 0, 1.2), mains (−0.25, ±1.3, 1.2). When a point is below ground, the upward force is `60000 × depth + 6000 × sink rate`, never negative. Rolling friction is 0.03. On the mains, wheel brakes add 0.35 and the parking brake adds 0.22. That holds the plane during the 1,800 RPM run-up but lets it creep at full power. Sideways grip is 0.7. Fade rolling friction in below 0.2 m/s and sideways below 0.5 m/s, so a parked plane stays still. The rudder steers the nose wheel up to 14°, fading to 10% by 54 knots. Record a touchdown on the first contact after being 3 m up. `altitude_ft` subtracts the parked height, about 1.13 m.

- [ ] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_parked_stays_put` | 10 s: moved under 1 cm, height 0 ± 0.2 ft |
| `test_takeoff_roll` | Full power, nose up at 55: wheels off at 1,000 ± 250 ft. The prototype gave 1,151 |
| `test_parking_brake_takeoff` | With the brake on, it moves under 10 ft in 10 s at 1,800 RPM. At full power it moves, but needs over twice the normal roll or never lifts off |
| `test_full_flap_takeoff` | Lifts off at a lower speed than with flaps up |
| `test_flap_overspeed` | 95 knots with flaps 20 for 3.1 s: jammed. For 2.9 s: fine. 105 knots with flaps 10: fine |
| `test_never_exceed` | 165 knots for 3.1 s: `broken_up` |
| `test_crash_reasons` | 701 ft/min, bank past 15°, nose below −3°, off the airport grounds, and `broken_up` each return a different message. 650 ft/min on the runway returns empty |
| `test_line_up_rules` | Refused in the air, with the engine off, and a second time |

- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Implement.** If the parking-brake test fails, adjust its friction. Don't add a special case.
- [ ] **Step 4: Run the tests.** Expected: pass, including Task 9.
- [ ] **Step 5: Commit** `add wheels, limits, and crash rules`

---

### Task 11: Outside view, keyboard, sound, and Free Flight

**Files:** Create `src/ui/world/world.tscn/.gd`, `src/ui/flight_input.gd`, `src/ui/sound_board.gd`, `tests/test_flight_input.gd`. Modify the `flight`, `panel`, and `logbook` scenes.

**Interfaces — Produces:** `class_name FlightInput extends RefCounted`: `update(held: Dictionary, state: AirplaneState, dt: float) -> Dictionary` of commands, `release_all() -> Dictionary`, `invert_pitch: bool`, `turn_assist: bool`. `World.follow(state: AirplaneState)`, `World.look_direction: String`.

Keys come from SPEC section 10. Held keys reach full deflection in 0.6 s, and released keys center in 0.3 s. Turn assist sets rudder to `3 × sideslip` in radians, unless a rudder key is held. A new Free Flight run starts on the pad with the engine running.

- [ ] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_keys_ease_in_and_out` | Half deflection at 0.3 s, full at 0.6 s, centered 0.3 s after release |
| `test_down_arrow_raises_nose` | `pitch_input` is positive. Inverted, it is negative |
| `test_focus_lost_releases_everything` | After `release_all()`, the pitch, roll, rudder, and wheel brake commands are all neutral |
| `test_manual_rudder_beats_assist` | With Z held, rudder is negative regardless of sideslip |

- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Build it.** Put the 3D view in a `SubViewportContainer` with `stretch` on. Draw flat-colored ground, runway with numbers and centerline, and the landmarks from `world.json`. On `NOTIFICATION_APPLICATION_FOCUS_OUT`, call `release_all()` and pause. Generate sounds or use openly licensed ones, and list them in `ASSETS.md`.
- [ ] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Fly it.** Take off, circle the airport, and land. Check: you can find the runway by looking left, the horizon matches the attitude gauge, the stall horn warns you in time, and switching windows mid-turn pauses safely. Confirm 60 frames per second.
- [ ] **Step 6: Commit** `add the outside view and Free Flight`

---

# Stage 3: Takeoff and landing

### Task 12: Flying and landing scores

**Files:** Modify `src/rules/scorekeeper.gd`, `src/rules/instructor.gd`, `src/rules/mission_runner.gd`. Create `tests/test_flying_score.gd`.

**Interfaces — Produces:** `Scorekeeper.sample(phase: Procedure, state: AirplaneState, dt: float)`, `flying_score() -> float`, `landing_score(touchdowns: Array[Dictionary], state: AirplaneState, world: Dictionary) -> float`, both 0 to 100. A phase's `targets` look like `[{"key": "airspeed_kt", "target": 74, "band": 5}]`.

**Rules.** Each target's score is its time-average after 15 s in the phase: 1 inside the band, falling evenly to 0 at twice the band. A phase shorter than 15 s is left out. A phase that was never flown scores 0. `flying_score` is the average over all targets. Landing uses the three rules in SPEC section 8, and scores 0 if the wheels leave the runway.

- [ ] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_band_edges` | Off by 5, 7.5, and 10 knots with band 5: 1, 0.5, and 0 |
| `test_settling_time` | 14 s far off, then perfect: 100 |
| `test_skipped_leg` | One of two legs never flown: 50 |
| `test_gentle_landing` | 150 ft/min, 1,000 ft along, 5 ft off center: 100 |
| `test_hard_landing` | 500 ft/min, otherwise perfect: 50 |
| `test_half_offset` | 25 ft off center, otherwise perfect: 87.5 |
| `test_bounce_scores_the_hardest` | 450, then 80 ft/min: gentleness uses 450. Position uses the first touchdown |
| `test_off_runway` | Rolls onto the grass: 0, not a crash |
| `test_speed_callout` | At COACH and SPEAK, 3 s outside the band gives one caption, not repeated within 10 s. None at QUIET |

- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Implement.** Each target below 100 adds a debrief line with the average miss, such as "Final: 7 knots fast on average."
- [ ] **Step 4: Run the tests.** Expected: pass, including `test_lost_points_add_up`.
- [ ] **Step 5: Commit** `grade flying and landing`

---

### Task 13: Missions 2 and 3

**Files:** Create `data/procedures/` files `takeoff.json`, `climb.json`, `straight_in.json`, `final.json`, `landing.json`; `data/missions/2_up_we_go.json`, `3_back_to_earth.json`; `tests/test_missions_2_3.gd`. Modify `tests/scripted_pilot.gd`.

| Phase | Settings | Steps and targets |
|---|---|---|
| `takeoff` | ordered; ends at 300 ft | `throttle` ≥ 0.95; look `airspeed_kt` ≥ 25 on the ground; `pitch_deg` ≥ 5 with airspeed 52–62; airspeed 69–79 for 5 s |
| `climb` | ends above 900 ft with vertical speed within ±300 for 3 s | airspeed 74 ± 5 |
| `straight_in` | any order; ends when `east_ft` ≥ −6,000 | look `fuel_selector` BOTH; `mixture` ≥ 0.95 (critical); look `landing_light` on; `flaps_lever` ≥ 20 |
| `final` | any order; ends when `touchdown_count` ≥ 1 | `flaps_lever` 30; airspeed 65 ± 5 |
| `landing` | any order; starts when `touchdown_count` ≥ 1; ends when `cleared_runway` | `throttle` ≤ 0.05; `airspeed_kt` < 1 |

- **Mission 2:** starts on the pad with the engine at 1,000 RPM. Phases: `before_takeoff`, `takeoff`, `climb`. `ends_from_phase` is `climb`. Ends at 900–1,100 ft with vertical speed within ±200 for 5 s. Weights 40/60/0.
- **Mission 3:** starts 18,000 ft before the threshold at 1,000 ft, 80 knots, flaps 10, throttle 0.35, mixture 0.8. Phases: `straight_in`, `final`, `landing`. `ends_from_phase` is `landing`. Ends when stopped for 2 s. Weights 25/35/40.

- [ ] **Step 1: Write the failing tests.** `test_perfect_pilot_mission_2` and `_3`: 3 stars. `test_dive_into_ground`: 0 stars, a crash reason, and a full debrief. `test_rotate_late`: nose up at 70 knots makes that step `missed`.
- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Write the data and teach the pilot to fly them.** On final, follow a 3.6° path aimed 280 m past the threshold: throttle `0.28 + 0.004 × height error (ft)`, speed held with pitch. At 25 ft, cut the throttle and aim for a sink rate of `120 + 14 × height` ft/min.
- [ ] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Play both missions by keyboard.** If two stars takes more than about ten tries, adjust input easing before touching the scoring.
- [ ] **Step 6: Commit** `add takeoff and landing missions`

---

# Stage 4: The full lap (first playable version)

### Task 14: Mission 4 and the lap map

**Files:** Create `data/procedures/` files `downwind.json`, `abeam.json`, `base.json`, `after_landing.json`, `shutdown.json`; `data/missions/4_once_around.json`; `src/ui/panel/lap_map.gd`; `tests/test_mission_4.gd`. Modify `tests/scripted_pilot.gd`.

| Phase | Settings | Steps and targets |
|---|---|---|
| `downwind` | any order; ends when `east_ft` ≤ 0 with heading 240–300 | look `fuel_selector` BOTH; `mixture` ≥ 0.95 (critical); look `landing_light` on; airspeed 95 ± 10; height 1,000 ± 100 |
| `abeam` | any order; ends when heading is 150–210 | `flaps_lever` ≥ 10 |
| `base` | any order; ends when heading is 60–120 | `flaps_lever` ≥ 20; airspeed 75 ± 5 |
| `after_landing` | any order; ends when `parking_brake` is on | `flaps_lever` 0; `strobe` off; `landing_light` off; `trim` −0.1 to 0.1 |
| `shutdown` | ordered; ends when complete, or `master` off for 5 s | `parking_brake` (critical); `rpm` 950–1100 for 2 s; `avionics` off; `mixture` ≤ 0.05 (critical); `ignition` OFF (critical); `master` off (critical) |

Mission 4 uses the cold start and runs, in order: the five Stage 1 phases, `takeoff`, `climb`, `downwind`, `abeam`, `base`, `final`, `landing`, `after_landing`, `shutdown`. It ends when `shutdown` does. Weights 50/25/25.

- [ ] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_perfect_lap` | 3 stars, under 15 minutes of simulated time |
| `test_wrong_way_lap` | Right turns, then a landing on runway 09: `landing` begins, the missed legs score 0, and the mission can finish |
| `test_touch_and_go` | Taking off again after touchdown doesn't crash the game or end the mission |
| `test_clear_runway_too_soon` | Refused while still rolling |

- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Implement.** Scripted lap: climb and level at 1,000 ft, at 700 ft turn to 360, at 1,200 m north turn to 270, fly downwind 1,650 m north of the runway, turn base 1,150 m past the threshold, and turn final at 380 m north. The lap map shows the runway, the ideal path, and the plane.
- [ ] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Play the full lap by keyboard.**
- [ ] **Step 6: Commit** `add the full lap`

---

### Task 15: Ranks and the fading instructor

**Files:** Modify `progress.gd`, `mission_runner.gd`, and the `logbook`, `briefing`, `debrief`, and `checklist` scripts. Create `tests/test_ranks.gd`.

**Interfaces — Produces:** `Progress.total_stars() -> int` (missions 1–4), `Progress.rank() -> String`, `Progress.default_help() -> Instructor.Help`, `Progress.star_cap(chosen: Instructor.Help) -> int`, `MissionRunner.scramble(rng_seed: int) -> Array[String]`

**Scramble.** At Solo and above, missions that start parked begin with two or three of these: `avionics` on, `mixture` 1.0, `throttle` 0.5, flaps at 20, `trim` 0.8. Never the parking brake. The number and choice come from the seed, and the debrief lists what was changed.

- [ ] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_rank_cutoffs` | 3, 4, 7, 8, 11, and 12 stars: Student, Solo, Solo, Private Pilot, Private Pilot, Captain |
| `test_help_by_rank` | COACH, SPEAK, QUIET, QUIET |
| `test_extra_help_caps_stars` | Solo choosing COACH: cap 2. Less help than the rank gives is not offered |
| `test_scramble` | Over 200 seeds: always 2 or 3 changes, the parking brake never among them, and the same seed gives the same set |
| `test_perfect_pilot_when_scrambled` | Mission 1 with 20 seeds: 3 stars each time |
| `test_unlock_chain` | Mission 5 needs 8 stars |

- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Implement.** The checklist hides at QUIET until C is pressed. Announce new ranks in the debrief.
- [ ] **Step 4: Run the tests.** Expected: pass.
- [ ] **Step 5: Commit** `add ranks and the fading instructor`

---

### Task 16: First playable release

**Files:** Create `export_presets.cfg`. Modify `README.md`, `ASSETS.md`, and debrief and instructor text in `data/`.

- [ ] **Step 1: Add export presets** named `Windows` and `Linux`, writing to `build/`. Add `build/` to `.gitignore`.
- [ ] **Step 2: Export both.** Run `godot --headless --export-release "Linux" build/FlightXP.x86_64` and the Windows equivalent. Expected: both files exist and start.
- [ ] **Step 3: Read every caption and `why` aloud once.** Dry humor stays, mockery goes. Every `why` must make sense to someone who has never flown.
- [ ] **Step 4: Write the README:** what the game is, controls, how to run and test it, the Godot version, and the "not flight training" notice.
- [ ] **Step 5: Run the full test suite and play all four missions** from a fresh save. Expected: pass, 60 frames per second, no errors in the console.
- [ ] **Step 6: Commit** `prepare the first playable version`

---

# Stage 5: Engine failure

### Task 17: Mission 5

**Files:** Create `data/procedures/engine_failure.json`, `forced_landing.json`; `data/missions/5_its_gotten_quiet.json`; `tests/test_mission_5.gd`. Modify `systems.gd` (`engine_dead: bool`, which prevents any start), `mission_runner.gd`, `scorekeeper.gd`, and the world view for the three fields.

**The two cases,** chosen by seed, equally likely. The game never says which:
- **Restartable:** selector on LEFT, and the left tank runs dry 20–40 s in.
- **Not restartable:** `engine_dead` turns on 20–40 s in.

| Phase | Settings | Steps and targets |
|---|---|---|
| `cruise` | ends when `engine_running` is false | none |
| `engine_failure` | ordered; ends when `engine_running` for 3 s, all five restart controls set for 8 s, or `engine_running` false for 90 s | airspeed 63–73 for 5 s (critical); `fuel_shutoff_in`; `fuel_selector` BOTH; `mixture` ≥ 0.95; `fuel_pump` on; `ignition` BOTH or START. Target: 68 ± 5 |
| `forced_landing` | any order; skipped if `engine_running`; ends when `touchdown_count` ≥ 1 | `fuel_pump` off; `fuel_shutoff_in` false; `mixture` ≤ 0.05; `ignition` OFF; `master` off (hold). Target: 65 with flaps, 70 without, ± 5 |

Starts at 3,000 ft, 100 knots, within gliding distance of the runway and all three fields. Uses `ends_from_phase: engine_failure`, and ends when the engine has run for 10 s, the plane has stopped for 2 s, or it crashes.

Since the target depends on flaps, let a target give `"target_with_flaps"`.

- [ ] **Step 1: Write the failing tests**

| Test | Assertion |
|---|---|
| `test_restart_case` | Perfect pilot restarts: 3 stars, landing weight moved to procedure |
| `test_dead_engine_case` | Perfect pilot lands in a field: 3 stars |
| `test_field_landing_position` | Inside a field: full position and centerline points. Outside any field or the airport: crash |
| `test_dead_engine_never_starts` | Every restart step done correctly: still stopped |
| `test_both_cases_appear` | Over 100 seeds, each case appears at least 30 times |

- [ ] **Step 2: Run the tests.** Expected: the new tests fail.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the full suite.** Expected: pass.
- [ ] **Step 5: Play both cases by keyboard.**
- [ ] **Step 6: Commit** `add the engine failure mission`

---

## Where each part of the spec is built

| Spec section | Tasks |
|---|---|
| 4 Play loop, missions, unlocking | 5, 8, 13, 14, 15, 17 |
| 5 Airplane, systems, consequences | 2, 9, 10 |
| 6 Procedures | 3, 4, 13, 14, 17 |
| 7 Instructor | 6, 12, 15 |
| 8 Scoring and ranks | 5, 12, 15, 17 |
| 9 World, look, sound | 7, 10, 11 |
| 10 Controls | 7, 11 |
| 11 Structure, flight model, saving | 1, 8, 9, 10 |
| 12 Platform and testing | 1, 16, and every task |
