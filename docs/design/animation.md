# Animation

[Back to the overview](README.md) · [Art direction](art-direction.md)

All animation is pixel art, frames of 32 x 32 for characters. Previews on this page are scaled up and play at **8 fps** for the character sheets and **20 fps** for the scenes. In the game, horizontal movement comes from code; the frames themselves never move the character sideways.

**Interactive preview:** [art review page](https://claude.ai/artifact/WKxXTYt4MZJK2vDqA2nCF6) shows every animation live, with sound, in the browser. Its labels are in Chinese, but the animations speak for themselves. The GIFs on this page show the same things.

## Contents

1. [How each character moves](#1-how-each-character-moves)
2. [Every action, per character](#2-every-action-per-character)
3. [Scenes: actions together](#3-scenes-actions-together)
4. [Effects and pop-ups](#4-effects-and-pop-ups)
5. [Planned: comic-style special animations](#5-planned-comic-style-special-animations)

---

## 1. How each character moves

Each type has its own personality, so a charge or a hit does not look the same on all three. We do not rely on colour flashes to show state.

| | Charge | Release (burst) | PERFECT release |
|---|---|---|---|
| **Agile** | hops in place, faster and faster | shoots out, leaving afterimages | three cyan afterimages |
| **Mid** | puffs up like a balloon | shoots off like a balloon letting go | a cyan air ring |
| **Heavy** | sinks down and stomps, kicking up dust | headbutts forward with its helmet, sparks fly | its head lamp turns cyan and lights up |

## 2. Every action, per character

| Action | When it plays |
|---|---|
| `idle` | standing still |
| `idle_long` | standing still for a long time (dozes off) |
| `walk` | moving |
| `charge` | holding BANG |
| `hold` | fully charged, still holding |
| `burst` | releasing BANG: the dash |
| `perfect` | releasing inside the PERFECT zone |
| `impact` | hitting something that breaks |
| `recoil` | bouncing off something that does not break (BONK) |
| `push` | walking into a wall |
| `hurt` | hit by a BANG |
| `dizzy` | stunned |
| `fall` | falling into a pit (shrinks away) |
| `ready` | ready pose |

The number after each name in the previews is the frame count.

### Agile (small)

![Agile blue, every action](art/preview/actions_agile_blue.gif)

![Agile orange, every action](art/preview/actions_agile_orange.gif)

### Mid (medium)

![Mid blue, every action](art/preview/actions_mid_blue.gif)

![Mid orange, every action](art/preview/actions_mid_orange.gif)

### Heavy (large)

![Heavy blue, every action](art/preview/actions_heavyA_blue.gif)

![Heavy orange, every action](art/preview/actions_heavyA_orange.gif)

The sprite strips for all of these are in [art/sprites/](art/sprites/). Naming: `<type>_<team>_<action>_32x32_<frames>f.png`.

## 3. Scenes: actions together

Short mock-ups that show how the actions, walls, text and effects play together.

### PERFECT

Charge into the narrow cyan zone and release. A "ding" plays when you enter the zone; each type does its special release and a cyan PERFECT! pops up.

![PERFECT](art/preview/anim_perfect.gif)

### Hitting a brick wall

Agile cannot break brick: it bounces off with a grey BONK. Mid breaks it (yellow BANG!). Heavy smashes through, keeps sliding forward, gets a bigger BANG!! with an orange frame and screen shake.

![Brick wall](art/preview/anim_brick.gif)

### Hitting a thick wall

Needs three hits (Heavy: one). The wall stays full height; it shakes and flashes a white outline when hit, and shows how many hits are left. Shown here with option A (iron bands that snap one by one).

![Thick wall](art/preview/anim_thick.gif)

### Two BANGs clash

Both players release at almost the same moment with similar strength: the shockwaves cancel, cyan CLASH!.

![Clash](art/preview/anim_clash.gif)

### Getting hit

The hit player flinches and their gold pops out, flying toward the attacker.

![Hit](art/preview/anim_hit.gif)

### Falling into a pit

Shrink and fall, lose all gold, then respawn blinking at home.

![Fall](art/preview/anim_fall.gif)

### Pushing against a wall

![Push](art/preview/anim_push.gif)

### Idle for a long time

![Idle](art/preview/anim_idle.gif)

## 4. Effects and pop-ups

- **Text pop-ups**, 14 frames each (pop in, hold, float up and fade): BANG! in three sizes (Agile, Mid, Heavy), BONK, CLASH!, PERFECT!.
- **Effects**: dust, sparks, clash sparks, brick and thick-wall debris (4 frames each).
- **Charge bar**: 41 frames, one per 0.05 s of charge. See [art-direction.md](art-direction.md#charge-bar).

![Text pop-ups](art/preview/text-popups.png)

## 5. Planned: comic-style special animations

Not made yet. The idea is that at a few big moments the game briefly pops up a comic-book panel, like a manga cut-in, then goes straight back to play.

Moments we want to try:

- Both players reach the **same gold** at the same time.
- Two players **collide** head-on.
- A player gets **knocked into a pit** by the other.
- Two **BANGs clash**.

Later, if we add the "building collapses and the scene changes" idea, the transition between scenes is the natural place for a longer comic-panel cutscene.

Rules for these (*proposal*):

- Very short, so they do not break the flow of a match.
- Only for moments that are rare and clearly readable, so they stay special.
- They should happen at map spots designed to cause them (for example the barrel room or the pit edge).
