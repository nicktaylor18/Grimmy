extends Node

@export var current_character : CharacterBody2D
@export var terry : Terry
var possession_target: Villager

func _ready() -> void:
	pass

func _process(delta: float) -> void:
	if Input.is_action_pressed("Possess"):
		if possession_target != null:
			terry.disable_control()
			possession_target.movement_enabled = false
	
	if Input.is_action_just_released("Possess"):
		if possession_target != null:
			terry.enable_control()
			possession_target.movement_enabled = true

func _on_villager_possessable(villager: Villager) -> void:
	possession_target = villager
	print(possession_target)

func _on_villager_unpossessable(villager: Villager) -> void:
	if possession_target == villager:
		possession_target = null
		print(possession_target)
