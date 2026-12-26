extends Node2D
class_name MovingWall
## M — a solid 40×40 piston block that patrols sideways. It starts centred on
## the M cell, sweeps half a tile further right, pauses, crosses to the left
## end, pauses, and repeats. Its body stops the player; a slightly larger area
## reports impacts from any side. The level clamps the patrol radius to the
## free lane so an edited layout can never make it enter terrain or the map
## border. The wall never pushes the player.

signal hazard_touched(body: Node2D, reason: String)
signal trap_triggered(kind: String)

@export_range(8.0, 40.0, 1.0) var range_distance: float = 40.0
@export_range(10.0, 120.0, 1.0) var speed: float = 80.0
@export_range(0.0, 0.6, 0.05) var end_pause: float = 0.25
@export_range(0.0, 2.0, 0.05) var initial_delay: float = 0.9
## W walls start parked and harmless until a WallSwitch (X) powers them.
## M walls keep the original autonomous patrol and are never switch-controlled.
@export var switch_controlled: bool = false
@export var powered: bool = true
@export var group_id: String = "A"

var player: CharacterBody2D = null
var active: bool = true
var elapsed: float = 0.0
var velocity_x: float = 0.0
var body: AnimatableBody2D
var hazard_area: Area2D
var sprite: Sprite2D


func setup(cell_origin: Vector2) -> void:
	# The block occupies the cell and rests with its bottom on the next row.
	position = cell_origin + Vector2(20.0, 20.0)


func set_player(value: CharacterBody2D) -> void:
	player = value


func set_patrol_clearance(clearance_left: float, clearance_right: float) -> void:
	# Keep the default (or exported) radius when the lane is open. If an edited
	# map puts a solid cell, trap block or map edge closer on either side, the
	# symmetric patrol tightens to the nearer bound: it will never overlap it.
	range_distance = clampf(
		minf(range_distance, minf(clearance_left, clearance_right)),
		0.0,
		40.0
	)


func _ready() -> void:
	body = AnimatableBody2D.new()
	body.name = "Block"
	body.collision_layer = 1
	body.collision_mask = 2
	body.sync_to_physics = true
	add_child(body)

	var shape := RectangleShape2D.new()
	shape.size = Vector2(40.0, 40.0)
	var collision_shape := CollisionShape2D.new()
	collision_shape.name = "BlockShape"
	collision_shape.shape = shape
	body.add_child(collision_shape)

	sprite = Sprite2D.new()
	sprite.name = "Tile"
	sprite.texture = load("res://assets/art/tiles/moving_wall.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.add_child(sprite)

	hazard_area = Area2D.new()
	hazard_area.name = "SideHazard"
	hazard_area.collision_layer = 0
	hazard_area.collision_mask = 2
	hazard_area.monitoring = true
	hazard_area.monitorable = false
	body.add_child(hazard_area)
	var hazard_shape := RectangleShape2D.new()
	# A little larger than the solid on all four sides: brushing the edge,
	# landing on top or being squeezed against the patrol path all count.
	hazard_shape.size = Vector2(46.0, 46.0)
	var hazard_collision := CollisionShape2D.new()
	hazard_collision.shape = hazard_shape
	hazard_area.add_child(hazard_collision)
	hazard_area.body_entered.connect(_on_hazard_body_entered)

	_apply_slide_position()


func _physics_process(delta: float) -> void:
	if not active or not powered:
		velocity_x = 0.0
		return
	elapsed += delta
	_apply_slide_position()


func _apply_slide_position() -> void:
	if body == null:
		return
	var old_x: float = body.position.x
	body.position.x = _wall_offset_at(elapsed)
	var physics_delta: float = get_physics_process_delta_time()
	if physics_delta > 0.0 and not is_equal_approx(old_x, body.position.x):
		velocity_x = (body.position.x - old_x) / physics_delta
	else:
		velocity_x = 0.0


func _wall_offset_at(time: float) -> float:
	# Startup: the wall stays exactly on its M cell before starting right.
	if range_distance <= 0.0:
		return 0.0
	var run_time: float = time - initial_delay
	var leg_time: float = range_distance / maxf(speed, 0.01)
	if run_time <= 0.0:
		return 0.0
	if run_time < leg_time:
		return speed * run_time
	# From the right endpoint the motion is periodic and symmetric:
	# +R -> pause -> -R -> pause -> +R -> ...
	var cycle: float = 4.0 * leg_time + 2.0 * end_pause
	var phase: float = fmod(run_time - leg_time, cycle)
	if phase < end_pause:
		return range_distance
	phase -= end_pause
	if phase < 2.0 * leg_time:
		return range_distance - speed * phase
	phase -= 2.0 * leg_time
	if phase < end_pause:
		return -range_distance
	phase -= end_pause
	return -range_distance + speed * phase


func _on_hazard_body_entered(body_entered: Node2D) -> void:
	if active and powered and body_entered == player:
		hazard_touched.emit(body_entered, "moving_wall")


func set_active(value: bool) -> void:
	active = value
	if not active:
		velocity_x = 0.0


func set_powered(value: bool) -> void:
	powered = value
	if not powered:
		velocity_x = 0.0


func reset() -> void:
	elapsed = 0.0
	velocity_x = 0.0
	powered = not switch_controlled
	_apply_slide_position()
	velocity_x = 0.0


func get_wall_x() -> float:
	return global_position.x + body.position.x


func get_wall_offset() -> float:
	return body.position.x if body != null else 0.0
