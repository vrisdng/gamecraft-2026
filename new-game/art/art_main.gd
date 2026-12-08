extends Node
## Art version entry point: the normal game (main.tscn), with the art skin (art/art_skin.gd) painted over it.
## The graybox is untouched: open main.tscn instead to play it without art.


func _ready() -> void:
	var game: Node2D = load("res://main.tscn").instantiate()
	add_child(game)
	if game.online.server:
		return
	var skin := LobangArtSkin.new()
	skin.name = "ArtSkin"
	game.get_node("World").add_child(skin)
	skin.setup(game)
