class_name Terry
extends CharacterBody2D

@export var max_health: int = 3
@export var walk_speed: int = 130
@export var run_speed: int = 260
@export var acceleration: float = 800.0
@export var deceleration: float = 1200.0

@export_category("Animation Settings")
@export var walk_squash: float = 0.04
@export var run_squash: float = 0.08
@export var bounces_per_cycle: float = 2.0

var current_health: int
var current_speed: int
var controllable: bool = true
var is_vacant: bool = false

@onready var anim: AnimatedSprite2D = %AnimatedSprite2D
@onready var sprite_pivot: Node2D = %SpritePivot

signal health_changed(current_health: int, max_health: int)
signal health_depleted

func _ready() -> void:
	current_health = max_health
	health_changed.emit(current_health,max_health)


func _physics_process(delta: float) -> void:
	if not controllable:
		velocity = Vector2.ZERO
		return
		
	var direction: Vector2 = Input.get_vector("Left","Right","Up","Down")
	var is_running: bool = Input.is_action_pressed("Run")
	current_speed = run_speed if is_running else walk_speed
	
	var target_velocity: Vector2 = direction * current_speed

	if direction != Vector2.ZERO:
		velocity = velocity.move_toward(target_velocity, acceleration * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, deceleration * delta)
	
	if not is_zero_approx(velocity.x):
		anim.flip_h = (velocity.x < 0)
	
	update_animation()
	update_squash_stretch()
	move_and_slide()

func update_animation():
	if is_vacant:
		anim.play("vacant")
	
	if not is_vacant:
		if velocity == Vector2(0,0):
			anim.play("idle")
		
		else:
			if current_speed == run_speed:
				anim.play("run_right")
			else:
				anim.play("walk_right")

func disable_control() -> void:
	sprite_pivot.scale = Vector2.ONE
	is_vacant = true
	controllable = false
	velocity = Vector2.ZERO
	update_animation()

func enable_control() -> void:
	is_vacant = false
	anim.play("idle")
	controllable = true

func take_damage(amt: int) -> void:
	if current_health == 0 or amt <= 0:
		return

	current_health = clampi(current_health - amt, 0, max_health)
	health_changed.emit(current_health,max_health)

	if current_health == 0:
		health_depleted.emit()

func update_squash_stretch() -> void:
	var strength: float
	
	match anim.animation:
		"walk_right":
			strength = walk_squash
		"run_right":
			strength = run_squash
		_:
			sprite_pivot.scale = Vector2.ONE
			
	var frame_count: int = anim.sprite_frames.get_frame_count(anim.animation)
	var progress: float = (anim.frame + anim.frame_progress) / frame_count
	var wave: float = sin(progress * TAU * bounces_per_cycle)
	var deformation: float = wave * strength
	
	sprite_pivot.scale = Vector2(1.0 + deformation, 1.0 - deformation)
	
