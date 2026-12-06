class_name Priest
extends CharacterBody2D

@onready var anim: AnimatedSprite2D = %AnimatedSprite2D
@onready var movement_timer: Timer = %MovementTimer
@onready var stun_timer: Timer = %StunTimer
@onready var vision: VisionComponent = $VisionComponent
@onready var suspicion: SuspicionComponent = $SuspicionComponent
@onready var navigation_agent: NavigationAgent2D = $NavigationAgent2D
@onready var fear_indicator: Label = $FearIndicator

@onready var attack_timer: Timer = $AttackTimer
@onready var attack_cooldown_timer: Timer = $AttackCooldownTimer
@onready var search_timer: Timer = $SearchTimer

@export_category("Movement Settings")
@export var walk_speed: int = 120
@export var run_speed: int = 230
@export var acceleration: float = 800.0
@export var deceleration: float = 1200.0
@export var arrival_dist: float = 10.0
@export var repath_interval: float = 0.2

@export_category("Patrol Settings")
@export var patrol_route: Array[Marker2D]
@export var wait_time: float = 1.0

@export_category("Stun Settings")
@export var stun_time: float = 1.0

@export_category("Attack Settings")
@export var projectile_scene: PackedScene
@export var attack_range: float = 100.0
@export var attack_damage: int = 1
@export var attack_windup: float = 0.8
@export var attack_cooldown: float = 1.5

@export_category("Investigation Settings")
@export var search_time: float = 3.0

enum CurrentState {
	IDLE,
	PATROLLING,
	WAITING,
	STUNNED,
	SUSPICIOUS,
	PURSUING,
	INVESTIGATING,
	ATTACKING,
	RETURNING
}

var current_state: CurrentState = CurrentState.IDLE
var previous_state: CurrentState = CurrentState.IDLE

var current_waypoint: Marker2D
var current_waypoint_index: int = 0

var current_speed: int
var home_position: Vector2

var navigation_destination: Vector2 = Vector2.ZERO
var navigation_target_assigned: bool = false
var repath_remaining: float = 0.0

var terry_in_sight: bool = false
var observed_terry: Terry
var last_known_position: Vector2
var attack_direction: Vector2 = Vector2.ZERO


func _ready() -> void:
	home_position = global_position

	movement_timer.wait_time = wait_time
	stun_timer.wait_time = stun_time
	attack_timer.wait_time = attack_windup
	attack_cooldown_timer.wait_time = attack_cooldown
	search_timer.wait_time = search_time

	fear_indicator.hide()

	resume_normal_routine()


func _physics_process(delta: float) -> void:
	
	repath_remaining = maxf(0.0, repath_remaining - delta)

	update_last_known_position()

	current_speed = walk_speed

	var direction: Vector2 = get_autonomous_direction()
	var target_velocity: Vector2 = direction * current_speed

	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)

	if not is_zero_approx(velocity.x):
		anim.flip_h = velocity.x > 0

	update_animation()
	move_and_slide()

	update_vision(delta)
	update_movement_timer()
	update_suspicion(delta)
	update_fear_indicator()


# MOVEMENT AND NAVIGATION

func get_autonomous_direction() -> Vector2:
	match current_state:
		CurrentState.PATROLLING:
			return get_patrol_direction()

		CurrentState.PURSUING:
			current_speed = run_speed
			return get_pursuit_direction()

		CurrentState.INVESTIGATING:
			return get_investigation_direction()

		CurrentState.RETURNING:
			return get_return_direction()

	navigation_target_assigned = false
	return Vector2.ZERO


func is_navigation_ready() -> bool:
	var navigation_map: RID = navigation_agent.get_navigation_map()

	return NavigationServer2D.map_get_iteration_id(navigation_map) > 0


func get_navigation_direction(destination: Vector2, moving_target: bool = false) -> Vector2:
	if not is_navigation_ready():
		return Vector2.ZERO

	var should_repath: bool = not navigation_target_assigned

	if navigation_destination != destination:
		if not moving_target or repath_remaining <= 0.0:
			should_repath = true

	if should_repath:
		navigation_destination = destination
		navigation_agent.target_position = destination
		navigation_target_assigned = true
		repath_remaining = repath_interval

	if navigation_agent.is_navigation_finished():
		return Vector2.ZERO

	var next_position: Vector2 = navigation_agent.get_next_path_position()

	return (next_position - global_position).normalized()


func has_finished_travel(destination: Vector2) -> bool:
	if global_position.distance_to(destination) <= arrival_dist:
		return true

	if not is_navigation_ready() or not navigation_target_assigned:
		return false

	return navigation_agent.is_navigation_finished()


func update_animation() -> void:
	if velocity == Vector2.ZERO:
		anim.play("idle")
	else:
		anim.play("walk")


# NORMAL ROUTINE

func resume_normal_routine() -> void:
	navigation_target_assigned = false
	suspicion.reset()

	if patrol_route.is_empty():
		current_state = CurrentState.IDLE
		return

	current_waypoint = patrol_route.get(current_waypoint_index)
	current_state = CurrentState.PATROLLING


func get_patrol_direction() -> Vector2:
	if not is_instance_valid(current_waypoint):
		return Vector2.ZERO

	var destination: Vector2 = current_waypoint.global_position

	if global_position.distance_to(destination) <= arrival_dist:
		current_state = CurrentState.WAITING
		navigation_target_assigned = false
		velocity = Vector2.ZERO
		movement_timer.start()
		return Vector2.ZERO

	return get_navigation_direction(destination)


func update_current_waypoint() -> void:
	if patrol_route.is_empty():
		current_state = CurrentState.IDLE
		return

	current_waypoint_index = (current_waypoint_index + 1) % patrol_route.size()
	current_waypoint = patrol_route.get(current_waypoint_index)
	current_state = CurrentState.PATROLLING


func _on_movement_timer_timeout() -> void:
	if current_state == CurrentState.WAITING:
		update_current_waypoint()


func update_movement_timer() -> void:
	movement_timer.paused = current_state == CurrentState.SUSPICIOUS


# VISION AND TARGET TRACKING

func has_visible_terry() -> bool:
	return terry_in_sight and is_instance_valid(observed_terry)


func update_last_known_position() -> void:
	if not has_visible_terry():
		return

	if not vision.can_see(observed_terry):
		return

	last_known_position = observed_terry.global_position


func update_vision(delta: float) -> void:
	vision.suppressed = current_state == CurrentState.STUNNED

	if current_state == CurrentState.STUNNED:
		return

	if current_state == CurrentState.SUSPICIOUS:
		return

	if current_state == CurrentState.ATTACKING:
		vision.global_rotation = attack_direction.angle()
		update_facing_from_vision()
		return

	if current_state == CurrentState.PURSUING:
		if has_visible_terry():
			face_position(last_known_position)
			return

	if current_state == CurrentState.INVESTIGATING:
		if not search_timer.is_stopped():
			vision.global_rotation += TAU / search_time * delta
			update_facing_from_vision()
			return

	var movement_velocity: Vector2 = get_real_velocity()

	if movement_velocity.length() > 1.0:
		vision.global_rotation = movement_velocity.angle()
	elif anim.flip_h:
		vision.global_rotation_degrees = 0.0
	else:
		vision.global_rotation_degrees = 180.0


func face_position(destination: Vector2) -> void:
	var direction: Vector2 = destination - vision.global_position

	if direction.is_zero_approx():
		return

	vision.global_rotation = direction.angle()
	update_facing_from_vision()


func update_facing_from_vision() -> void:
	var forward: Vector2 = vision.global_transform.x.normalized()

	if absf(forward.x) > 0.1:
		anim.flip_h = forward.x > 0


func _on_target_spotted(target: PhysicsBody2D) -> void:
	if not target is Terry:
		return

	if current_state == CurrentState.STUNNED:
		return

	observed_terry = target as Terry
	terry_in_sight = true
	last_known_position = observed_terry.global_position

	if current_state == CurrentState.INVESTIGATING or current_state == CurrentState.RETURNING:
		start_pursuit()
		return

	start_suspicion()


func _on_target_lost(target: PhysicsBody2D) -> void:
	if not target is Terry:
		return

	terry_in_sight = false
	observed_terry = null

	if current_state == CurrentState.ATTACKING:
		return

	if current_state == CurrentState.PURSUING:
		start_investigation(last_known_position)
		return

	end_suspicion()

func start_suspicion() -> void:
	if current_state != CurrentState.IDLE and current_state != CurrentState.PATROLLING and current_state != CurrentState.WAITING:
		return

	previous_state = current_state
	current_state = CurrentState.SUSPICIOUS


func end_suspicion() -> void:
	if current_state != CurrentState.SUSPICIOUS:
		return

	current_state = previous_state


func update_suspicion(delta: float) -> void:
	match current_state:
		CurrentState.IDLE, CurrentState.PATROLLING, CurrentState.WAITING, CurrentState.SUSPICIOUS:
			suspicion.update_meter(delta, has_visible_terry())


# PURSUIT

func start_pursuit() -> void:
	if current_state == CurrentState.STUNNED:
		return

	if not has_visible_terry():
		return

	movement_timer.stop()
	movement_timer.paused = false
	search_timer.stop()

	current_state = CurrentState.PURSUING
	navigation_target_assigned = false

	suspicion.reset()


func get_pursuit_direction() -> Vector2:
	if not has_visible_terry():
		start_investigation(last_known_position)
		return Vector2.ZERO

	if can_attack_target():
		velocity = Vector2.ZERO
		navigation_target_assigned = false

		if attack_cooldown_timer.is_stopped():
			start_attack()

		return Vector2.ZERO

	return get_navigation_direction(last_known_position, true)


# SPIRITUAL ATTACK

func can_attack_target() -> bool:
	if not has_visible_terry():
		return false

	if global_position.distance_to(observed_terry.global_position) > attack_range:
		return false

	return vision.can_see(observed_terry)


func start_attack() -> void:
	if not has_visible_terry():
		return

	attack_direction = (observed_terry.global_position - vision.global_position).normalized()

	current_state = CurrentState.ATTACKING
	velocity = Vector2.ZERO
	navigation_target_assigned = false

	attack_timer.start()

func _on_attack_timer_timeout() -> void:
	if current_state != CurrentState.ATTACKING:
		return

	fire_projectile()
	attack_cooldown_timer.start()

	current_state = CurrentState.PURSUING

	if not has_visible_terry():
		start_investigation(last_known_position)

func start_investigation(destination: Vector2) -> void:
	if current_state == CurrentState.STUNNED:
		return

	if current_state == CurrentState.ATTACKING and not attack_timer.is_stopped():
		attack_cooldown_timer.start()

	attack_timer.stop()
	search_timer.stop()

	movement_timer.stop()
	movement_timer.paused = false

	suspicion.reset()

	last_known_position = destination
	current_state = CurrentState.INVESTIGATING
	navigation_target_assigned = false


func get_investigation_direction() -> Vector2:
	if not search_timer.is_stopped():
		return Vector2.ZERO

	var direction: Vector2 = get_navigation_direction(last_known_position)

	if has_finished_travel(last_known_position):
		velocity = Vector2.ZERO
		search_timer.start()
		return Vector2.ZERO

	return direction


func _on_search_timer_timeout() -> void:
	if current_state != CurrentState.INVESTIGATING:
		return

	current_state = CurrentState.RETURNING
	navigation_target_assigned = false


func get_return_direction() -> Vector2:
	var direction: Vector2 = get_navigation_direction(home_position)

	if has_finished_travel(home_position):
		velocity = Vector2.ZERO
		resume_normal_routine()
		return Vector2.ZERO

	return direction


# VILLAGER REPORTING

func receive_report(reported_position: Vector2) -> void:
	match current_state:
		CurrentState.STUNNED, CurrentState.PURSUING, CurrentState.ATTACKING, CurrentState.INVESTIGATING:
			return

	if has_visible_terry():
		start_pursuit()
		return

	start_investigation(reported_position)


# STUN

func start_stun() -> void:
	current_state = CurrentState.STUNNED
	velocity = Vector2.ZERO
	navigation_target_assigned = false

	movement_timer.stop()
	movement_timer.paused = false

	attack_timer.stop()
	attack_cooldown_timer.stop()
	search_timer.stop()

	terry_in_sight = false
	observed_terry = null

	vision.suppressed = true
	suspicion.reset()

	stun_timer.start()


func end_stun() -> void:
	if current_state != CurrentState.STUNNED:
		return

	resume_normal_routine()


func _on_stun_timer_timeout() -> void:
	end_stun()


# VISUAL FEEDBACK

func update_fear_indicator() -> void:
	match current_state:
		CurrentState.ATTACKING:
			fear_indicator.text = "BE GONE!"
			fear_indicator.show()

		CurrentState.PURSUING, CurrentState.INVESTIGATING:
			fear_indicator.text = "!"
			fear_indicator.show()

		_:
			fear_indicator.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("Debug_stun"):
		start_stun()

func fire_projectile() -> void:
	if projectile_scene == null:
		push_warning("No projectile scene assigned")
		return

	var projectile: SpiritualProjectile = projectile_scene.instantiate() as SpiritualProjectile

	get_tree().current_scene.find_child("World").add_child(projectile)

	projectile.global_position = vision.global_position
	projectile.launch(attack_direction, attack_damage)
