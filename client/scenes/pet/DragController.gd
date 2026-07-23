extends Control

## Handles pointer drag input for the pet shell.
## Moves the native window while dragging and persists the final position when the drag ends.

signal pet_left_clicked
signal pet_left_triple_clicked
signal pet_right_clicked
signal pet_right_double_clicked
signal drag_started
signal drag_moved
signal drag_finished

const CLICK_DRAG_THRESHOLD := 8.0
const RIGHT_CLICK_SINGLE_DELAY_SECONDS := 0.24
const CLICK_THROUGH_TRIPLE_CLICK_WINDOW_SECONDS := 0.7

var _pointer_pressed := false
var _dragging := false
var _pressed_button := -1
var _right_double_click_active := false
var _input_locked := false
var _recent_left_click_times: Array[float] = []
var _drag_start_mouse_position := Vector2i.ZERO
var _drag_start_window_position := Vector2i.ZERO

@onready var desktop_window_controller = get_parent().get_node("DesktopWindowController")
@onready var pet_body = get_parent().get_node("PetBody")
@onready var _right_click_timer: Timer = Timer.new()


func _ready() -> void:
	_right_click_timer.one_shot = true
	_right_click_timer.wait_time = RIGHT_CLICK_SINGLE_DELAY_SECONDS
	_right_click_timer.timeout.connect(_emit_pending_right_click)
	add_child(_right_click_timer)


func _gui_input(event: InputEvent) -> void:
	if _input_locked:
		_cancel_pending_right_click()
		_reset_pointer_tracking()
		_right_double_click_active = false
		accept_event()
		return

	if _pointer_pressed and _pressed_button == MOUSE_BUTTON_LEFT:
		_handle_left_pointer_exclusive_input(event)
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _is_pet_interaction_position(event.position):
			_cancel_pending_right_click()
			_recent_left_click_times.clear()
			_reset_pointer_tracking()
			return
		if event.pressed:
			_cancel_pending_right_click()
			_begin_pointer_tracking(MOUSE_BUTTON_LEFT)
		else:
			_end_pointer_tracking(MOUSE_BUTTON_LEFT)
		accept_event()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not _is_pet_interaction_position(event.position):
			_cancel_pending_right_click()
			_reset_pointer_tracking()
			return
		if event.double_click:
			_cancel_pending_right_click()
			_reset_pointer_tracking()
			if not _right_double_click_active:
				pet_right_double_clicked.emit()
			_right_double_click_active = event.pressed
			if not event.pressed:
				_right_double_click_active = false
			accept_event()
			return
		if not event.pressed and _right_double_click_active:
			_right_double_click_active = false
			accept_event()
			return
		if event.pressed:
			_right_double_click_active = false
			_begin_pointer_tracking(MOUSE_BUTTON_RIGHT)
		else:
			_end_pointer_tracking(MOUSE_BUTTON_RIGHT)
		accept_event()
		return

	if event is InputEventMouseMotion and _pointer_pressed and _pressed_button == MOUSE_BUTTON_LEFT:
		_update_drag()
		if _dragging:
			accept_event()


func _handle_left_pointer_exclusive_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_end_pointer_tracking(MOUSE_BUTTON_LEFT)
		accept_event()
		return

	if event is InputEventMouseMotion:
		_update_drag()
		accept_event()
		return

	accept_event()


func _begin_pointer_tracking(button_index: int) -> void:
	var window := get_window()
	if window == null:
		return

	_pointer_pressed = true
	_pressed_button = button_index
	_dragging = false
	_drag_start_mouse_position = DisplayServer.mouse_get_position()
	_drag_start_window_position = window.position


func _is_pet_interaction_position(local_position: Vector2) -> bool:
	if pet_body == null:
		return true
	if not pet_body.has_method("is_interaction_point_opaque"):
		return true
	return bool(pet_body.call("is_interaction_point_opaque", local_position))


func _update_drag() -> void:
	if not _pointer_pressed:
		return

	var window := get_window()
	if window == null:
		return
	if window.is_embedded():
		return

	if not _dragging:
		if LocalStore.get_pet_click_through_lock():
			return
		var distance := DisplayServer.mouse_get_position().distance_to(_drag_start_mouse_position)
		if distance < CLICK_DRAG_THRESHOLD:
			return
		_dragging = true
		drag_started.emit()

	var mouse_delta := DisplayServer.mouse_get_position() - _drag_start_mouse_position
	desktop_window_controller.set_window_position(_drag_start_window_position + mouse_delta)
	drag_moved.emit()


func _end_pointer_tracking(button_index: int) -> void:
	if not _pointer_pressed:
		return
	if _pressed_button != button_index:
		return

	if button_index == MOUSE_BUTTON_RIGHT:
		_schedule_pending_right_click()
		_reset_pointer_tracking()
		return

	if _dragging:
		_recent_left_click_times.clear()
		drag_ended()
	elif _register_left_click_for_click_through_toggle():
		pet_left_triple_clicked.emit()
	else:
		pet_left_clicked.emit()

	_reset_pointer_tracking()


func drag_ended() -> void:
	desktop_window_controller.persist_current_window_position()
	drag_finished.emit()


func set_input_locked(is_locked: bool) -> void:
	if _input_locked == is_locked:
		return

	_input_locked = is_locked
	if _input_locked:
		_cancel_pending_right_click()
		_reset_pointer_tracking()
		_right_double_click_active = false


func is_input_locked() -> bool:
	return _input_locked


func _schedule_pending_right_click() -> void:
	_right_click_timer.stop()
	_right_click_timer.start(RIGHT_CLICK_SINGLE_DELAY_SECONDS)


func _cancel_pending_right_click() -> void:
	if _right_click_timer != null:
		_right_click_timer.stop()


func _emit_pending_right_click() -> void:
	if _input_locked:
		return
	pet_right_clicked.emit()


func _register_left_click_for_click_through_toggle() -> bool:
	var now_seconds := Time.get_ticks_msec() / 1000.0
	var retained: Array[float] = []
	for click_time in _recent_left_click_times:
		if now_seconds - click_time <= CLICK_THROUGH_TRIPLE_CLICK_WINDOW_SECONDS:
			retained.append(click_time)
	retained.append(now_seconds)
	_recent_left_click_times = retained
	if _recent_left_click_times.size() < 3:
		return false
	_recent_left_click_times.clear()
	return true


func _reset_pointer_tracking() -> void:
	_pointer_pressed = false
	_dragging = false
	_pressed_button = -1
