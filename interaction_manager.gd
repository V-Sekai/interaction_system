extends Node

const lassodb_class := preload("./lassodb.gd")
const canvas_plane_class := preload("res://addons/canvas_plane/canvas_plane.gd")
const canvas_3d_anchor := preload("res://addons/canvas_plane/canvas_3d_anchor.gd")

var lasso_db: lassodb_class
var canvas_planes: Array[canvas_plane_class]

func _init():
	lasso_db = lassodb_class.new()

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	get_viewport().set_meta(&"interaction_manager", self)

func _enter_tree() -> void:
	get_viewport().set_meta(&"interaction_manager", self)


func register_node_3d(node: Node3D):
	var lasso_point := lassodb_class.PointOfInterest.new()
	lasso_point.register_point(lasso_db, node)


func register_canvas(cp: canvas_plane_class):
	if cp.has_meta(&"canvas_registered"):
		return
	cp.set_meta(&"canvas_registered", true)
	var root_control: Control = cp.control_root
	var form_element: Control = root_control.find_next_valid_focus()
	var already_added_items := {}
	var canvas_anchors := root_control.find_children("*", "Node3D", false, false)
	print(canvas_anchors)
	for anchor in canvas_anchors:
		if anchor is canvas_3d_anchor:
			var canvas_item := anchor.get_node_or_null(anchor.canvas_item_node_path)
			anchor.canvas_item_node_path = NodePath("../" + str(cp.get_path_to(canvas_item)))
			anchor.reparent(cp)
	while form_element != null:
		print("New form element: " + str(form_element))
		already_added_items[form_element] = true
		# Get 3D position say way canvas 3d anchor works.
		var form_3d_anchor := canvas_3d_anchor.new()
		form_3d_anchor.canvas_item_node_path = NodePath("../" + str(cp.get_path_to(form_element)))
		cp.add_child(form_3d_anchor)
		# Add to LassoDB
		register_node_3d(form_3d_anchor)
		# Jump to next element
		var form_element_new: Control = form_element.find_next_valid_focus()
		if already_added_items.has(form_element_new):
			# Godot restarts at the beginning once we have found all focusable nodes.
			break
		form_element = form_element_new
	# TODO: Figure out how to maintain the list of form elements as they change.
	# TODO: figure out how to improve data structure
	# TODO: it might be nice to know if you are over a canvas and show a different mouse cursor or pointer.

var mouse_global_pos: Vector2

var last_coord: Vector2
var last_canvas_item: CanvasItem
var focused_control: Control

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func handle_pointer_moved(pointer_3d_transform: Transform3D, near_clip: float, ray_origin: Vector3, ray_normal: Vector3) -> void:
	var dropPlane := pointer_3d_transform * Plane(Vector3(0, 0, -1), near_clip)
	var position3Dv: Variant = dropPlane.intersects_ray(ray_origin, ray_normal)
	if typeof(position3Dv) != TYPE_VECTOR3:
		print("Fail raycast")
		return
	var position3D := position3Dv as Vector3
	handle_pointer_moved_3d(position3D, ray_normal)

func handle_pointer_moved_3d(position3D: Vector3, ray_normal: Vector3) -> void:
	#print(camera.project_ray_origin(position2D))
	(get_child(0) as Node3D).global_position = position3D
	var top_two = lasso_db.calc_top_two_snapping_power(
		Transform3D(Basis.looking_at(ray_normal), position3D),
		null, 0.01, 0.01, false, 0.5)
	var main_3d_anchor: canvas_3d_anchor = null
	if top_two[0] != null:
		main_3d_anchor = top_two[0].origin as canvas_3d_anchor
		(get_child(0) as Node3D).global_position = top_two[2] # position of first match
	if main_3d_anchor != null:
		var sc: canvas_plane_class = main_3d_anchor.spatial_canvas
		var ci: CanvasItem = main_3d_anchor.canvas_item
		var viewport: Viewport
		if ci != null:
			viewport = ci.get_viewport()
		if ci != null and viewport != null:
			#var center = ci.get_global_transform().origin
			var center_3d := (top_two[2] as Vector3) * sc.global_transform / (sc.canvas_scale * 0.5)
			var center := Vector2(center_3d.x, center_3d.y) + Vector2(sc.canvas_size.x, 1.0 - sc.canvas_size.y) * Vector2(sc.canvas_anchor_x, sc.canvas_anchor_y)
			# FIXME: This is off by 40 pixels if I multiply by 2....... math is probably completely wrong. why off by almost a factor of 2???
			# Test by going to the edge of the canvas on the offscreen button. should be exactly 0 (edge of canvas) but isn't...
			center = Vector2(center.x, 1 - center.y)
			center = center.round()

			'''

			print(center_3d)
			var center := Vector2(center_3d.x, center_3d.y) - Vector2(sc.canvas_size.x, 1.0 - sc.canvas_size.y) * Vector2(sc.canvas_anchor_x, sc.canvas_anchor_y)
			# center /= sc.canvas_scale
			# FIXME: This is off by 40 pixels if I multiply by 2....... math is probably completely wrong. why off by almost a factor of 2???
			# Test by going to the edge of the canvas on the offscreen button. should be exactly 0 (edge of canvas) but isn't...
			# center = Vector2(center.x, 1 - center.y)
			print(center)
			'''
			#center += Vector2(-12,-38)

			var event := InputEventMouseMotion.new()
			event.global_position = center
			event.position = center
			#print(center)
			event.set_relative(Vector2(0,0))  # should this be scaled/warped?
			event.set_button_mask(0)
			event.set_pressure(1.0)

			if viewport:
				viewport.push_input(event, true)
			if false: # ci != last_canvas_item:
				var last_control := last_canvas_item as Control
				if last_control != null:
					#last_control.mouse_exited.emit()
					last_control.notify_thread_safe(Control.NOTIFICATION_MOUSE_EXIT)
				var new_control := ci as Control
				if new_control != null:
					#new_control.mouse_entered.emit()
					new_control.notify_thread_safe(Control.NOTIFICATION_MOUSE_ENTER)
					
			last_canvas_item = ci
			last_coord = center
	else:
		var last_control := last_canvas_item as Control
		if last_control != null:
			last_control.notify_thread_safe(Control.NOTIFICATION_MOUSE_EXIT)
			#last_control.mouse_exited.emit()
			last_canvas_item = null
		

var event_index: int = get_instance_id()


func handle_mouse_motion(global_pos: Vector2):
	mouse_global_pos = global_pos
	#var position2D: Vector2 = get_viewport().get_mouse_position()
	var position2D: Vector2 = mouse_global_pos
	var camera: Camera3D = get_viewport().get_camera_3d()
	var ray_origin: Vector3 = camera.project_ray_origin(position2D)
	var ray_normal: Vector3 = camera.project_ray_normal(position2D)

	handle_pointer_moved(camera.global_transform, camera.near, ray_origin, ray_normal)


# FIXME: We need to allow multiple mouse cursors, which Godot's input system is not designed for.
# So we should ask the caller to pass in the coordinate for each event
# And delegate our own MOUSE_ENTERED and MOUSE_EXITED signals for each control.

# For example, a user should be able to select a different slider with each hand.
func handle_mouse_button(mb: InputEventMouseButton):
	var center = last_coord # last_canvas_item.get_global_transform().origin
	var ev := InputEventMouseButton.new()
	ev.global_position = center
	ev.position = center
	#ev.set_relative(Vector2(0,0))  # should this be scaled/warped?
	ev.double_click = mb.double_click
	ev.factor = mb.factor
	ev.pressed = mb.pressed
	ev.canceled = mb.canceled
	ev.button_index = mb.button_index # MouseButton.MOUSE_BUTTON_LEFT
	ev.button_mask = mb.button_mask  # MouseButtonMask.MOUSE_BUTTON_MASK_LEFT #
	var new_button := last_canvas_item as BaseButton

	var new_control := last_canvas_item as Control
	#if new_control != null:
	#	var viewport := new_control.get_viewport()
	#	if viewport:
	#		viewport.push_input(ev, true)
	if new_control != null:
		if false: ####focused_control != new_control:
			if focused_control != null:
				focused_control.notify_thread_safe(Control.NOTIFICATION_FOCUS_EXIT)
				#focused_control.focus_exited.emit()
			# new_control.notify_thread_safe(Control.NOTIFICATION_FOCUS_ENTER)
			new_control.grab_focus()
			new_control.grab_click_focus()
			#new_control.focus_entered.emit()
			focused_control = new_control
		var viewport = last_canvas_item.get_viewport()
		if viewport:
			# This doesn't seem to work...
			viewport.push_input(ev, true)
			#var ev2 := InputEventAction.new()
			#ev2.action = &"ui_accept"
			#ev2.pressed = mb.pressed
			#ev2.event_index = event_index
			#viewport.push_input(ev2)
		#ev.set_global_position(center)
		#ev.set_relative(Vector2(0,0))  # should this be scaled/warped?
		#ev.double_click = mb.double_click
		#ev.factor = mb.factor
		#ev.canceled = mb.canceled
		#ev.button_index = mb.button_index
		#ev.set_button_mask(mb.button_mask)

		#var new_button := last_canvas_item as BaseButton
		#if new_button != null:
			#new_button.button_pressed = ev.pressed
			#new_button.set_pressed_no_signal(ev.pressed)
			#new_button.pressed.emit()
			#new_button.shortcut_input
			#if ev.pressed:
				#print(InputMap.action_get_events(&"ui_accept"))
				#viewport.push_input(InputMap.action_get_events(&"ui_accept")[0])
	elif focused_control != null:
		focused_control.notify_thread_safe(Control.NOTIFICATION_FOCUS_EXIT)
		focused_control = null
		#focused_control.focus_exited.emit()
