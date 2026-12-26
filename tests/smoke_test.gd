extends SceneTree
## Headless integration smoke test. Run:
##   godot --headless --path . --script res://tests/smoke_test.gd


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	var game := scene.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	await physics_frame
	var level: LevelController = game.get_node("Level")
	var player: OopiPlayer = level.player
	print("SMOKE title=", level.current_title, " grid=", level.grid.size(), "x", str(level.grid[0]).length())
	print("SMOKE player=", player != null, " pos=", player.position if player else Vector2.ZERO)
	print("SMOKE player_shape=", player.get_node_or_null("Collision") if player else null)
	print("SMOKE hud=", game.get_node("HUD").clear_visible, " warnings=", level.last_warnings.size())
	quit(0)
