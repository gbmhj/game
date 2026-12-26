extends SceneTree
## One-off project setup helper. Adds the keyboard actions without hand-editing
## Godot's serialized InputEvent objects. Run with:
##   godot --headless --path . --script res://tools/setup_input.gd


func _initialize() -> void:
	var actions: Dictionary = {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE, KEY_W, KEY_UP],
	}
	for action in actions:
		var events: Array = []
		for keycode in actions[action]:
			var event := InputEventKey.new()
			# -1 is the "any device" wildcard.  Godot 4.8's constructor default
			# is 16, which would reject ordinary keyboard events (device 0).
			event.device = -1
			if keycode == KEY_LEFT or keycode == KEY_RIGHT or keycode == KEY_UP:
				event.keycode = keycode
			else:
				event.physical_keycode = keycode
			events.append(event)
		ProjectSettings.set_setting("input/%s" % action, {
			"deadzone": 0.5,
			"events": events,
		})
	var err: Error = ProjectSettings.save()
	print("jump input actions saved: ", error_string(err))
	quit()
