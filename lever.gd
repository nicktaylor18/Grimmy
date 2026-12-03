extends Node2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interaction_component: InteractionComponent = $InteractionComponent

var is_activated: bool = false

signal activated


func _ready() -> void:

	interaction_component.eligibility_check = can_use_lever
	interaction_component.interacted.connect(_on_interacted)


func can_use_lever(_actor: CharacterBody2D) -> bool:
	return not is_activated

func activate_lever() -> void:

	is_activated = true
	sprite.play("on")
	activated.emit()


func _on_interacted(_actor: CharacterBody2D) -> void:

	activate_lever()
