class_name InteractionComponent
extends Area2D

signal interacted(actor: CharacterBody2D)

enum ActorType {
	TERRY = 1,
	VILLAGER = 2
}

@export_category("Interaction Settings")
@export_flags("Terry:1", "Villager:2")
var eligible_actors: int = 3

var eligibility_check: Callable


func is_actor_eligible(actor: CharacterBody2D) -> bool:

	if actor is Terry:
		return (eligible_actors & ActorType.TERRY) != 0

	if actor is Villager:
		return (eligible_actors & ActorType.VILLAGER) != 0

	return false


func can_interact(actor: CharacterBody2D) -> bool:

	if not is_actor_eligible(actor):
		return false

	if eligibility_check.is_valid():
		return eligibility_check.call(actor)

	return true


func interact(actor: CharacterBody2D) -> bool:

	if not can_interact(actor):
		return false

	interacted.emit(actor)
	return true
