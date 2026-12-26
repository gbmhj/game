extends Area2D
class_name InvisibleBrick
## ? — an always-solid ghost brick.  It is completely invisible until the
## player first touches it; then it flashes into view and stays visible until
## the level is reloaded or Oopi respawns.

signal solid_requested(kind: String)
signal trap_triggered(kind: String)

@export_range(0.05, 0.5, 0.01) var reveal_time: float = 0.18

var player: Node2D = null
var active: bool = true
var triggered: bool = false
var reveal_left: float = 0.0
var ghost_sprite: Sprite2D
var solid_body: StaticBody2D
var solid_shape: CollisionShape2D


func setup(cell_origin: Vector2) -> void:
	# Area centre is the centre of the 40x40 cell.
	position = cell_origin + Vector2(20.0, 20.0)


func set_player(value: Node2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false

	# Four pixels larger than the solid on every side.  That way a player
	# stopped exactly on the brick's surface still produces an overlap from
	# above, below OR the side, and the disguise springs on every first touch.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(48.0, 48.0)
	var detection_shape := CollisionShape2D.new()
	detection_shape.name = "BaitShape"
	detection_shape.shape = shape
	add_child(detection_shape)

	ghost_sprite = Sprite2D.new()
	ghost_sprite.name = "Ghost"
	ghost_sprite.texture = load("res://assets/art/tiles/brick_detective_ghost.png")
	ghost_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost_sprite.visible = false
	ghost_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	ghost_sprite.z_index = 2
	add_child(ghost_sprite)

	# The brick is real from level load, not only after its first hit.
	solid_body = StaticBody2D.new()
	solid_body.name = "GhostSolid"
	solid_body.collision_layer = 1
	solid_body.collision_mask = 2
	add_child(solid_body)
	var solid_rect := RectangleShape2D.new()
	solid_rect.size = Vector2(40.0, 40.0)
	solid_shape = CollisionShape2D.new()
	solid_shape.name = "BrickShape"
	solid_shape.shape = solid_rect
	solid_shape.disabled = false
	solid_body.add_child(solid_shape)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not active or not triggered or reveal_left <= 0.0:
		return
	reveal_left = maxf(0.0, reveal_left - delta)
	var u: float = clampf(1.0 - reveal_left / reveal_time, 0.0, 1.0)
	ghost_sprite.modulate = Color(1.0, 1.0, 1.0, 0.95 * u)
	ghost_sprite.scale = Vector2.ONE * lerpf(0.78, 1.0, u)


func _on_body_entered(body: Node2D) -> void:
	if not active or triggered or body != player:
		return
	triggered = true
	reveal_left = reveal_time
	ghost_sprite.visible = true
	ghost_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	ghost_sprite.scale = Vector2.ONE * 0.78
	# The solid shape was never disabled.  Do not touch its `disabled`
	# property here: body_entered runs while the physics server flushes queries.
	trap_triggered.emit("invisible_brick")
	solid_requested.emit("invisible_brick")
	set_deferred("monitoring", false)


func set_active(value: bool) -> void:
	active = value
	if not active:
		set_deferred("monitoring", false)
	elif not triggered:
		set_deferred("monitoring", true)


func reset() -> void:
	triggered = false
	reveal_left = 0.0
	if ghost_sprite != null:
		ghost_sprite.visible = false
		ghost_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		ghost_sprite.scale = Vector2.ONE
	# The solid shape is never disabled; resetting only rearms its reveal area.
	set_deferred("monitoring", true)
