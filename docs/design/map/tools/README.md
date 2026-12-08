# Map scripts

Python 3 + numpy. They compute route times for map v3 and draw the plan images. See [../../numbers.md](../../numbers.md#7-how-the-numbers-are-calculated) for the method.

```bash
python3 map2_numbers.py nums.json          # route times, seconds saved per wall
python3 map2_draw.py nums.json plan.html   # map plan (HTML + SVG)
python3 map2_sim.py runs.json              # each body type runs to the gold and back
python3 map2_simdraw.py runs.json routes.html
```

Change the layout only in `map2_layout.py`. The level file in `../level/level_1_wide.gd` is generated from it.
Numbers are estimates (path length / speed), not playtest results.
