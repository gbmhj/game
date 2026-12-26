extends Area2D
class_name WallSwitch
## X — a floor switch that powers every W wall in its group once.  It is a
## sensor, not a solid: walking into it or landing on it presses it.  Reset
## (hit, R, switching level) returns it to the unpressed state with the walls.

signal switch_pressed(group_id: String)

@export var switch_offset: Vector2 = Vector2.ZERO
@export var trigger_group: String = "A"
@export_range(8.0, 24.0, 1.0) var trigger_half_width: float = 16.0
@export_range(8.0, 24.0, 1.0) var trigger_height: float = 26.0
@export var reset_rearm_time: float = 0.12

var player: CharacterBody2D = null
var active: bool = true
var pressed: bool = false
var sprite: Sprite2D
var _rearm_left: float = 0.0


func setup(cell_origin: Vector2) -> void:
	position = cell_origin + Vector2(20.0, 20.0) + switch_offset


func set_player(value: CharacterBody2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var rect := RectangleShape2D.new()
	rect.size = Vector2(trigger_half_width * 2.0, trigger_height)
	var shape := CollisionShape2D.new()
	shape.name = "SwitchSensor"
	shape.shape = rect
	shape.position = Vector2(0.0, 6.0)
	add_child(shape)
	sprite = Sprite2D.new()
	sprite.name = "SwitchArt"
	sprite.texture = load("res://assets/art/tiles/wall_switch_off.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 2
	add_child(sprite)


func _physics_process(delta: float) -> void:
	_rearm_left = maxf(0.0, _rearm_left - delta)
	if not active or pressed or player == null or not monitoring:
		return
	# A respawn teleports the player away inside a physics callback.  Ignore
	# the just-expired overlap list for a couple of ticks so that same-tick
	# stale results cannot re-press a switch that reset() just cleared.
	if _rearm_left > 0.0:
		return
	for body in get_overlapping_bodies():
		if body == player:
			pressed = true
			if sprite != null:
				sprite.texture = load("res://assets/art/tiles/wall_switch_on.png")
			switch_pressed.emit(trigger_group)
			break


func set_active(value: bool) -> void:
	active = value
	set_deferred("monitoring", value)


func reset() -> void:
	pressed = false
	_rearm_left = reset_rearm_time
	if sprite != null:
		sprite.texture = load("res://assets/art/tiles/wall_switch_off.png")
	set_deferred("monitoring", active)
