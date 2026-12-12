extends Node
## Art version entry point: the normal game (main.tscn), with the art skin (art/art_skin.gd) painted over it
## and the pixel menus and HUD (art/art_ui.gd) in place of the graybox screens.
## The graybox is untouched: open main.tscn instead to play it without art.

const ArtUI := preload("res://art/art_ui.gd")


func _ready() -> void:
	var game: Node2D = load("res://main.tscn").instantiate()
	add_child(game)
	if game.online.server:
		return
	var skin := LobangArtSkin.new()
	skin.name = "ArtSkin"
	game.get_node("World").add_child(skin)
	skin.setup(game)
	var ui := ArtUI.new()
	ui.name = "ArtUI"
	add_child(ui)
	ui.setup(game)
	# The opening film plays when the game itself is opened, not when a test or a tool loads this scene.
	if get_tree().current_scene == self:
		ui.play_intro(true)
