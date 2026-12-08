extends SceneTree

## Bot vs bot, many matches, no window. One JSON line per match.
## godot --headless --fixed-fps 60 --path <project> --script res://bot/sim.gd -- matches=50 p1=agile p2=heavy s1=AUTO s2=AUTO map=1 seed=1 out=/tmp/x.jsonl
## --fixed-fps 60 runs the game as fast as the computer allows while every frame still counts as 1/60 s.

const KINDS := {"agile": LobangCharacters.Kind.AGILE, "balanced": LobangCharacters.Kind.BALANCED, "heavy": LobangCharacters.Kind.HEAVY}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {"matches": "10", "p1": "balanced", "p2": "balanced", "s1": "AUTO", "s2": "AUTO", "map": "0", "seed": "1", "out": "", "timeout": "240"}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.blast_sound.volume_db = -80.0
	var level := int(args.map)
	main.arena.level_path = LobangLevels.LIST[clampi(level, 0, LobangLevels.LIST.size() - 1)]
	main.arena.build()
	main._on_level_built()
	main.picks[0] = KINDS[args.p1]
	main.picks[1] = KINDS[args.p2]
	main.bots.assign([true, true])
	LobangBot.side_styles = [args.s1, args.s2]
	LobangBot.show_paths = false
	var stats := LobangBotStats.new().setup(main)
	root.add_child(stats)
	var out: FileAccess = null
	if args.out != "":
		out = FileAccess.open(args.out, FileAccess.WRITE)
	var timeout := float(args.timeout)
	for k in range(int(args.matches)):
		seed(int(args.seed) * 100003 + k)
		LobangBot.seed_base = int(args.seed) * 100003 + k
		main.start_match()
		stats.reset()
		while main.playing and stats.time < timeout:
			await physics_frame
		if main.playing:
			main.playing = false
		stats._finish()
		var line: Dictionary = stats.summary()
		line["match"] = k
		line["map"] = level
		line["kinds"] = [args.p1, args.p2]
		line["styles"] = [main._brains[0].resolved_style(), main._brains[1].resolved_style()]
		var text := JSON.stringify(line)
		if out != null:
			out.store_line(text)
			out.flush()
		print("match %d: winner %d  %d-%d  %.1fs" % [k, line.winner, line.scores[0], line.scores[1], line.time])
		await physics_frame
	quit()
