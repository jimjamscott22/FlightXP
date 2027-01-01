# FlightXP
A flight simulator...but better

A retro flight game where you win by doing what a real Cessna 172S pilot would do: the right switches, in the right order, at the right time.

> **A game, not flight training. Never use it to fly a real aircraft.**

## What's playable

**Stage 1: Cold start.** One mission, "Wake Her Up": start the engine, run the checks, and get graded. The view out the front is a placeholder, and there's no sound yet. Flying comes in Stage 2.

Everything works with the mouse:

- Click switches, drag levers, and hold the key at Start until the engine catches.
- Click a gauge, or the name on a control, to check it.
- The mouse wheel nudges a lever. Hold Shift for smaller steps.
- Press Esc to pause.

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

- [SPEC.md](SPEC.md): what the game is and why
- [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md): how it gets built
