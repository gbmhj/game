extends SceneTree
## Dev-only: renders the real main scene in a window and saves a viewport PNG.
## Run: godot --path . -s res://tests/capture.gd -- [output-name] [mode]
## Modes: title (default), select, custom, settings, gameplay, editor,
## editor_spikes, editor_help, pause, clear, level2..level6, spike_normal,
## spike_giant.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var name: String = str(args[0]) if args.size() > 0 else "title"
	var mode: String = str(args[1]) if args.size() > 1 else "title"
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	if mode == "select":
		game._title_screen.show_level_select()
		await process_frame
		await process_frame
	elif mode == "custom":
		game._title_screen.show_custom_page()
		await process_frame
		await process_frame
	elif mode == "settings":
		game._title_screen.show_settings_page()
		await process_frame
		await process_frame
	elif mode != "title":
		var indices: Dictionary = {
			"gameplay": 0, "editor": 0, "pause": 0, "clear": 0,
			"level2": 1, "level3": 2, "level4": 3, "level5": 4, "level6": 5,
			"editor_spikes": 0, "editor_help": 0, "spike_normal": 2, "spike_giant": 2,
		}
		game._load_level_index(int(indices.get(mode, 0)))
		await process_frame
		await process_frame
		if mode == "editor":
			game._toggle_edit_mode()
		elif mode == "editor_spikes":
			game._toggle_edit_mode()
			game._editor._toggle_page()
			game._editor._toggle_page()
		elif mode == "editor_help":
			game._toggle_edit_mode()
			game._editor.toggle_help()
		elif mode == "pause":
			game._open_pause_menu()
		elif mode == "clear":
			game._on_level_cleared()
		elif mode == "spike_giant":
			# Move O into the optional ceiling garden and keep the hit grace
			# active so capture can show both real EXPANDED hazards on screen.
			var level: LevelController = game._level
			level._hit_grace_time = 999.0
			level.player.global_position = Vector2(140.0, 400.0)
			level.player.velocity = Vector2.ZERO
			for _i in range(24):
				await physics_frame
		await process_frame
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path: String = "res://_build/screenshots/%s.png" % name
	var error: Error = image.save_png(ProjectSettings.globalize_path(path))
	print("CAPTURE %s size=%s error=%s" % [path, str(image.get_size()), str(error)])
	game._stop_audio()
	game.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	quit(0 if error == OK else 1)
