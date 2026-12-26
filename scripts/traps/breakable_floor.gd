extends StaticBody2D
class_name BreakableFloor
## B — a cracked floor tile.  Standing on it starts a short countdown; leaving
## before it gives way cancels the countdown.  A collapse only drops the player:
## it never deals damage by itself.  The tile rebuilds itself a few seconds
## later, ready to be tried again.

signal hazard_touched(body: Node2D, reason: String)
signal trap_triggered(kind: String)
signal breakable_cracked

enum State { INTACT, CRACKING, FALLING, GONE }

@export_range(0.35, 0.5, 0.01) var crack_delay: float = 0.42
@export var fall_speed_start: float = 70.0
@export var fall_acceleration: float = 1250.0
@export_range(0.25, 0.9, 0.01) var fall_hide_time: float = 0.62
@export_range(2.0, 3.0, 0.05) var recover_time: float = 2.4

var player: CharacterBody2D = null
var active: bool = true
var state: int = State.INTACT
var state_time: float = 0.0
var recover_left: float = 0.0
var fall_speed: float = 0.0
var base_position: Vector2
var sprite: Sprite2D
var collision_shape: CollisionShape2D
var intact_texture: Texture2D
var cracked_texture: Texture2D


func setup(cell_origin: Vector2) -> void:
	position = cell_origin
	base_position = cell_origin


func set_player(value: CharacterBody2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 1
	collision_mask = 2
	base_position = position

	intact_texture = load("res://assets/art/tiles/breakable_floor.png")
	cracked_texture = load("res://assets/art/tiles/breakable_floor_cracked.png")

	sprite = Sprite2D.new()
	sprite.name = "Tile"
	sprite.texture = intact_texture
	sprite.position = Vector2(20.0, 20.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	var shape := RectangleShape2D.new()
	shape.size = Vector2(40.0, 20.0)
	collision_shape = CollisionShape2D.new()
	collision_shape.name = "Footing"
	collision_shape.shape = shape
	collision_shape.position = Vector2(20.0, 10.0)
	add_child(collision_shape)


func _physics_process(delta: float) -> void:
	if not active:
		return
	match state:
		State.INTACT:
			if _player_standing_on_me():
				_start_cracking()
		State.CRACKING:
			state_time += delta
			# A tiny nervous tremble telegraphs the imminent collapse.
			sprite.position.x = 20.0 + sin(state_time * 115.0) * 1.2
			if not _player_standing_on_me():
				_cancel_crack()
			elif state_time >= crack_delay:
				_collapse()
		State.FALLING:
			state_time += delta
			recover_left -= delta
			fall_speed += fall_acceleration * delta
			position.y += fall_speed * delta
			modulate.a = clampf(1.0 - (state_time / fall_hide_time), 0.0, 1.0)
			if state_time >= fall_hide_time:
				state = State.GONE
				visible = false
			if recover_left <= 0.0:
				_restore()
		State.GONE:
			recover_left -= delta
			if recover_left <= 0.0:
				_restore()


func _player_standing_on_me() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if not player.is_on_floor():
		return false
	if absf(player.global_position.y - base_position.y) > 3.0:
		return false
	return absf(player.global_position.x - (base_position.x + 20.0)) <= 22.0


func _start_cracking() -> void:
	state = State.CRACKING
	state_time = 0.0
	sprite.texture = cracked_texture
	breakable_cracked.emit()
	trap_triggered.emit("breakable_floor")


func _cancel_crack() -> void:
	# Walking or jumping away before the countdown expires restores the tile.
	# The single state timer is cleared, so repeated visits cannot stack timers.
	state = State.INTACT
	state_time = 0.0
	if sprite != null:
		sprite.texture = intact_texture
		sprite.position = Vector2(20.0, 20.0)


func _collapse() -> void:
	# Losing support is the only consequence here.  A fall into spikes or out
	# of the world is handled by their own hazards, never by the tile itself.
	state = State.FALLING
	state_time = 0.0
	recover_left = recover_time
	fall_speed = fall_speed_start
	sprite.position.x = 20.0
	collision_shape.disabled = true


func _restore() -> void:
	state = State.INTACT
	state_time = 0.0
	recover_left = 0.0
	fall_speed = 0.0
	position = base_position
	visible = true
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	if sprite != null:
		sprite.texture = intact_texture
		sprite.position = Vector2(20.0, 20.0)
	if collision_shape != null:
		collision_shape.set_deferred("disabled", false)


func set_active(value: bool) -> void:
	active = value


func reset() -> void:
	_restore()
	# _restore() enables the footing with set_deferred(); repeating it here
	# synchronously would fail when a hit arrives during a physics callback.


func is_broken_or_cracking() -> bool:
	return state != State.INTACT


func get_recover_left() -> float:
	return recover_left
