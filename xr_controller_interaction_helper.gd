extends Node

const interaction_manager_class := preload("./interaction_manager.gd")

var interaction_manager: interaction_manager_class

var trackers: Dictionary

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	interaction_manager = get_viewport().get_meta(&"interaction_manager")

	for tracker_key in XRServer.get_trackers(XRServer.TRACKER_CONTROLLER).keys():
		_tracker_added(tracker_key as StringName, 0)
	XRServer.tracker_added.connect(_tracker_added)
	XRServer.tracker_removed.connect(_tracker_removed)


func _tracker_added(tracker_name: StringName, type: int):
	var tracker: XRControllerTracker = XRServer.get_tracker(tracker_name) as XRControllerTracker
	if tracker.type != XRServer.TRACKER_CONTROLLER:
		return
	tracker.button_pressed.connect(_tracker_button.bind(tracker_name, true))
	tracker.button_released.connect(_tracker_button.bind(tracker_name, false))
	tracker.pose_changed.connect(_tracker_pose.bind(tracker_name))
	# TODO: figure out scrolling

func _tracker_removed(tracker_name: StringName, type: int):
	var tracker: XRControllerTracker = XRServer.get_tracker(tracker_name) as XRControllerTracker
	if tracker.type != XRServer.TRACKER_CONTROLLER:
		return
	tracker.button_pressed.disconnect(_tracker_button.bind(tracker_name, true))
	tracker.button_released.disconnect(_tracker_button.bind(tracker_name, false))
	tracker.pose_changed.disconnect(_tracker_pose.bind(tracker_name))

func _tracker_button(button_name: StringName, tracker_name: StringName, pressed: bool):
	var mb := InputEventMouseButton.new()
	mb.global_position = Vector2(0,0)
	mb.position = Vector2(0,0)
	mb.canceled = false
	mb.button_index = 1
	mb.button_mask = 1 << mb.button_index
	mb.pressed = pressed
	mb.factor = 1.0 if pressed else 0.0
	mb.double_click = false # FIXME: Calculate by time? Or maybe use a specific binding for double click
	# SteamVR has a double click detection threshold I think
	interaction_manager.handle_mouse_button(mb)

func _tracker_pose(pose: XRPose, tracker_name: StringName):
	var xform := pose.transform
	interaction_manager.handle_pointer_moved_3d(xform.origin, xform.basis * Vector3(0, 0, -1))
