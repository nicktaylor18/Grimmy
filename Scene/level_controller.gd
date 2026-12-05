class_name LevelController
extends Node

signal level_completed
signal level_failed
signal soul_count_changed(collected: int, required: int)

enum LevelState {
	PLAYING,
	COMPLETED,
	FAILED
}

@export_category("Level Objectives")
@export var objective_text: String = "Recover the wayward souls"
@export_range(1, 100, 1) var required_souls: int = 1

@onready var objective_label: Label = %ObjectiveLabel
@onready var soul_count_label: Label = %SoulCountLabel
@onready var result_label: Label = %ResultLabel
@onready var restart_button: Button = %RestartButton
@onready var health_label: Label = %HealthLabel

var collected_souls: int = 0
var current_state: LevelState = LevelState.PLAYING


func _ready() -> void:

	objective_label.text = objective_text
	result_label.hide()
	restart_button.hide()

	restart_button.pressed.connect(restart_level)

	register_souls()
	update_hud()


func register_souls() -> void:

	var level_root := get_parent()
	var available_souls: int = 0

	for node in get_tree().get_nodes_in_group("wayward_souls"):

		var soul := node as WaywardSoul

		if soul == null:
			continue

		if not level_root.is_ancestor_of(soul):
			continue

		soul.captured.connect(_on_soul_captured)
		available_souls += 1

	if available_souls < required_souls:
		push_warning("Not enough souls to complete this level.")


func _on_soul_captured() -> void:

	if current_state != LevelState.PLAYING:
		return

	collected_souls += 1

	update_hud()

	soul_count_changed.emit(collected_souls, required_souls)

	if collected_souls >= required_souls:
		complete_level()


func update_hud() -> void:

	soul_count_label.text = "Souls: %d / %d" % [
		collected_souls,
		required_souls
	]


func complete_level() -> void:

	if current_state != LevelState.PLAYING:
		return

	current_state = LevelState.COMPLETED

	result_label.text = "Level Complete!"
	result_label.show()
	restart_button.show()

	level_completed.emit()

	get_tree().set_deferred("paused", true)


func fail_level() -> void:
	if current_state != LevelState.PLAYING:
		return

	current_state = LevelState.FAILED

	result_label.text = "Level failed!"
	result_label.show()
	restart_button.show()

	level_failed.emit()

	get_tree().set_deferred("paused", true)

func restart_level() -> void:

	get_tree().paused = false
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:

	if event.is_action_pressed("Restart"):
		get_viewport().set_input_as_handled()
		restart_level()


func _on_terry_health_changed(current_health: int, max_health: int) -> void:
	health_label.text = "Health: %d/%d" % [current_health, max_health]


func _on_terry_health_depleted() -> void:
	fail_level()
