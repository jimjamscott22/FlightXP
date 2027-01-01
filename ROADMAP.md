# FlightXP Roadmap

Where the project stands, stage by stage. Task numbers match [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md).

**11 of 17 tasks built.** Playable now: mission 1 and Free Flight.

```mermaid
flowchart TB
    subgraph S1["✅ Stage 1: Cold start · mission 1"]
        direction LR
        T1["1 · Project and<br/>test runner"] --> T2["2 · Electrics, fuel,<br/>engine"] --> T3["3 · Checklist<br/>files"] --> T4["4 · Referee"]
        T4 --> T5["5 · Mission 1<br/>and scoring"] --> T6["6 · Instructor"] --> T7["7 · Instrument<br/>panel"] --> T8["8 · Logbook and<br/>saving"]
    end

    subgraph S2["🟡 Stage 2: First flight · built, needs a hands-on flight"]
        direction LR
        T9["9 · Flight<br/>model"] --> T10["10 · Takeoff, limits,<br/>crashes"] --> T11["11 · View, keyboard,<br/>sound, Free Flight"]
    end

    subgraph S3["⬜ Stage 3: Takeoff and landing · missions 2 and 3"]
        direction LR
        T12["12 · Flying and<br/>landing scores"] --> T13["13 · Missions<br/>2 and 3"]
    end

    subgraph S4["⬜ Stage 4: The full lap · mission 4"]
        direction LR
        T14["14 · Mission 4<br/>and lap map"] --> T15["15 · Ranks and fading<br/>instructor"] --> T16["16 · Release<br/>builds"]
    end

    subgraph S5["⬜ Stage 5: Engine failure · mission 5"]
        T17["17 · Mission 5"]
    end

    S1 --> S2 --> S3 --> S4 --> V1(["🏁 First playable version"]) --> S5

    classDef done fill:#2e7d32,stroke:#1b5e20,color:#ffffff
    classDef testing fill:#ffb52e,stroke:#8a5a00,color:#11130f
    classDef todo fill:#e0e0e0,stroke:#757575,color:#212121
    classDef goal fill:#1565c0,stroke:#0d47a1,color:#ffffff

    class T1,T2,T3,T4,T5,T6,T7,T8 done
    class T9,T10,T11 testing
    class T12,T13,T14,T15,T16,T17 todo
    class V1 goal
```

| Colour | Meaning |
|---|---|
| Green | Built and tested |
| Amber | Built and passing tests, not yet flown by hand |
| Grey | Not started |

## Still to check for Stage 2

- [ ] Take off, circle the airport, and land by keyboard
- [ ] Find the runway by looking left on the way round
- [ ] The stall horn warns in time
- [ ] Switching windows mid-turn pauses safely
- [ ] 60 frames per second on a real computer
- [ ] The sounds sound right
- [ ] It runs on Windows

## Small things left for later

- A held throttle, mixture, or trim key can jump after the computer stutters.
- The altimeter dial tops out at 5,000 ft.
- Buildings, the water tower, and trees can be flown through.
- After landing in Free Flight, "Start over" is the only way back to the pad (task 14 adds **Clear Runway**).
- Bounces under 3 m aren't recorded, which matters when task 12 scores the hardest touchdown.
