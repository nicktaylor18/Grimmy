class_name Villager
extends CharacterBody2D

@onready var anim : AnimatedSprite2D = %AnimatedSprite2D
@onready var movement_timer : Timer = %MovementTimer
@onready var stun_timer : Timer = %StunTimer
@onready var possession_progress : ProgressBar = %PossessionProgress
@onready var vision: VisionComponent = $VisionComponent
@onready var fear_indicator: Label = $FearIndicator
@onready var suspicion: SuspicionComponent = $SuspicionComponent
@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D

@export var wait_time: float = 1.0
@export var stun_time: float = 1.0
@export var walk_speed : int = 120
@export var run_speed : int = 230
@export var acceleration: float = 800.0
@export var deceleration: float = 1200.0
@export var patrol_route : Array[Marker2D]
@export var arrival_dist : float = 10.0

@export_category("Fear Settings")
@export var refuge_point: Marker2D
@export var flee_speed: int = 230

enum CurrentState {
	PATROLLING,
	WAITING,
	STUNNED,
	FLEEING,
	AT_REFUGE,
	SUSPICIOUS
}

var current_state : CurrentState = CurrentState.WAITING
var previous_state: CurrentState = CurrentState.WAITING

enum PossessionState {
	UNPOSSESSED,
	POSSESSING,
	POSSESSED
}

var possession_state : PossessionState = PossessionState.UNPOSSESSED

var in_possession_range : bool = false

signal possessable(villager: Villager)
signal unpossessable(villager: Villager)
signal terry_reported(reported_position: Vector2)

var observed_terry: Terry
var last_known_position: Vector2
var has_last_known_position: bool = false

var current_possession_progress : float

var current_waypoint : Marker2D
var current_waypoint_index : int = 0
var current_speed : int

var navigation_destination: Vector2 = Vector2.ZERO
var navigation_target_assigned: bool = false

var terry_in_sight: bool = false

func _ready() -> void:
	possession_progress.visible = false
	movement_timer.wait_time = wait_time
	stun_timer.wait_time = stun_time
	if patrol_route.is_empty():
		push_warning("No patrol route found")
		return
	
	current_state = CurrentState.PATROLLING
	current_waypoint = patrol_route.get(current_waypoint_index)
	
	
func _physics_process(delta: float) -> void:
	
	update_last_known_position()
	
	var direction: Vector2 = Vector2.ZERO
	current_speed = walk_speed

	if possession_state == PossessionState.UNPOSSESSED:
		direction = get_autonomous_direction()
	else:
		navigation_target_assigned = false

	if possession_state == PossessionState.POSSESSED:
		var is_running: bool = Input.is_action_pressed("Run")

		if is_running:
			current_speed = run_speed

		direction = Input.get_vector("Left", "Right", "Up", "Down")

	var target_velocity: Vector2 = direction * current_speed

	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)

	if not is_zero_approx(velocity.x):
		anim.flip_h = (velocity.x > 0)

	update_animation()
	move_and_slide()
	update_vision()
	update_movement_timer()
	update_suspicion(delta)
	update_fear_indicator()


func get_navigation_direction(destination: Vector2) -> Vector2:
	var navigation_map: RID = navigation_agent.get_navigation_map()

	if NavigationServer2D.map_get_iteration_id(navigation_map) == 0:
		return Vector2.ZERO

	if not navigation_target_assigned or navigation_destination != destination:
		navigation_destination = destination
		navigation_agent.target_position = destination
		navigation_target_assigned = true

	if navigation_agent.is_navigation_finished():
		return Vector2.ZERO

	var next_position: Vector2 = navigation_agent.get_next_path_position()
	var direction: Vector2 = (next_position - global_position).normalized()

	return direction


func get_autonomous_direction() -> Vector2:
	if current_state == CurrentState.PATROLLING:
		return get_patrol_direction()

	if current_state == CurrentState.FLEEING:
		current_speed = flee_speed
		return get_flee_direction()

	navigation_target_assigned = false

	return Vector2.ZERO


func get_patrol_direction() -> Vector2:
	if not is_instance_valid(current_waypoint):
		return Vector2.ZERO

	var destination: Vector2 = current_waypoint.global_position
	var distance_to_destination: float = global_position.distance_to(destination)

	if distance_to_destination <= arrival_dist:
		current_state = CurrentState.WAITING
		navigation_target_assigned = false
		velocity = Vector2.ZERO
		movement_timer.start()
		return Vector2.ZERO

	return get_navigation_direction(destination)


func get_flee_direction() -> Vector2:
	if not is_instance_valid(refuge_point):
		return Vector2.ZERO

	var destination: Vector2 = refuge_point.global_position
	var distance_to_destination: float = global_position.distance_to(destination)

	if distance_to_destination <= arrival_dist:
		current_state = CurrentState.AT_REFUGE
		navigation_target_assigned = false
		velocity = Vector2.ZERO

		if has_last_known_position:
			terry_reported.emit(last_known_position)
		
		stun_timer.start()
		return Vector2.ZERO

	return get_navigation_direction(destination)


func update_animation():
	if possession_state == PossessionState.POSSESSED:
			if velocity == Vector2(0,0):
				anim.play("possessed_idle")
			else:
				anim.play("possessed_walk")
	
	if possession_state != PossessionState.POSSESSED:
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
		
func _on_possession_area_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		in_possession_range = false
		emit_signal("unpossessable", self)

func possessing() -> void:
	possession_state = PossessionState.POSSESSING
	anim.modulate = Color(1.0, 0.531, 0.986, 1.0)
	possession_progress.value = 0
	possession_progress.visible = true
	velocity = Vector2.ZERO
	update_animation()

func become_possessed() -> void:
	possession_state = PossessionState.POSSESSED
	anim.modulate = Color(0.923, 0.699, 0.909, 1.0)
	possession_progress.visible = false

func stop_possessing() -> void:
	possession_state = PossessionState.UNPOSSESSED
	anim.modulate = Color(1.0, 1.0, 1.0, 1.0)
	possession_progress.visible = false
	possession_progress.value = 0

func end_possession() -> void:
	possession_state = PossessionState.UNPOSSESSED
	anim.modulate = Color(1.0, 1.0, 1.0, 1.0)
	current_state = CurrentState.STUNNED
	velocity = Vector2.ZERO
	stun_timer.start()

func end_stun() -> void:
	if patrol_route.is_empty():
		current_state = CurrentState.WAITING
	else:
		current_state = CurrentState.PATROLLING
		current_waypoint = patrol_route.get(current_waypoint_index)
	print("current state: " + str(current_state))

func _on_stun_timer_timeout() -> void:
	end_stun()

func update_possession_progress() -> void:
	possession_progress.value = current_possession_progress

func update_vision() -> void:
	vision.suppressed = possession_state != PossessionState.UNPOSSESSED or current_state == CurrentState.STUNNED

	if current_state == CurrentState.SUSPICIOUS:
		return

	var movement_velocity: Vector2 = get_real_velocity()

	if movement_velocity.length() > 1.0:
		vision.global_rotation = movement_velocity.angle()
	elif anim.flip_h:
		vision.global_rotation_degrees = 0.0
	else:
		vision.global_rotation_degrees = 180.0


func _on_target_spotted(target: PhysicsBody2D) -> void:
	if target is Terry:
		observed_terry = target as Terry
		terry_in_sight = true
		last_known_position = observed_terry.global_position
		has_last_known_position = true
		start_suspicion()


func _on_target_lost(target: PhysicsBody2D) -> void:
	if target is Terry:
		observed_terry = null
		terry_in_sight = false
		end_suspicion()


func start_suspicion() -> void:
	if possession_state != PossessionState.UNPOSSESSED:
		return

	if current_state != CurrentState.PATROLLING and current_state != CurrentState.WAITING:
		return

	previous_state = current_state
	current_state = CurrentState.SUSPICIOUS


func end_suspicion() -> void:
	if current_state != CurrentState.SUSPICIOUS:
		return

	current_state = previous_state


func start_fleeing() -> void:
	if possession_state != PossessionState.UNPOSSESSED:
		return

	if current_state == CurrentState.STUNNED:
		return

	if current_state == CurrentState.FLEEING:
		return

	if current_state == CurrentState.AT_REFUGE:
		return

	if not is_instance_valid(refuge_point):
		push_warning("No refuge point assigned to " + name)
		return

	movement_timer.stop()
	current_state = CurrentState.FLEEING


func update_suspicion(delta: float) -> void:
	if possession_state != PossessionState.UNPOSSESSED:
		suspicion.reset()
		return

	if current_state == CurrentState.STUNNED:
		suspicion.reset()
		return

	if current_state == CurrentState.FLEEING:
		suspicion.reset()
		return

	if current_state == CurrentState.AT_REFUGE:
		suspicion.reset()
		return

	suspicion.update_meter(delta, terry_in_sight)


func update_fear_indicator() -> void:
	if possession_state != PossessionState.UNPOSSESSED:
		fear_indicator.hide()
		return

	if current_state == CurrentState.FLEEING:
		fear_indicator.show()
		return

	if current_state == CurrentState.AT_REFUGE:
		fear_indicator.show()
		return

	fear_indicator.hide()


func update_movement_timer() -> void:
	if possession_state != PossessionState.UNPOSSESSED:
		movement_timer.paused = true
		return

	movement_timer.paused = current_state == CurrentState.SUSPICIOUS


func update_last_known_position() -> void:
	if possession_state != PossessionState.UNPOSSESSED:
		return

	if current_state == CurrentState.STUNNED:
		return

	if not terry_in_sight or not is_instance_valid(observed_terry):
		return

	if not vision.can_see(observed_terry):
		return

	last_known_position = observed_terry.global_position
	has_last_known_position = true
