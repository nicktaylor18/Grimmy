class_name SpiritualProjectile
extends CharacterBody2D

@export var speed: float = 300.0
@export var lifetime: float = 1.2

var damage: int = 1
var direction: Vector2 = Vector2.ZERO


func launch(launch_direction: Vector2, attack_damage: int) -> void:
	direction = launch_direction.normalized()
	damage = attack_damage
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	rotate(0.1)
	lifetime -= delta

	if lifetime <= 0.0:
		queue_free()
		return

	var collision: KinematicCollision2D = move_and_collide(direction * speed * delta)

	if collision == null:
		return

	var target: Object = collision.get_collider()

	if target is Terry:
		target.take_damage(damage)

	queue_free()
