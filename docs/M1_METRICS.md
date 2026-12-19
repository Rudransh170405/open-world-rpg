# M1 metrics

Measured, not guessed (DEVELOPMENT_ROADMAP M1 exit criteria). Movement and vehicle numbers come
from the headless integration tests (`METRIC` lines in the test log); the same tests run in CI,
so a tuning change that moves a number shows up there. Frame times come only from the dev laptop.

## Character (`actors/character/default_movement.tres`)

| Metric | Value | Source |
|---|---|---|
| Walk speed (stick < 50 %) | 1.80 m/s | `test_character_motor.gd` |
| Run speed | 5.00 m/s | 〃 |
| Sprint speed | 7.50 m/s | 〃 |
| Jump height, full hold | 1.26 m (target 1.2) | 〃 |
| Jump height, tap | 0.59 m | 〃 |
| Airtime, full jump | 0.67 s | 〃 |
| Step-up | 0.20 m ✓, 0.35 m ✓, 0.50 m ✗ | 〃 |
| Slopes | 30° ✓, 45° ✓, 50° ✗ | 〃 |
| Gravity / coyote / buffer | 22 m/s² · 0.1 s · 0.1 s | tuning file |

## Camera (`camera/camera_rig.tscn`)

| Metric | Value |
|---|---|
| On foot | pivot 1.6 m, arm 4 m, FOV 70°, pitch −80°…+45° |
| Vehicle | arm 6 → 8.5 m and FOV 70 → 84° with speed (0 → 40 m/s); recentres 1.5 s after the last look input |
| Wall test | arm shortened to 1.86 m, camera never inside geometry |
| Teleport | pivot on the player the next frame (hard cut) |

## Car (`actors/vehicle/default_sedan.tres`, VehicleBody3D under Jolt, D-05)

| Metric | Value | Source |
|---|---|---|
| 0–100 km/h | 6.2 s | `test_vehicle.gd` |
| Speed after 510 m from standstill | 120 km/h | 〃 |
| Braking 120 → 0 km/h | 48.9 m, 3.3 s | 〃 |
| Turn at half throttle, full lock | 124° in 3 s | 〃 |
| Drift with no steering over 510 m | < 2 m | 〃 |
| Top speed (engine fades to 0) | 162 km/h by design | tuning file |
| Exit allowed below | 3 m/s | tuning file |

## Frame time on the dev laptop (D-13)

i5-1135G7 + Iris Xe, 1280×720, `--perf-route` (walk to car → drive 1 km → exit). Budget: p95 ≤ 33.3 ms.
Keep Mobile unless Forward+ is within 10 %.

| Renderer | p50 ms | p95 ms | p99 ms | max ms | frames > 33 ms | Result |
|---|---|---|---|---|---|---|
| **Mobile** | 16.67 | **16.67** | 16.99 | 33.33 | 0 of 3404 | ✅ within budget, locked to 60 FPS by vsync |
| Forward+ | 16.67 | 24.10 | 38.49 | 54.69 | 50 of 3280 | p95 45 % worse than Mobile |

Run 2026-12-19 on the owner's laptop, both routes completed (1000 m, max 2.4 m off the road
centreline). **Decision (D-13): keep Mobile.** Forward+ is not within 10 %.

Mobile sat on the 60 Hz vsync cap, so its real headroom is larger than these numbers show. To
measure it later (M2 streaming will need it), add `--disable-vsync`:
`... --path . --resolution 1280x720 --disable-vsync -- --perf-route`.

## Handling sign-off

**Signed off 2026-12-19 by the owner:** driving on the laptop "works fine, everything works good". No tuning changes requested; the values above stand. D-05 holds: `VehicleBody3D`, no custom raycast vehicle.
