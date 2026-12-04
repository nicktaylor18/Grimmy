class_name SuspicionComponent
extends Node2D

signal suspicion_threshold_reached

@export_category("Suspicion Settings")
@export_range(0.1, 20.0, 0.1) var time_to_detect: float = 2.0
@export_range(0.1, 20.0, 0.1) var time_to_clear: float = 3.0

@onready var suspicion_bar: ProgressBar = $SuspicionBar

var current_suspicion: float = 0.0


func update_meter(delta: float, stimulus_active: bool) -> void:
	var previous_suspicion: float = current_suspicion

	if stimulus_active:
		var buildup_rate: float = 100.0 / time_to_detect
		current_suspicion += buildup_rate * delta
	else:
		var decay_rate: float = 100.0 / time_to_clear
		current_suspicion -= decay_rate * delta

	current_suspicion = clampf(current_suspicion, 0.0, 100.0)

	update_display()

	if previous_suspicion < 100.0 and current_suspicion >= 100.0:
		suspicion_threshold_reached.emit()


func update_display() -> void:
	suspicion_bar.value = current_suspicion

	if current_suspicion > 0.0:
		suspicion_bar.show()
	else:
		suspicion_bar.hide()


func reset() -> void:
	current_suspicion = 0.0
	update_display()
