class_name PlayerController
extends Node

@export var current_character : CharacterBody2D
@export var terry : Terry
var possession_target: Villager
var active_possession_target: Villager
var possession_duration: float = 2.0
var possession_elapsed: float

var interaction_target: Area2D


func _ready() -> void:
	pass

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("Debug_damage"):
		terry.take_damage(1)
	
	if Input.is_action_just_pressed("Interact"):
		try_interaction()
		
	if Input.is_action_just_pressed("Possess"):
		if active_possession_target == null and possession_target != null:
			if possession_target.possession_state == Villager.PossessionState.UNPOSSESSED and possession_target.current_state != Villager.CurrentState.STUNNED:
				active_possession_target = possession_target
				possession_elapsed = 0.0
				active_possession_target.possessing()
				terry.disable_control()
		
		if active_possession_target != null and active_possession_target.possession_state == Villager.PossessionState.POSSESSED:
			active_possession_target.end_possession()
			terry.enable_control()
			current_character = terry
			active_possession_target = null
		
	if active_possession_target == null:
		return

	if active_possession_target.possession_state != Villager.PossessionState.POSSESSING:
		return

	if Input.is_action_just_released("Possess"):
		active_possession_target.stop_possessing()
		active_possession_target = null
		possession_elapsed = 0.0
		terry.enable_control()
		return


	if Input.is_action_pressed("Possess"):
		possession_elapsed += delta
		active_possession_target.current_possession_progress = clampf((possession_elapsed / possession_duration) * 100,0,100)
		active_possession_target.update_possession_progress()

		if possession_elapsed >= possession_duration:
			active_possession_target.become_possessed()
			current_character = active_possession_target
			print("Possessed")

func _on_villager_possessable(villager: Villager) -> void:
	possession_target = villager
	print(possession_target)

func _on_villager_unpossessable(villager: Villager) -> void:
	if possession_target == villager:
		possession_target = null
		print(possession_target)

func try_interaction() -> void:

	if not is_instance_valid(current_character):
		return

	if active_possession_target != null:
		if current_character != active_possession_target:
			return

	var detector := current_character.get_node_or_null("InteractionDetector") as InteractionDetector

	if detector == null:
		return

	detector.try_interact(current_character)
