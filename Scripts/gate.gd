extends StaticBody2D

@onready var sprite: AnimatedSprite2D = %AnimatedSprite2D
@onready var collision_shape : CollisionShape2D = %CollisionShape2D

var is_open : bool


func _ready() -> void:
	is_open = false
	sprite.play("closed")


func open_gate() -> void:
	is_open = true
	collision_shape.disabled = true


func _on_lever_activated() -> void:
	open_gate()
	sprite.play("open")
