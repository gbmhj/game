extends Area2D
class_name DropPress
## Y — a ceiling press.  It telegraphs, slams down, holds briefly and returns.
## Only the slamming/extended press hurts; the warning and the shaft are safe.

signal hazard_touched(body: Node2D, reason: String)
signal trap_triggered(kind: String)

enum State { IDLE, WARNING, SLAMMING, EXTENDED, RETURNING, COOLDOWN }

@export var drop_distance: float = 80.0
@export_range(0.05, 0.8, 0.01) var warning_time: float = 0.26
@export_range(0.03, 0.4, 0.01) var slam_time: float = 0.12
@export_range(0.05, 0.6, 0.01) var hold_time: float = 0.18
@export_range(0.1, 0.8, 0.01) var return_time: float = 0.46
@export_range(0.1, 1.5, 0.01) var idle_cooldown: float = 0.55
@export_range(10.0, 180.0, 1.0) var horizontal_reach: float = 23.0

var player: CharacterBody2D = null
var state: int = State.IDLE
var state_time: float = 0.0
var active: bool = true
var home_y: float = 0.0
var sprite: Sprite2D


func setup(cell_origin: Vector2) -> void:
	position = cell_origin + Vector2(20.0, 20.0)
	home_y = cell_origin.y + 20.0 + drop_distance


func set_player(value: CharacterBody2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36.0, 34.0)
	var shape := CollisionShape2D.new()
	shape.name = "PressHazard"
	shape.shape = rect
	add_child(shape)
	sprite = Sprite2D.new()
	sprite.name = "PressArt"
	sprite.texture = load("res://assets/art/tiles/drop_press.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 4
	add_child(sprite)


func _player_below() -> bool:
	if player == null:
		return false
	return absf(player.global_position.x - global_position.x) <= horizontal_reach \
		and player.global_position.y > global_position.y \
		and player.global_position.y < home_y + 42.0


func _physics_process(delta: float) -> void:
	if not active or player == null:
		return
	state_time += delta
	match state:
		State.IDLE:
			sprite.modulate = Color.WHITE
			if _player_below():
				_enter(State.WARNING)
		State.WARNING:
			sprite.modulate = Color(1.0, 0.76 + 0.2 * sin(state_time * 48.0), 0.62)
			sprite.position.x = sin(state_time * 72.0) * 1.5
			if state_time >= warning_time:
				_enter(State.SLAMMING)
		State.SLAMMING:
			sprite.position.x = 0.0
			sprite.modulate = Color(1.0, 0.86, 0.74)
			var t: float = clampf(state_time / slam_time, 0.0, 1.0)
			position.y = lerpf(home_y - drop_distance, home_y, t * t)
			_check_damage()
			if t >= 1.0:
				_enter(State.EXTENDED)
		State.EXTENDED:
			position.y = home_y
			_check_damage()
			if state_time >= hold_time:
				_enter(State.RETURNING)
		State.RETURNING:
			var t: float = clampf(state_time / return_time, 0.0, 1.0)
			position.y = lerpf(home_y, home_y - drop_distance, t)
			if t >= 1.0:
				_enter(State.COOLDOWN)
		State.COOLDOWN:
			position.y = home_y - drop_distance
			sprite.modulate = Color.WHITE
			if state_time >= idle_cooldown:
				_enter(State.IDLE)


func _check_damage() -> void:
	if not active or not monitoring:
		return
	for body in get_overlapping_bodies():
		if body == player and body is CharacterBody2D:
			hazard_touched.emit(body, "drop_press")
			break


func _enter(next_state: int) -> void:
	state = next_state
	state_time = 0.0
	if next_state == State.WARNING:
		trap_triggered.emit("drop_press")


func set_active(value: bool) -> void:
	active = value
	set_deferred("monitoring", value)


func reset() -> void:
	state = State.IDLE
	state_time = 0.0
	position.y = home_y - drop_distance
	if sprite != null:
		sprite.position = Vector2.ZERO
		sprite.modulate = Color.WHITE
	set_deferred("monitoring", active)
