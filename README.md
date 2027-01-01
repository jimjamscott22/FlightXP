# FlightXP
A flight simulator...but better

A retro flight game where you win by doing what a real Cessna 172S pilot would do: the right switches, in the right order, at the right time.

> **A game, not flight training. Never use it to fly a real aircraft.**

## What's playable

**Stage 1: Cold start.** "Wake Her Up": start the engine, run the checks, and get graded.

**Stage 2: First flight.** Free Flight: take off, fly around the airport, and land, with working gauges, a view out the window, and sound. Nothing is graded. Graded flying missions come in Stage 3.

## Controls

| Action | Keys |
|---|---|
| Pitch and roll | Arrow keys (down raises the nose) |
| Rudder | Z / X |
| Throttle | Page Up / Page Down |
| Mixture | Home / End |
| Flaps up / down | F / V |
| Trim nose down / up | T / G |
| Wheel brakes | B (hold) |
| Look left / right / behind | Q / E / S (hold) |
| Show or hide the checklist | C |
| Pause | Esc |

Every panel control also works by mouse: click switches, drag levers, and hold the key at Start until the engine catches. Click a gauge, or the name on a control, to check it. The mouse wheel nudges a lever (Shift for smaller steps).

The pause menu can invert pitch and turn off **turn assist**, which works the rudder for you in the air.

**A first flight:** press **Play**, open Free Flight, release the park brake, press **Line Up**, give it full throttle, and pull gently at 55 knots.

## Run it

You need [Godot 4.8](https://godotengine.org/download) (standard version, built with 4.8-stable).

1. Clone this repository.
2. In Godot, choose **Import** and pick `project.godot`.
3. Press **F5**.

## Test it

```bash
godot --headless --import                       # once, and after adding a class_name
godot --headless -s tests/run_tests.gd          # everything
godot --headless -s tests/run_tests.gd -- referee   # only files whose name contains "referee"
```

## Design

- [ROADMAP.md](ROADMAP.md): progress at a glance
- [SPEC.md](SPEC.md): what the game is and why
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md): how it gets built
