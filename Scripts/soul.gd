class_name WaywardSoul
extends Area2D

signal captured

var is_captured: bool = false


func _enter_tree() -> void:
	add_to_group("wayward_souls")


func _on_body_entered(body: Node2D) -> void:

	if is_captured:
		return

	var terry := body as Terry

	if terry == null:
		return

	if not terry.controllable:
		return

	is_captured = true

	captured.emit()
	queue_free()
