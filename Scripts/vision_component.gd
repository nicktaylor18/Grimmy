class_name VisionComponent
extends Area2D

signal target_spotted(target: PhysicsBody2D)
signal target_lost(target: PhysicsBody2D)

@export_category("Vision Settings")
@export var enabled: bool = true
@export_range(10.0, 1000.0, 1.0) var vision_distance: float = 150.0
@export_range(1.0, 180.0, 1.0) var field_of_view: float = 100.0

@export_category("Line of Sight")
@export_flags_2d_physics var obstruction_mask: int = 1

@export_category("Debug")
@export var show_debug_vision: bool = true

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var observer := get_parent() as CollisionObject2D

var visible_targets: Array[PhysicsBody2D] = []
var suppressed: bool = false


func _ready() -> void:

	var circle := CircleShape2D.new()
	circle.radius = vision_distance

	collision_shape.shape = circle

func can_see(target: PhysicsBody2D) -> bool:

	var offset := target.global_position - global_position

	if offset.length_squared() > vision_distance * vision_distance:
		return false

	if offset.is_zero_approx():
		return true

	var direction := offset.normalized()
	var forward := global_transform.x.normalized()

	var minimum_dot := cos(deg_to_rad(field_of_view / 2.0))

	if forward.dot(direction) < minimum_dot:
		return false

	return has_line_of_sight(target)

func has_line_of_sight(target: PhysicsBody2D) -> bool:

	var excluded: Array[RID] = [target.get_rid()]

	if is_instance_valid(observer):
		excluded.append(observer.get_rid())

	var query := PhysicsRayQueryParameters2D.create(
		global_position,
		target.global_position,
		obstruction_mask,
		excluded
	)

	query.collide_with_bodies = true
	query.collide_with_areas = false

	var space_state := get_world_2d().direct_space_state
	var result := space_state.intersect_ray(query)

	return result.is_empty()

func _physics_process(_delta: float) -> void:

	var currently_visible: Array[PhysicsBody2D] = []

	if enabled and not suppressed:

		for body in get_overlapping_bodies():

			var target := body as PhysicsBody2D

			if target == null or target == observer:
				continue

			if can_see(target):
				currently_visible.append(target)

	for target in currently_visible:

		if not visible_targets.has(target):
			target_spotted.emit(target)

	for target in visible_targets:

		if not is_instance_valid(target):
			continue

		if not currently_visible.has(target):
			target_lost.emit(target)

	visible_targets = currently_visible

	queue_redraw()

func _draw() -> void:

	if not show_debug_vision:
		return

	if not enabled or suppressed:
		return

	var half_angle := deg_to_rad(field_of_view / 2.0)

	var color := Color(1.0, 0.85, 0.2, 0.15)

	if not visible_targets.is_empty():
		color = Color(1.0, 0.2, 0.2, 0.25)

	var points := PackedVector2Array()
	points.append(Vector2.ZERO)

	for i in range(33):

		var angle := lerpf(
			-half_angle,
			half_angle,
			float(i) / 32.0
		)

		var point := Vector2.from_angle(angle) * vision_distance
		points.append(point)

	draw_colored_polygon(points, color)

	draw_arc(
		Vector2.ZERO,
		vision_distance,
		-half_angle,
		half_angle,
		32,
		Color(color.r, color.g, color.b, 0.8),
		2.0
	)
