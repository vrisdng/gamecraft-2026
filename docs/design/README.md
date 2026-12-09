# Lobang! design pack: art and graybox map

A quick summary of where the art and the first map stand. Read this page first (about 2 minutes). Each section links to a page with more detail if you want it.

> **New:** [What's next and how you can help test](plans/README.md) · [Hit-feel lab](hitlab/index.html) (open in a browser)

> Every number here is a **starting point**. Most come from scripts or the graybox, not from real playtests. Anything marked *proposal* has not been agreed or tested yet.

## The game in one line

Two players, one keyboard, top-down 2D. Grab gold in the middle, carry it home, bank it. **BANG** is the only action: hold to charge, release to dash forward and fire a fan-shaped shockwave. It breaks walls, knocks gold loose and pushes players.

## The map in 30 seconds

![Map v3 plan](map/images/map-v3-plan.png)

- **Idea:** *a house that gets blasted open*. The match starts as many small rooms. As players smash walls, it opens up into a few big halls.
- **Structure:** steel pillars on a grid (unbreakable skeleton) with breakable walls in between, like a building's frame and infill.
- **Three wall types:** steel (never breaks), thick (3 hits), brick (1 hit). Walls also block shockwaves.
- **Body type decides your route:** Agile (small) slips through narrow slits but breaks nothing. Heavy (large) rams through walls. Mid sits in between and uses the corner door.
- **Symmetry:** a 180-degree turn, not a left-right mirror. Both players get the same routes, but the map reads like a pinwheel, not a folded grid.
- **Inspired by:** capture-the-flag "braided" routes, Mario Kart 64's Block Fort, Bomberman, Teardown, Moving Out and Overcooked. Details in the map page.

**More:** [Map design and inspiration](map-design.md)

## The numbers in 30 seconds

Time to the gold and back home, on map v3 (script estimate checked against the graybox; not playtested):

| | To the gold (first trip) | Home with 1 gold | Home with 3 gold |
|---|---|---|---|
| Agile (small) | 2.9 s | 4.4 s | 9.0 s |
| Mid (medium) | about 3.8 s | 4.5 s | 7.0 s |
| Heavy (large) | 3.5 s | 4.9 s | 6.0 s |

"Home" times assume the player has already opened their own shortcut.

- Agile arrives first and is best at carrying **one** gold at a time.
- Heavy is best at carrying **three** at once, because it smashes a straight road home.
- That road is open to everyone, so Agile's job is to chase and harass Heavy.

**More:** [Numbers and how they were worked out](numbers.md)

## The art in 30 seconds

![Characters](art/preview/characters.png)

- Pixel art on a dark neon palette. Blue and orange show the team; **shape** shows the character type.
- Three body types, each with its own animation personality (Agile hops, Mid puffs up like a balloon, Heavy stomps and headbutts with its helmet).
- Walls, gate, speed strip, charge bar, comic text pop-ups (BANG!, BONK, CLASH!, PERFECT!) and placeholder 8-bit sounds are done.
- The art is **not** in the graybox yet, on purpose: we test gameplay first.

![Heavy, every action](art/preview/actions_heavyA_blue.gif)

**More:** [Art direction and asset list](art-direction.md) · [Animation: every action, scenes, planned comic cut-ins](animation.md) · [Live interactive preview](https://claude.ai/artifact/WKxXTYt4MZJK2vDqA2nCF6) (labels in Chinese)

## What is in this folder

| Folder | What it holds |
|---|---|
| `map/images/` | The map plan and the route diagram per body type |
| `map/level/` | The map v3 level data file for the graybox (Godot) |
| `map/tools/` | Python scripts that compute route times and draw the plans |
| `art/preview/` | Contact sheets and animated GIFs, for a quick look (see [animation.md](animation.md)) |
| `art/sprites/` | The actual sprite sheets (default characters, walls, FX, UI) |
| `art/sprites/variants/` | Alternative character looks, not chosen yet |
| `art/sfx/` | Placeholder 8-bit sound effects |
| `hitlab/` | Hit-feel lab: a browser page to try BANG settings against a dummy |
| `plans/` | Planned changes not in the game yet, and what to test |

## Still open

- Map shape: the v3 grid feels too square. Three less boxy directions are sketched (diagonal, ring road, pinwheel). Not decided.
- Three new map pieces are designed but not in the graybox yet: corner door, serving hatch, change slots.
- Win condition: currently "first to bank 5 gold". A tug-of-war score bar with a time limit is a *proposal*.
- Character variants (hats, goggles and so on) are waiting to be picked.
