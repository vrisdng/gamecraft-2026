# Lobang! level format

A level is a GDScript file in this folder with one constant, `DATA`, and no code. List it in `levels.gd` to make it playable.
On the start screen, press **M** to cycle maps. `res://levels/level_1.gd` is the reference.

The field is the level's `floor` (default `Rect2(32, 112, 1472, 672)`, enlarged 12-08; the screen is 1280×720 and the camera zooms to fit the floor). The two homes (banks) come from `homes` (default 144 wide, full height, at each end) and can sit anywhere, even side by side in the middle; the walls around the floor and the banks are resized to match. Loose gold bounces off a bank from whichever side it comes, nothing appears within 16 of a home, and change slots inside a home are skipped.
Graybox only: levels hold geometry, never art.

| key | meaning |
|---|---|
| `name` | Shown on the start screen. |
| `symmetry` | `"turn"`: everything in `half` is placed as written and again turned 180° around `center`. `"none"`: placed once. |
| `center` | Turning point for `symmetry`. |
| `grid` | `x`, `y`: grid lines. `pillar`: steel pillar size. `pillar_rows`: y indexes that get a pillar on every x line. |
| `half.edges` / `fixed.edges` | `[axis, line, bay, type]`. `"v"`: wall on `grid.x[line]` spanning row `bay` (from 1). `"h"`: wall on `grid.y[line]` spanning column `bay`. Types: `brick` (1 hit), `thick` (3 layers), `slit` (thick with a 24 gap only the small character fits), `door` (steel with a 48 gap), `gate` (door that the switch opens and shuts), `wide` / `none` (no wall). |
| `half.walls` / `fixed.walls` | `{kind, rects}` free-standing walls. `kind`: `steel`, `thick`, `brick`, `crate`, `gate`. All rects of one entry share hits. |
| `half.barrels` | Barrel positions. |
| `half.pits` | Pit rects. |
| `half.strips` | `[rect, direction]` speed strips: walking along `direction` is ×1.5. `[rect, direction, "belt"]` is a belt: the same for people, and loose gold on it drifts along `direction` (150 px/s, on top of its own sliding) until it leaves the belt or a wall stops it. Drawn with gold edges. |
| `half.labels` / `fixed.labels` | `[position, text]` room names drawn on the floor. |
| `slot_first`, `slot_every` | Optional. Seconds to the first change-slot event and between events (default 25 and 15). |
| `floor`, `homes`, `center` | Optional. Floor rect, `[blue, orange]` home rects, and the turning point. |
| `half.corner_doors` | `{hinge, frames: [rect, rect], start}`. A swing door that sits in `frames[start]` and moves to the other frame each time a BANG or barrel reaches it. |
| `half.low_walls` | Rects of serving hatches: they stop people (physics layer 4) but not gold, blasts or line of sight. Read them with `arena.low_rects()`; they are not in `arena.solid_rects()`. |
| `half.slots` / `fixed.slots` | Change slot points. In `half`, each point pairs with its turned twin. In `fixed`, a point pairs with another listed point that is its turned twin, otherwise it stands alone. From `slot_first` (25 s), every `slot_every` (15 s) an empty pair flashes 3 s, then grows a brick block (48), a crate or a barrel. An entry can also be `{"at": Vector2(x, y), "piece": "crate"}` (`brick`, `crate` or `barrel`): that pair always grows that piece. In `fixed`, either twin can name it. |
| `fixed.switch` | Hitting it with BANG opens or shuts every gate. Leave it out for no switch. |
| `fixed.court` / `fixed.courts` | Gold court(s) drawn on the floor. |
| `fixed.spawn_zone` | Gold appears only inside this rect. |
| `fixed.spawn_zones` | Several gold zones instead of one. Each match the opening gold appears in two zones picked at random (`opening_split` pieces, default 1, in the second); every refill appears in a random zone other than the one its trigger piece came from (with two zones: the other end). |

Sizes used by the characters (see `gameplay/characters.gd`): collision diameters 18 / 28 / 38. Slit 24, door 48.
Run the checks headless: `godot --headless --path . --script <test>.gd`.
