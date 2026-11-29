class_name Villager
extends CharacterBody2D

@onready var anim : AnimatedSprite2D = %AnimatedSprite2D
@onready var movement_timer : Timer = %MovementTimer

@export var wait_time: float = 1.0
@export var walk_speed : int = 120
@export var run_speed : int = 230
@export var acceleration: float = 800.0
@export var deceleration: float = 1200.0
@export var patrol_route : Array[Marker2D]
@export var arrival_dist : float = 10.0

enum CurrentState {PATROLLING,WAITING}
var current_state : CurrentState = CurrentState.WAITING

enum PossessionState {UNPOSSESSED,POSSESSING,POSSESSED}
var possession_state : PossessionState = PossessionState.UNPOSSESSED

var in_possession_range : bool = false

signal possessable(villager: Villager)
signal unpossessable(villager: Villager)

var has_waypoints: bool
var current_waypoint : Marker2D
var current_waypoint_index : int = 0
var current_speed : int
var movement_enabled : bool = true

func _ready() -> void:
	movement_timer.wait_time = wait_time
	if patrol_route.is_empty():
		print("No Patrol Route Found")
		return
	
	current_state = CurrentState.PATROLLING
	current_waypoint = patrol_route.get(current_waypoint_index)
	print(current_waypoint_index)
	
func _physics_process(delta: float) -> void:
	var is_running: bool = false
	var destination : Vector2
	var direction : Vector2
	current_speed = run_speed if is_running else walk_speed
	
	if movement_enabled == true and possession_state == PossessionState.UNPOSSESSED:
		if current_state == CurrentState.PATROLLING:
			destination = current_waypoint.global_position
			direction =  (destination - global_position).normalized()
			var dist_to_destination : Vector2 = (destination - global_position)
			
			if abs(dist_to_destination.x) <= arrival_dist and abs(dist_to_destination.y) <=arrival_dist:
				direction = Vector2(0,0)
				current_state = CurrentState.WAITING
				movement_timer.start()
			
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
	current_waypoint = patrol_route.get(current_waypoint_index)
	current_state = CurrentState.PATROLLING
	
func _on_movement_timer_timeout() -> void:
	if current_state == CurrentState.WAITING:
		update_current_waypoint()

func _on_possession_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		in_possession_range = true
		emit_signal("possessable", self)
		print(in_possession_range)
		
func _on_possession_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		in_possession_range = false
		emit_signal("unpossessable", self)
		print(in_possession_range)
