extends Node

## Controls native pet window appearance and placement for the desktop pet shell.
## Owns borderless/transparent setup, fixed pet window sizing, startup restore, and visible-area clamping.

signal pet_move_tween_finished

const FALLBACK_WINDOW_SIZE := Vector2i(360, 360)
const CHAT_PANEL_MARGIN := Vector2i(20, 20)
const CHAT_PANEL_GAP := 10
const DEFAULT_CHAT_PANEL_SIZE := Vector2i(480, 320)
const PET_OPEN_EXTRA_OFFSET_Y := 100
const CLOSED_BUBBLE_SAFE_LEFT_INSET := 96
const MOUSE_PASSTHROUGH_RECT_PADDING := 6.0

@onready var pet_root: Control = get_parent() as Control
@onready var pet_body: Node = pet_root.get_node_or_null("PetBody") if pet_root != null else null
@onready var pet_bubble: Control = pet_root.get_node_or_null("PetBubble") as Control if pet_root != null else null

var _chat_panel_open := false
var _chat_panel_size := Vector2i.ZERO
var _passthrough_region_update_queued := false
var _drag_passthrough_region_locked := false
var _drag_passthrough_region_applied := false
var _pet_move_tween: Tween = null


func _enter_tree() -> void:
	_configure_window()


func _ready() -> void:
	if pet_body != null and pet_body.has_signal("interaction_region_changed"):
		pet_body.interaction_region_changed.connect(_queue_mouse_passthrough_region_update)
	_queue_mouse_passthrough_region_update()


func _configure_window() -> void:
	var window := get_window()
	var root := get_parent() as Control
	if window == null:
		return
	if window.is_embedded():
		return
	if root == null:
		return

	window.borderless = true
	window.always_on_top = true
	window.transparent = true
	window.unresizable = true
	window.transparent_bg = true
	window.mouse_passthrough = false
	root.position = Vector2(_get_layout_pet_position())
	_apply_native_window_size(window, _get_desired_window_size())
	window.position = _get_startup_window_position(window.size)
	_queue_mouse_passthrough_region_update()


func set_window_position(requested_position: Vector2i) -> void:
	var window := get_window()
	if window == null:
		return
	if window.is_embedded():
		return

	window.position = _clamp_window_position(requested_position, window.size)


func get_pet_screen_position() -> Vector2i:
	return _get_pet_screen_position()


func set_pet_screen_position(requested_pet_screen_position: Vector2i) -> void:
	var window := get_window()
	if window == null:
		return
	if window.is_embedded():
		return

	var layout_pet_position := _get_layout_pet_position()
	window.position = _clamp_window_position(requested_pet_screen_position - layout_pet_position, window.size)


func clamp_pet_screen_position(requested_pet_screen_position: Vector2i) -> Vector2i:
	return _clamp_pet_screen_position(requested_pet_screen_position)


func tween_pet_screen_position(
	target_pet_screen_position: Vector2i,
	speed_pixels_per_second: float = 90.0,
	min_duration_seconds: float = 1.5,
	max_duration_seconds: float = 18.0
) -> float:
	cancel_pet_move_tween()

	var window := get_window()
	if window == null:
		call_deferred("_emit_pet_move_tween_finished")
		return 0.0
	if window.is_embedded():
		call_deferred("_emit_pet_move_tween_finished")
		return 0.0

	var start_position := _get_pet_screen_position()
	var target_position := _clamp_pet_screen_position(target_pet_screen_position)
	var distance := Vector2(start_position).distance_to(Vector2(target_position))
	if distance <= 1.0:
		set_pet_screen_position(target_position)
		call_deferred("_emit_pet_move_tween_finished")
		return 0.0

	var safe_speed: float = max(speed_pixels_per_second, 1.0)
	var min_duration: float = max(min_duration_seconds, 0.0)
	var max_duration: float = max(max_duration_seconds, min_duration)
	var duration: float = clampf(distance / safe_speed, min_duration, max_duration)

	_pet_move_tween = create_tween()
	_pet_move_tween.tween_method(
		_set_pet_screen_position_from_vector,
		Vector2(start_position),
		Vector2(target_position),
		duration
	)
	_pet_move_tween.finished.connect(_on_pet_move_tween_finished)
	return duration


func cancel_pet_move_tween(emit_finished: bool = false) -> void:
	if _pet_move_tween == null:
		return

	_pet_move_tween.kill()
	_pet_move_tween = null
	if emit_finished:
		call_deferred("_emit_pet_move_tween_finished")


func persist_current_window_position() -> void:
	LocalStore.remember_window_position(_get_pet_screen_position())


func reset_window_position() -> void:
	var window := get_window()
	if window == null:
		return
	if window.is_embedded():
		return

	window.position = _get_default_window_position(_get_desired_window_size())


func set_chat_panel_open(is_open: bool, requested_panel_size: Vector2i = Vector2i.ZERO) -> void:
	var pet_screen_position := _get_pet_screen_position()
	_chat_panel_open = is_open
	if requested_panel_size != Vector2i.ZERO:
		_chat_panel_size = requested_panel_size

	_apply_window_layout(pet_screen_position)
	_queue_mouse_passthrough_region_update()


func refresh_mouse_passthrough_region() -> void:
	_queue_mouse_passthrough_region_update()


func begin_drag_passthrough_region_lock() -> void:
	_drag_passthrough_region_locked = true
	_drag_passthrough_region_applied = false
	_queue_mouse_passthrough_region_update()


func end_drag_passthrough_region_lock() -> void:
	if not _drag_passthrough_region_locked:
		return

	_drag_passthrough_region_locked = false
	_drag_passthrough_region_applied = false
	_queue_mouse_passthrough_region_update()


func _get_desired_window_size() -> Vector2i:
	var pet_window_size := _get_pet_window_size()
	if not _chat_panel_open:
		return Vector2i(
			pet_window_size.x + CLOSED_BUBBLE_SAFE_LEFT_INSET,
			pet_window_size.y
		)
	if _chat_panel_size == Vector2i.ZERO:
		return pet_window_size

	var pet_position := _get_open_pet_position()
	return Vector2i(
		max(CHAT_PANEL_MARGIN.x + _chat_panel_size.x, pet_position.x + pet_window_size.x),
		max(CHAT_PANEL_MARGIN.y + _chat_panel_size.y, pet_position.y + pet_window_size.y)
	)


func _get_startup_window_position(window_size: Vector2i) -> Vector2i:
	if LocalStore.has_window_position():
		return _clamp_window_position(
			LocalStore.get_window_position() - _get_layout_pet_position(),
			window_size
		)

	return _get_default_window_position(window_size)


func _get_default_window_position(window_size: Vector2i) -> Vector2i:
	var usable_rect := DisplayServer.screen_get_usable_rect()
	var centered_offset := Vector2i(
		max(int((usable_rect.size.x - window_size.x) / 2.0), 0),
		max(int((usable_rect.size.y - window_size.y) / 2.0), 0)
	)
	return usable_rect.position + centered_offset


func _clamp_window_position(requested_position: Vector2i, window_size: Vector2i) -> Vector2i:
	var usable_rect := DisplayServer.screen_get_usable_rect()
	var max_x: int = usable_rect.position.x + max(usable_rect.size.x - window_size.x, 0)
	var max_y: int = usable_rect.position.y + max(usable_rect.size.y - window_size.y, 0)

	return Vector2i(
		clampi(requested_position.x, usable_rect.position.x, max_x),
		clampi(requested_position.y, usable_rect.position.y, max_y)
	)


func _clamp_pet_screen_position(requested_pet_screen_position: Vector2i) -> Vector2i:
	var window := get_window()
	if window == null:
		return requested_pet_screen_position
	if window.is_embedded():
		return requested_pet_screen_position

	var layout_pet_position := _get_layout_pet_position()
	return _clamp_window_position(requested_pet_screen_position - layout_pet_position, window.size) + layout_pet_position


func _set_pet_screen_position_from_vector(next_position: Vector2) -> void:
	set_pet_screen_position(Vector2i(roundi(next_position.x), roundi(next_position.y)))


func _on_pet_move_tween_finished() -> void:
	_pet_move_tween = null
	_emit_pet_move_tween_finished()


func _emit_pet_move_tween_finished() -> void:
	pet_move_tween_finished.emit()


func _apply_window_size() -> void:
	_apply_window_layout(_get_pet_screen_position())


func _apply_window_layout(target_pet_screen_position: Vector2i) -> void:
	var window := get_window()
	if window == null:
		return
	if window.is_embedded():
		return

	var next_pet_position := _get_layout_pet_position()
	pet_root.position = Vector2(next_pet_position)
	_apply_native_window_size(window, _get_desired_window_size())
	window.position = _clamp_window_position(target_pet_screen_position - next_pet_position, window.size)
	_queue_mouse_passthrough_region_update()


func _apply_native_window_size(window: Window, next_size: Vector2i) -> void:
	window.size = next_size
	window.content_scale_size = next_size
	_queue_mouse_passthrough_region_update()


func _queue_mouse_passthrough_region_update() -> void:
	if _drag_passthrough_region_locked and _drag_passthrough_region_applied:
		return
	if _passthrough_region_update_queued:
		return
	_passthrough_region_update_queued = true
	call_deferred("_apply_mouse_passthrough_region")


func _apply_mouse_passthrough_region() -> void:
	_passthrough_region_update_queued = false

	var window := get_window()
	if window == null:
		return
	if window.is_embedded():
		return

	if _drag_passthrough_region_locked:
		window.mouse_passthrough_polygon = _build_window_rect_polygon(Rect2(Vector2.ZERO, Vector2(window.size)))
		_drag_passthrough_region_applied = true
		return

	var polygon := _build_mouse_passthrough_polygon(window)
	if polygon.size() < 3:
		polygon = _build_window_rect_polygon(Rect2(Vector2.ZERO, Vector2(window.size)))
	window.mouse_passthrough_polygon = polygon
	_drag_passthrough_region_applied = false


func _build_mouse_passthrough_polygon(window: Window) -> PackedVector2Array:
	if _chat_panel_open:
		return _build_window_rect_polygon(Rect2(Vector2.ZERO, Vector2(window.size)))

	var pet_polygon := _get_pet_body_window_polygon()
	if pet_polygon.size() < 3:
		return pet_polygon

	var bubble_rect := _get_bubble_window_rect()
	if not bubble_rect.has_area():
		return pet_polygon

	var combined_rect := _get_polygon_bounds(pet_polygon).merge(bubble_rect)
	return _build_window_rect_polygon(combined_rect)


func _get_pet_body_window_polygon() -> PackedVector2Array:
	if pet_body == null or not pet_body.has_method("get_interaction_polygon_points"):
		return PackedVector2Array()

	var parent_polygon: PackedVector2Array = pet_body.call("get_interaction_polygon_points")
	var window_polygon := PackedVector2Array()
	for point in parent_polygon:
		window_polygon.append(Vector2(pet_root.position) + point)
	return window_polygon


func _get_bubble_window_rect() -> Rect2:
	if pet_bubble == null or not pet_bubble.visible:
		return Rect2()

	var bubble_panel := pet_bubble.get_node_or_null("PanelContainer") as Control
	if bubble_panel == null or not bubble_panel.visible:
		return Rect2()

	return bubble_panel.get_global_rect().grow(MOUSE_PASSTHROUGH_RECT_PADDING)


func _get_polygon_bounds(polygon: PackedVector2Array) -> Rect2:
	if polygon.is_empty():
		return Rect2()

	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	return bounds.grow(MOUSE_PASSTHROUGH_RECT_PADDING)


func _build_window_rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])


func _get_pet_window_size() -> Vector2i:
	if pet_root == null:
		return FALLBACK_WINDOW_SIZE

	var pet_size := pet_root.size
	if pet_size.x <= 0.0 or pet_size.y <= 0.0:
		return FALLBACK_WINDOW_SIZE

	return Vector2i(roundi(pet_size.x), roundi(pet_size.y))


func _get_layout_pet_position() -> Vector2i:
	if not _chat_panel_open:
		return Vector2i(CLOSED_BUBBLE_SAFE_LEFT_INSET, 0)

	return _get_open_pet_position()


func _get_open_pet_position() -> Vector2i:
	var pet_window_size := _get_pet_window_size()
	var panel_size := _chat_panel_size
	if panel_size == Vector2i.ZERO:
		panel_size = DEFAULT_CHAT_PANEL_SIZE

	return Vector2i(
		CHAT_PANEL_MARGIN.x + panel_size.x + CHAT_PANEL_GAP,
		CHAT_PANEL_MARGIN.y + max(panel_size.y - pet_window_size.y, 0) + PET_OPEN_EXTRA_OFFSET_Y
	)


func _get_pet_screen_position() -> Vector2i:
	var window := get_window()
	if window == null:
		return _get_startup_window_position(_get_pet_window_size())
	if window.is_embedded():
		return Vector2i.ZERO

	return window.position + Vector2i(roundi(pet_root.position.x), roundi(pet_root.position.y))
