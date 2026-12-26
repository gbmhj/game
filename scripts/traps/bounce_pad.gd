extends Area2D
class_name BouncePad
## T — a harmless reverse-spring pad.  Landing on it launches the player
## upward; it never deals damage and cannot be used to fly.

signal trap_triggered(kind: String)

@export var bounce_velocity: float = -610.0
@export_range(0.05, 0.5, 0.01) var cooldown: float = 0.20

var player: CharacterBody2D = null
var active: bool = true
var cooldown_left: float = 0.0
var sprite: Sprite2D
var _squash: Tween


func setup(cell_origin: Vector2) -> void:
	position = cell_origin + Vector2(20.0, 20.0)


func set_player(value: CharacterBody2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var rect := RectangleShape2D.new()
	rect.size = Vector2(40.0, 8.0)
	var shape := CollisionShape2D.new()
	shape.name = "PadTrigger"
	shape.shape = rect
	shape.position = Vector2(0.0, 15.0)
	add_child(shape)
	sprite = Sprite2D.new()
	sprite.name = "PadArt"
	sprite.texture = load("res://assets/art/tiles/bounce_pad.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 2
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if not active or player == null:
		return
	cooldown_left = maxf(0.0, cooldown_left - delta)
	if cooldown_left > 0.0:
		return
	var top_y: float = global_position.y + 20.0
	if absf(player.global_position.x - global_position.x) <= 20.0 \
			and absf(player.global_position.y - top_y) <= 8.0 \
			and player.velocity.y >= -10.0:
		cooldown_left = cooldown
		player.bounce(bounce_velocity)
		trap_triggered.emit("bounce_pad")
		if _squash != null and _squash.is_valid():
			_squash.kill()
		sprite.scale = Vector2(1.25, 0.68)
		_squash = create_tween()
		_squash.tween_property(sprite, "scale", Vector2.ONE, 0.16)


func set_active(value: bool) -> void:
	active = value
	set_deferred("monitoring", value)


func reset() -> void:
	cooldown_left = 0.0
	if _squash != null and _squash.is_valid():
		_squash.kill()
	if sprite != null:
		sprite.scale = Vector2.ONE
	set_deferred("monitoring", active)
