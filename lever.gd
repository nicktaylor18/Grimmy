extends Area2D

@onready var sprite : AnimatedSprite2D = %AnimatedSprite2D
var is_activated : bool = false
signal activated

func _ready() -> void:
	pass


func _process(delta: float) -> void:
	pass

func activate_lever() -> void:
	is_activated = true
	sprite.play("on")
	emit_signal("activated")


func _on_player_controller_try_interaction() -> void:
	activate_lever()
