class_name LobangItem
extends Node2D

## A power-up lying on the floor. A broken crate always drops one (user 12-08: "crates break and drop items").
## Walk over it to take it; it works right away (each player only has BANG and cancel, so there is no use key).
## Weak items have a grey ring, strong items a gold ring. No art: plain shapes and a short label.
## SHOES: walk faster for a while. MAGNET: pulls nearby loose gold to you for a while.
## FULL: your next BANG is a full BANG the moment you press it. SHIELD: blocks the next hit (for a while).

enum Kind { SHOES, MAGNET, FULL, SHIELD }

const WEAK: Array[int] = [Kind.SHOES, Kind.MAGNET]
const STRONG: Array[int] = [Kind.FULL, Kind.SHIELD]
const LABELS := {Kind.SHOES: "SPD", Kind.MAGNET: "MAG", Kind.FULL: "FULL", Kind.SHIELD: "SHLD"}
const REACH := 26.0

var kind: int = Kind.SHOES
## Pops up for this long before it can be taken.
var reveal_left := 0.35
## Disappears when this runs out (blinks for the last 3 s).
var life_left := 20.0


static func is_strong(item_kind: int) -> bool:
	return STRONG.has(item_kind)


func can_pick_up(player: LobangPlayer) -> bool:
	return reveal_left <= 0.0 and player.position.distance_to(position) <= player.body_radius + REACH * 0.5


func _draw() -> void:
	if life_left < 3.0 and fmod(life_left, 0.4) < 0.2:
		return
	var strong := is_strong(kind)
	var ring := Color("#ffcd53") if strong else Color("#b9c2cc")
	var grow := clampf(1.0 - reveal_left / 0.35, 0.3, 1.0)
	draw_circle(Vector2.ZERO, 13.0 * grow, Color("#101722"))
	draw_circle(Vector2.ZERO, 13.0 * grow, ring, false, 3.0 if strong else 2.0, true)
	if grow >= 1.0:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-16, 4), LABELS[kind], HORIZONTAL_ALIGNMENT_CENTER, 32, 9, ring)
