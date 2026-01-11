extends Node

const interaction_manager_class := preload("./interaction_manager.gd")

var interaction_manager: interaction_manager_class

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	interaction_manager = get_viewport().get_meta(&"interaction_manager")


func _input(event: InputEvent):
	var me := event as InputEventMouseMotion
	if me != null:
		interaction_manager.handle_mouse_motion(me.global_position)
	var mb := event as InputEventMouseButton
	if mb != null:
		interaction_manager.handle_mouse_button(mb)
