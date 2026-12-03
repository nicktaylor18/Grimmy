class_name InteractionDetector
extends Area2D


func get_interaction_target(actor: CharacterBody2D) -> InteractionComponent:

	var nearest_target: InteractionComponent = null
	var nearest_distance: float = INF

	for area in get_overlapping_areas():

		var candidate : InteractionComponent = area as InteractionComponent

		if candidate == null:
			continue

		if not candidate.can_interact(actor):
			continue

		var distance: float = global_position.distance_squared_to(candidate.global_position)

		if distance < nearest_distance:
			nearest_distance = distance
			nearest_target = candidate

	return nearest_target


func try_interact(actor: CharacterBody2D) -> bool:

	var target := get_interaction_target(actor)

	if target == null:
		return false

	return target.interact(actor)
