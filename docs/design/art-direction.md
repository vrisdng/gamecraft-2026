# Art direction and assets

[Back to the overview](README.md)

The art is ready for review but is **not in the graybox**, on purpose: we tune gameplay with plain shapes first, then add art.

**Interactive preview:** [art review page](https://claude.ai/artifact/WKxXTYt4MZJK2vDqA2nCF6) shows every animation live, with sound, in the browser. Its labels are in Chinese, but the animations speak for themselves. The GIFs on this page show the same things.

## Contents

1. [Style](#1-style)
2. [Characters](#2-characters)
3. [Animations in context](#3-animations-in-context)
4. [Walls, gate and speed strip](#4-walls-gate-and-speed-strip)
5. [Charge bar](#charge-bar)
6. [Text pop-ups and sounds](#6-text-pop-ups-and-sounds)
7. [File naming and how to use the sprites](#7-file-naming-and-how-to-use-the-sprites)
8. [Still to decide](#8-still-to-decide)

---

## 1. Style

- **Pixel art.** Canvas 560 x 360, shown at 2x. One tile = 16 px.
- **Palette "A": neon on dark.**

| Role | Colour |
|---|---|
| Background | `#151e2b` |
| Blue team | `#61bfff` |
| Orange team | `#ff9759` |
| Gold | `#ffcd53` |
| Floor tile dots (kept very faint on purpose) | `#1b2534`, second floor tone `#17202d` |

- **Shape = character type, colour = team.** Never use colour alone to tell characters apart.
- Readable for people watching over your shoulder: wall damage, gold carried and hit effects should all be obvious at a glance.
- Theme stays abstract for now (mine treasure hunt and Singapore street are the two candidates). Things added to the field mid-match are drawn as abstract shapes for now too.

![Scene mock-up](art/preview/scene-mockup.png)

## 2. Characters

![Characters, every action](art/preview/characters.png)

| | Body (px) | Default look | Personality in motion |
|---|---|---|---|
| Agile (small) | 10 x 9 | small blob with a tuft | hops in place faster and faster while charging, then shoots out leaving afterimages |
| Mid (medium) | 14 x 13 | the original round blob, unchanged | puffs up while charging, then shoots off like a released balloon |
| Heavy (large) | 20 x 16 | **miner helmet with a lamp** (variant A, chosen) | sinks down and stomps, kicking up dust, then headbutts forward with sparks |

All frames are 32 x 32 with the feet on row 26, so every character lines up on the same ground line.

Actions available for each type and team: `idle`, `idle_long`, `walk`, `charge`, `hold`, `burst`, `perfect`, `impact`, `recoil`, `push`, `hurt`, `dizzy`, `fall`, `ready`.

Each action is designed around the character, not just a squash and stretch. The game code handles horizontal movement; the frames do not move the character sideways.

### Variants (not chosen yet)

![Variants](art/preview/variants.png)

- Agile: B goggles, C ninja headband, D long ears, E lightning hair, F white scarf.
- Mid: B baseball cap, C cowlick, D headphones, E sweatband, F small backpack.
- Heavy: A miner helmet (default), E hard hat, F goggles, G viking horns, H sledgehammer on the back, I bulldozer blade, J big beard.

Variant sheets exist for idle, walk, charge, hold and burst. They are in `art/sprites/variants/`.

## 3. Animations in context

Small scenes that show the actions together. 20 frames per second. Every action for every character, animated, is on the [animation page](animation.md).

| | |
|---|---|
| **PERFECT**: release inside the cyan zone. Each type has its own special move (Agile: three cyan afterimages; Mid: a cyan air ring; Heavy: its head lamp turns cyan). ![](art/preview/anim_perfect.gif) | **Hit a brick wall**: Agile bounces off (BONK); Mid breaks it (BANG!); Heavy smashes through and keeps sliding (BANG!! with screen shake). ![](art/preview/anim_brick.gif) |
| **Hit a thick wall** (shown with option A, iron bands). ![](art/preview/anim_thick.gif) | **Fall into a pit**: shrink, fall, respawn blinking at home. ![](art/preview/anim_fall.gif) |
| **Two players clash**: CLASH! ![](art/preview/anim_clash.gif) | **Get hit**: gold pops out. ![](art/preview/anim_hit.gif) |
| **Push against a wall**. ![](art/preview/anim_push.gif) | **Idle for a long time**. ![](art/preview/anim_idle.gif) |

Rules shown in these scenes (they match the gameplay):

- Agile cannot break even brick walls; it bounces off with a grey BONK.
- Heavy breaks brick more easily and slides further forward after breaking it.
- Breaking something gets a yellow BANG! (small, medium or large by character). Not breaking it gets a grey BONK. Two BANGs meeting get a cyan CLASH!.

## 4. Walls, gate and speed strip

![Walls and props](art/preview/walls-and-props.png)

- **Steel**: grey-blue plate with rivets. Unbreakable.
- **Brick**: purple bricks. One hit, bricks fly out.
- **Thick**: three hits. It must be obvious how many hits are left. The wall always stays full height; when hit it shakes and its outline flashes white. **Three options to pick from**: A iron bands that snap one by one, B cracks and missing corners, C three indicator lights.
- **Speed strip** (replaces the old launch pad): cyan arrow tiles.
- **Gate D1**: a glowing bar in the team colour that closes from both sides with a white seam in the middle. (Gates are not on map v3; the asset is ready for later maps.)
- **Effects**: dust, sparks, clash sparks, brick and thick-wall debris.

## Charge bar

![Charge bar](art/preview/charge-bar.png)

44 x 10 px, 41 frames. The whole bar is 2 seconds; each pixel is 0.05 s. Pick the frame by charge time: `frame = min(40, floor(seconds x 20))`.

| Zone | Time | Look |
|---|---|---|
| Tap | 0 to 0.42 s | dark |
| Medium | 0.42 to 1.5 s | white / light yellow |
| PERFECT | 1.35 to 1.45 s | narrow cyan zone, with bright lines sticking out above and below the bar |
| Full | 1.5 to 1.8 s | amber gold |
| Warning | 1.8 to 2.0 s | red |
| Over-charge | 2.0 s | blows up |

Entering the PERFECT zone plays its own sound (`perfect_in.wav`); releasing inside it plays `perfect_go.wav` plus the PERFECT! text. The three "extra" frames are flash states.

## 6. Text pop-ups and sounds

![Text pop-ups](art/preview/text-popups.png)

Each pop-up is 14 frames: pop in, hold, float up and fade. Files: `text_bang_S/M/L`, `text_bonk`, `text_clash`, `text_perfect`.

Placeholder 8-bit sounds in `art/sfx/` (to be replaced later):

| File | When |
|---|---|
| `bang_s.wav`, `bang_m.wav`, `bang_l.wav` | BANG from Agile, Mid, Heavy |
| `bonk.wav` | hitting something you cannot break |
| `clash.wav` | two BANGs cancel out |
| `crumble.wav` | a wall breaks |
| `hit.wav` | a player gets hit |
| `gold.wav` | gold sound |
| `fall.wav`, `respawn.wav` | falling into a pit, coming back |
| `perfect_in.wav`, `perfect_go.wav` | entering the PERFECT zone, releasing in it |

## 7. File naming and how to use the sprites

Every sheet is a single horizontal strip. The size of one frame and the number of frames are in the file name:

```
<type>_<team>_<action>_<frame width>x<frame height>_<frame count>f.png

heavyA_orange_charge_32x32_3f.png   -> Heavy (look A), orange team, charge, 3 frames of 32x32
chargebar_44x10_41f.png             -> charge bar, 41 frames of 44x10
wall_steel_16x16.png                -> single 16x16 tile
```

- Types: `agile`, `mid`, `heavyA` (defaults); variants add a letter (`agileB`, `midD`, `heavyG`...).
- In Godot: import with **Filter off** (nearest) so pixels stay sharp, then use `hframes` = frame count on a `Sprite2D` or slice into `SpriteFrames`.
- The `anim_*.gif` files in `art/preview/` are only for looking at; the game uses the PNG strips.

## 8. Still to decide

- Pick the character variants (or keep the plain defaults for Agile and Mid).
- Pick the thick wall option: A iron bands, B cracks, C indicator lights.
- Real sound effects to replace the placeholders.
- Later: comic-panel special animations for big moments (both players grab the same gold, players collide, someone gets knocked into a pit).
