class_name PlayerCamera
extends Camera2D

@export var player_controller: PlayerController


func _ready() -> void:
	follow_current_character()
	reset_smoothing()


func _physics_process(_delta: float) -> void:
	follow_current_character()


func follow_current_character() -> void:
	if not is_instance_valid(player_controller):
		return

	var target: CharacterBody2D = player_controller.current_character

	if not is_instance_valid(target):
		return

	global_position = target.global_position
