# Map design and inspiration

[Back to the overview](README.md)

This page explains why the first map looks the way it does and where each idea came from. For the times and stats behind it, see [numbers.md](numbers.md).

## Contents

1. [The core idea](#1-the-core-idea)
2. [How the map is built](#2-how-the-map-is-built)
3. [Walk through the plan](#3-walk-through-the-plan)
4. [Body types and routes](#4-body-types-and-routes)
5. [Where the ideas came from](#5-where-the-ideas-came-from)
6. [Rules we use to check the map](#6-rules-we-use-to-check-the-map)
7. [How we got here (versions)](#7-how-we-got-here-versions)
8. [Open questions](#8-open-questions)

---

## 1. The core idea

**A house that gets blasted open.** The match starts as a set of small rooms. Brick walls fall first and rooms merge into halls. Thick walls fall later. In the end only the steel skeleton is left.

Every wall and every gadget has to serve that one sentence. If we cannot say how something serves it, it does not go in.

Why this helps the game:

- The early game is slow and safe (lots of cover, few straight lines).
- The middle game is a guessing game in a maze of half-broken walls.
- The late game is open and dangerous. Only the steel is left to hide behind.
- Breaking a wall opens a shortcut for you, but also for your opponent. So every hit is a decision.

## 2. How the map is built

The map is built the way a building is.

| Building idea | In Lobang! |
|---|---|
| **Column grid** | Steel pillars sit on a 7 x 3 grid of bays. They never break. |
| **Infill walls** | Walls between pillars are brick (1 hit) or thick (3 hits). They are the parts you smash. |
| **Screen wall** | A short steel wall right in front of each home door (from traditional courtyard houses). The carrier must pick left or right; the chaser must guess. |
| **Figure-ground** | We draw the map three times in black and white: at the start, after all brick is gone, and with only steel left. Each drawing must still show clear routes. |
| **Circulation** | Three routes from each home to the gold, which cross each other so a carrier can switch mid-way. |

Field size: 1472 x 672 px (16:9 window 1280 x 720). Each home is 144 px wide. The gold spawns only in the gold hall at the centre.

**Symmetry:** the orange half is the blue half turned 180 degrees. Both players have the same distances, but on your left is the dense side (small rooms, alleys) and on your right is the open side (plaza with a pit). It looks like a pinwheel, not a mirror image.

**Ruin first, then walls.** We designed the "everything broken" version first and made sure it is still a playable map. Then we added brick and thick walls on top. That way the end state never turns into a straight race.

## 3. Walk through the plan

![Map v3 plan](map/images/map-v3-plan.png)

The numbers below match the black circles on the plan. Yellow tags show how many seconds a wall saves once broken (script estimate). Blue tags mark walls that do not save time but block shockwaves and throw debris.

1. **Corner door** *(new piece, not in graybox yet)*: one door, two doorways (middle route and plaza). It always blocks one of them. Hit it to swing it. Carry gold out, hit it behind you, and the chaser is shut in. If someone breaks the thick wall beside it, it stops working.
2. **Screen wall**: last obstacle before home. Left or right?
3. **Barrel room (key room)**: a dead end at the start (only Agile can squeeze in). Blow up the TNT barrel and two walls open at once, turning the alley into a through route.
4. **Middle route**: two staggered walls force a snake path (gap 71 px). Each wall is a short steel stub plus a long brick section. Break the brick and the route goes straight; the steel stub stays as cover.
5. **Plaza route**: open from the start. A speed strip points toward your home. Fastest way back, but it runs right next to the pit.
6. **Steel pillar in the gold hall**: players circle it while fighting; it blocks shockwaves.
7. **North hall**: the end of Blue's alley comes out right at Orange's plaza exit. It is Blue's ambush spot (and the south hall is Orange's).
8. **Serving hatch** *(new piece, not in graybox yet)*: a low opening in the gold hall wall. Gold and shockwaves pass, players do not. BANG the gold through it to your own side.
9. **Alley partitions are brick**: they do not shorten any route, but hitting them sends debris that stuns whoever is behind (0.3 s).
10. **Change slots (purple "?")** *(new piece, not in graybox yet)*: every so often a random slot flashes for 3 s, then grows a brick, crate or TNT barrel, mirrored on both sides. Walls come back, so there is always something to smash.

Other numbers from the script: steel is about 6% of the field; breakable walls are about 64% of all wall length.

## 4. Body types and routes

Body size is not just a look. It decides which routes you can use.

| Opening | Width | Agile (18) | Mid (28) | Heavy (38) |
|---|---|---|---|---|
| Slit | 24 px | fits | no | no |
| Door | 48 px | fits (two side by side) | fits, one at a time | just fits, nowhere to dodge |
| Open side | about 132 px | easy | easy | easy |

What that means on this map:

- **Agile** cannot break any wall, so it lives on slits and doors. It always takes the same snake path and always arrives first.
- **Mid** breaks brick in one hit and thick walls in three. Its special trick is the corner door.
- **Heavy** rams straight through brick and breaks thick walls in one hit. It carves its own straight road home, which everyone can then use.

So "the house gets emptier" is really a tug of war between Agile (wants walls) and Heavy (wants no walls).

![Routes by body type](map/images/map-v3-routes-by-body-type.png)

## 5. Where the ideas came from

We studied well-reviewed multiplayer and party games and took one lesson from each. The ones marked **in v3** are already in the map.

### Games closest to Lobang! (grab and carry home)

| Game | What it does | What we took | Status |
|---|---|---|---|
| **Capture the flag maps** (Unreal community guide) | Routes between bases "braid" together so a flag carrier can switch paths. | Three routes that cross mid-way; a short steel wall at each crossing. | in v3 |
| **Moving Out** | You can carry a sofa through the door, or throw it through a window. | The serving hatch: gold passes, players do not. | designed, not built |
| **Pikmin 4** (Dandori battles) | Big treasure appears at a fixed time and place, announced in advance. | Crown gold that appears on a timer in the north and south halls. | proposal |
| **Brawl Stars** (Gem Grab) | Diagonal symmetry; open middle, bushy side paths. | Confirms the turned symmetry and the dense side / open side split. | in v3 |

### Destructible levels

| Game | What it does | What we took | Status |
|---|---|---|---|
| **Bomberman** | A fixed grid of hard blocks with soft blocks in the gaps. | Steel pillar grid plus breakable infill. "Draw the ruin first." | in v3 |
| **Teardown** | "Levels should be small and dense, so shortcuts are interesting." | Every breakable wall must save time or give cover; we measure each one. | in v3 |
| **Rainbow Six Siege** | Three wall grades: breakable, partly breakable, unbreakable. | Brick, thick and steel walls. | in v3 |
| **Monaco** | Each character reads the same map differently (the Mole digs through walls). Wall states are steps, not health bars. | Body type decides the route; thick walls show 3, 2, 1 hits left. | in v3 |
| **The Finals** (Cashout) | The developers track how often a deposit gets stolen. | Playtest target: about 1 in 3 carries gets intercepted. | playtest metric |

### Local party games

| Game | What it does | What we took | Status |
|---|---|---|---|
| **Mario Kart 64** (Block Fort) | Right-angle turns and small entrances turn a race into a siege. | Doorways are offset, so no straight line from home to gold. | in v3 |
| **Overcooked** | The kitchen changes mid-level, announced in advance. | Change slots and the corner door. | designed, not built |
| **TowerFall** | Built for people watching in the same room. | Everything (wall hits left, gold carried) must be readable by spectators. | art goal |
| **Videoball** | One button with charge levels, like BANG. Over-charging creates a block instead of a penalty. | Idea for what over-charging could do. | idea |
| **Nidhogg** | Tug-of-war progress; the loser respawns closer. | Tug-of-war score bar as a win condition. | proposal |

### Classic multiplayer maps and level design theory

| Source | Lesson | How we use it |
|---|---|---|
| **Dust2** (Counter-Strike) | Two teams should meet "at about the right moment". | We compute when and where the two players meet on each route. |
| **Halo** (Bungie map guide) | Key fight spots need three or more entrances; no dead ends. | The gold hall has at least three ways in. |
| **Level Design Book** | One to three main routes; "circle a table" spaces. | The screen wall is a table to circle. |
| **Totten, *An Architectural Approach to Level Design*** | Figure-ground, compress then release. | Narrow alleys open into the gold hall and the plaza. |
| **Nintendo's four-step structure** (kishotenketsu) | Introduce, develop, twist, conclude. | Brick falls, thick falls, open end; the twist could be the crown gold. |
| **Mies van der Rohe, Brick Country House** | Walls that do not meet at corners; rooms flow into each other. | Direction for making v4 less boxy. |

## 6. Rules we use to check the map

Before drawing anything we compute it. A layout passes if:

- Both homes have exactly the same distances (the 180-degree turn guarantees it).
- Every opening fits the characters it is meant for (checked by a pathfinding script per body size).
- No room at the start has only one way in, unless it is a deliberate dead end (the barrel room).
- With all breakable walls gone, there are still at least two routes from each home to the gold that cannot see each other.
- Every breakable wall either saves time, gives cover or throws debris at someone. Otherwise it is removed.
- A shortcut that saves 0.5 to 1 s is fine. One that saves 3 s or more needs a real cost.

The scripts are in [map/tools/](map/tools/).

## 7. How we got here (versions)

| Version | What changed | Feedback |
|---|---|---|
| v1 | Small field, rooms on a 5 x 3 grid. | "Too simple, design for its own sake." Rebuilt. |
| Graybox v2 | First playable graybox. | "Not enough room for mind games." Choice was to enlarge the field. |
| v2 wide | 16:9 field, braided routes, offset doors, ruin-first. | "Too much steel. Destruction should be part of the fun." |
| **v3 wide** (current) | Less steel, partitions back to brick, serving hatch, corner door, change slots. | "Too square and rigid; the pit and speed strip feel stiff." |
| v4 | Three directions sketched (below). | Not chosen yet. |

The v3 walls are already in graybox v4 (press **M** on the start screen to switch to the second map). The three new pieces are not built yet.

## 8. Open questions

- **Less boxy shape.** Three directions are sketched: A *diagonal* (gold hall turned 45 degrees, X-shaped field), B *ring road* (round gold hall with a one-way speed loop around it), C *pinwheel* (only right angles, walls flung out from the gold hall's corners, pit moved to the middle of the plaza with bridges). Not decided.
- **Pit and speed strip** should move from the edge into the middle of the plaza, with islands and a narrow bridge, so the fast route is also the risky one (*proposal*).
- **Agile's slits** are all in thick walls, so Heavy can erase them in one hit. One unbreakable slit per side would protect Agile, but adds steel (*proposal*).
