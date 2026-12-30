# FlightXP

A retro flight game where you win by doing what a real Cessna 172S pilot would do: the right switches, in the right order, at the right time.

> **A game, not flight training. Never use it to fly a real aircraft.**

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
