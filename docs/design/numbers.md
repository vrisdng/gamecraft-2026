# Numbers and how they were worked out

[Back to the overview](README.md)

All values are **starting points**. Character stats are what graybox v4 uses. Route times come from a script (path length divided by speed) and were checked against the graybox in a headless run. **Nobody has playtested these yet.** Anything marked *proposal* is not agreed.

## Contents

1. [Route times on map v3](#1-route-times-on-map-v3)
2. [What the times mean](#2-what-the-times-mean)
3. [Character stats](#3-character-stats)
4. [BANG levels](#4-bang-levels)
5. [Walls](#5-walls)
6. [Gold and winning](#6-gold-and-winning)
7. [How the numbers are calculated](#7-how-the-numbers-are-calculated)
8. [Knobs we may turn after playtesting](#8-knobs-we-may-turn-after-playtesting)

---

## 1. Route times on map v3

Blue side, gold placed just left of the gold hall pillar at (716, 448). Orange is the same, turned 180 degrees.

| | First trip to the gold | Later trips to the gold | Home with 1 gold | Home with 3 gold |
|---|---|---|---|---|
| Agile (small) | 2.9 s | 2.9 s | 4.4 s | 9.0 s |
| Mid (medium) | about 3.8 s | 3.2 s | 4.5 s | 7.0 s |
| Heavy (large) | 3.5 s | 3.5 s | 4.9 s | 6.0 s |

Notes:

- "Home" columns assume the player's own shortcut is already open.
- **Agile** can break nothing, so its time never changes. It squeezes through the slit in the gold hall's west wall.
- **Mid**, first trip: knock the corner door (3.7 s + 0.15 s). If it also breaks the first brick wall on the way, about 3.5 s + 0.3 s. After both middle brick walls are gone: 3.2 s. On the first trip it gets home with 1 gold in 5.2 s (through the door), or 4.9 s.
- **Heavy**: rams through the first brick wall and breaks the gold hall's thick wall without stopping. If it does not break anything and goes around via the door, it needs 4.5 s. Ramming saves about 1 s per trip, from the first trip on. With the straight road fully open: home in 4.9 / 5.4 / 6.0 s with 1 / 2 / 3 gold.

The route diagram shows each character's path second by second:

![Routes by body type](map/images/map-v3-routes-by-body-type.png)

(The diagram is drawn by the simulation script and may differ from the table by 0.1 s.)

### Does BANG slow you down while running?

We measured it in the graybox (headless, holding right, tapping BANG once on the way):

- A tap BANG is a 0.14 s dash at about 214 px/s. The shockwave fires at the end of the dash and reaches 65 px ahead. You do not have to stop.
- Mid breaking a brick wall on the run: about 0.15 s slower than running past (0.22 s if you press late and bump the wall).
- Heavy ramming through a brick wall: about 0.12 s **faster** than running past (it gets a speed boost).
- Heavy tapping a thick wall: no slowdown.
- Mid tapping a thick wall removes only one layer; the wall stays.

An earlier version of the table assumed a 0.4 s stop for every knock and wall hit. That was a guess and has been replaced by these measured values.

## 2. What the times mean

**Agile is the opener.** It arrives first and carries one gold at a time. Carrying three makes it so slow (9.0 s) that it basically never makes it home.

**Heavy is the hauler.** It is the slowest runner, but breaking walls costs it almost no time, so it carves a straight road home. With three gold it is the fastest of all (6.0 s).

**Mid is the door keeper.** It can do a bit of everything. After breaking its own two brick walls it reaches the gold faster than Heavy (3.2 s vs 3.5 s). Its unique trick is shutting the corner door behind it. The corner door is not built yet, so whether this is enough is a playtest question.

**The straight road cuts both ways.** Heavy's road is open to everyone. An empty-handed Agile can run down it to Heavy's home in about 2.5 s. To get home safely Heavy needs this head start:

| Heavy carrying | Head start needed vs Agile | vs another Heavy |
|---|---|---|
| 1 gold | about 2.4 s | about 1.6 s |
| 2 gold | about 2.9 s | about 2.2 s |
| 3 gold | about 3.5 s | about 2.8 s |

Once Heavy breaks the thick wall next to the corner door, the door can no longer lock anyone in. It trades the door trick for a straight road.

The other way round, Agile carrying 1 gold on its own side needs only about 0.2 s head start against Heavy, because Heavy cannot use the slits and has to go around (about 780 px).

**How far ahead must a carrier be?** For Mid on the plaza route, an empty-handed chaser covers the same path in about 3.1 s. A carrier needs about 1.6 / 2.8 / 4.3 s head start with 1 / 2 / 3 gold. The bigger field makes carrying a lot harder than before (old map: 1.2 / 2.1 / 3.3 s).

## 3. Character stats

Shape tells the character apart, colour only tells the team. BANG range, charge time and cooldown are the same for everyone (fewer knobs to tune).

| | Agile (small) | Mid (medium) | Heavy (large) |
|---|---|---|---|
| Collision diameter | 18 px | 28 px | 38 px |
| Run speed, empty | 235 px/s | 215 px/s | 185 px/s |
| Speed with 1 / 2 / 3 gold | 142 / 99 / 70 | 142 / 114 / 91 | 124 / 112 / 100 |
| Knocked back by a full BANG | x1.3 (262 px) | x1.0 (201 px) | x0.7 (141 px) |
| Brick wall | cannot break (bounces off, "BONK") | 1 hit | rams straight through |
| Thick wall | cannot break | 1 layer per hit (3 hits) | 1 hit |
| Crate | can break | can break | can break |
| Fits through slits (24 px) | yes | no | no |

**Heavy extras** (so being slow pays off):

- Dash into a player: pushes them away (520), stuns for 0.4 s, knocks their gold loose.
- Its BANG knocks players 1.4x as far; loose gold flies toward it 1.5x as fast; its speed boost lasts 1.5x as long.
- After ramming through brick or a crate it slides 56 px further and gets a 0.6 s speed boost.
- When hit by a tap or medium BANG it drops only **one** gold, not all of them. Full charge or PERFECT still drops everything.

Speed formula in the code: `carry speed = carry_speed x carry_factor ^ (gold - 1)`.

Collision is a circle, so characters slide off wall corners instead of snagging. Agile's circle is a bit smaller than its sprite (easier to squeeze through); Heavy's is a bit smaller too (doors do not feel unfair).

## 4. BANG levels

Hold to charge, release to dash forward and fire a fan-shaped shockwave. You move slower while charging (down to 35% at full charge). Dash distance = 30 px + the distance you "saved up" by moving slowly (Mid at full charge dashes about 135 to 144 px). The dash stops at walls and never crosses a pit. Cooldown after a BANG is 1.2 s.

| Level | Hold time | On a player | Hits on a wall |
|---|---|---|---|
| Tap | under 0.42 s | interrupts their charge; radius 65 px | 1 |
| Medium | 0.42 to 1.5 s (except PERFECT) | stuns 0.35 s | 1 |
| PERFECT | 1.0 to 1.1 s exactly | stun, then knockback; cooldown drops to 0.78 s | 2 (assumed) |
| Full | 1.5 to 2.0 s | wide fan, knockback; radius 180 px | 2 |
| Over-charge | reaching 2.0 s | blows up on yourself: stunned 0.75 s, lose all gold | 0 |

Any hit knocks gold loose (Heavy exception above), and the gold flies toward the attacker. Two BANGs released within 0.13 s of each other with similar strength cancel out (**CLASH!**); otherwise the stronger one wins.

The charge bar shows these zones left to right, 1 px per 0.05 s, so you can tell the level without reading numbers (see [art-direction.md](art-direction.md#charge-bar)).

## 5. Walls

| Wall | Hits to break | Blocks shockwaves | On break |
|---|---|---|---|
| Steel / pillar | never | always | - |
| Thick | 3 (Heavy: 1) | until it breaks | debris flies out |
| Brick | 1 (Agile: cannot) | once | debris flies out |

- Hits from both players add up. A TNT barrel destroys brick and thick walls outright.
- Debris that hits a player stuns for 0.3 s but does not knock gold loose (*proposal*). Why 0.3 s: shorter than a direct medium hit (0.35 s), so hitting the player directly is always better; and much shorter than the BANG cooldown (1.2 s), so you cannot chain a hit after it.
- Wall thickness: steel and thick 24 px, brick 16 px. Doors 48 px, slits 24 px.

### How much time each wall saves (map v3, script estimate)

Shown as yellow tags on the [map plan](map/images/map-v3-plan.png). The big savers are the alley's north thick wall (7.3 s, opened by the barrel), the wall into the vestibule (4.5 s) and the small-room wall (2.7 s). Walls that save nothing are kept only if they block shockwaves or throw debris at someone; otherwise they are removed.

A useful rule from the design doc: a shortcut that saves 0.5 to 1 s is fine as is. One that saves 3 s or more must have a real cost, or it becomes the only route anyone takes.

## 6. Gold and winning

Current graybox rules:

- 3 gold on the field at the start; 9 in total per match; a new one flashes for 1 s before it appears.
- Carry up to 3 at once.
- First to bank 5 wins. Your home is a safe zone; gold cannot be blasted into a home.
- Fall into a pit: lose all gold, respawn at home.

*Proposal* (not decided): a shared **tug-of-war bar**. Every banked gold pushes it one step toward the opponent; reach the end to win, with a time limit (for example 3 minutes). It gives the trailing player a natural comeback. Rough match length if both players are even and bank one gold every 12 s each (a guess): 4 steps to win, about 1.6 minutes; 5 steps, about 2.5 minutes. First to 5 out of 9 is about 1 minute.

## 7. How the numbers are calculated

Scripts are in [map/tools/](map/tools/). Python 3 with numpy.

| Script | What it does |
|---|---|
| `map2_layout.py` | The whole map as data (grid, walls, doors, pits, strips) plus a grid pathfinder that respects each body size. |
| `map2_numbers.py` | Route times for each body type, seconds saved per wall, head start needed. Writes a JSON file. |
| `map2_sim.py` | Simulates each body type running to the gold and back, second by second. Writes a JSON file. |
| `map2_draw.py` | Draws the map plan (HTML with SVG) from the layout and the numbers. |
| `map2_simdraw.py` | Draws the route diagram from the simulation. |

Method:

1. The map is rasterised on a fine grid. Walls are grown by each character's radius, so a 28 px character cannot path through a 24 px slit.
2. Shortest paths are found with Dijkstra on that grid (16 directions, so paths are not stuck to 45-degree angles). Speed strips count when you move along their arrows. Path length / speed = time.
3. Each wall's value = (time with the wall) - (time without the wall).
4. Knocks and wall hits on the run use the values measured in the graybox (see section 1).

What the scripts ignore, so real play will be a little slower: the slowdown while charging, picking up gold, and the keyboard's 8 directions (the script moves at any angle).

To rebuild the images:

```bash
cd docs/design/map/tools
python3 map2_numbers.py nums.json
python3 map2_draw.py nums.json plan.html
python3 map2_sim.py runs.json
python3 map2_simdraw.py runs.json routes.html
# then screenshot the HTML, for example:
google-chrome --headless --window-size=1886,1423 --screenshot=plan.png plan.html
```

Note: the plan's yellow "seconds saved" tags and the script's own averages measure time to four points around the gold hall pillar, so they can differ slightly from the table in section 1, which uses one gold position.

## 8. Knobs we may turn after playtesting

The plan is to change nothing until we have played map v3. Things to count while playing:

- Does Agile get the first gold every single match? (It arrives about 0.6 s before Heavy.)
- How often does Heavy get intercepted when carrying 2 or more?
- How often does a carry get intercepted overall? Target: about 1 in 3.
- How many times per match does someone fall in a pit?

Backup knobs (*proposals*):

- Heavy must charge to medium to break a thick wall in one hit. Its first trip then costs it something.
- Cut a 24 px slit into each of the two middle brick walls. Agile's trip to the gold drops from 2.9 s to 2.7 s.
- Mid has no unique strength apart from the corner door. If it feels weak, give it a shorter cooldown.
