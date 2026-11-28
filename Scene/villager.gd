extends CharacterBody2D

@onready var anim : AnimatedSprite2D = %AnimatedSprite2D
@onready var movement_timer : Timer = %MovementTimer
@export var walk_speed : int = 120
@export var run_speed : int = 230
@export var acceleration: float = 800.0
@export var deceleration: float = 1200.0
@export var patrol_route : Array[Marker2D]
@export var arrival_dist : float = 10.0
var arrived : bool

var has_waypoints: bool
var current_waypoint : Marker2D
var current_waypoint_index : int = 0
var current_speed : int

func _ready() -> void:
	if patrol_route.is_empty():
		has_waypoints = false
		print("No Patrol Route Found")
		return
	
	has_waypoints = true
	current_waypoint = patrol_route.get(current_waypoint_index)
	print(current_waypoint_index)
	
func _physics_process(delta: float) -> void:
	var is_running: bool = false
	var destination : Vector2
	var direction : Vector2
	current_speed = run_speed if is_running else walk_speed
	
	if has_waypoints and arrived != true:
		destination = current_waypoint.global_position
		direction =  (destination - global_position).normalized()
		var dist_to_destination : Vector2 = (destination - global_position)
		if abs(dist_to_destination.x) <= arrival_dist and abs(dist_to_destination.y) <=arrival_dist:
			direction = Vector2(0,0)
			arrived = true
			movement_timer.start()
			await movement_timer.timeout
			update_current_waypoint()
			arrived = false
		
	var target_velocity: Vector2 = direction * current_speed
	
	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)
	
	if not is_zero_approx(velocity.x):
		anim.flip_h = (velocity.x > 0)
		
	update_animation()
	move_and_slide()
	

func update_animation():
	if velocity == Vector2(0,0):
		anim.play("idle")
	else:
		anim.play("walk")

func update_current_waypoint() -> void:
	var next_waypoint_index: int = (current_waypoint_index + 1)%patrol_route.size()
	current_waypoint_index = next_waypoint_index
	print(current_waypoint_index)
	current_waypoint = patrol_route.get(current_waypoint_index)
	print(current_waypoint)
	
