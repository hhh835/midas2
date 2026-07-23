extends Control

## Minimal pet bubble presenter.
## Shows short-lived text above the pet and auto-hides after a timer.

signal bubble_clicked
signal bubble_visibility_changed

const DEFAULT_VISIBLE_SECONDS := 4.0
const MIN_BUBBLE_WIDTH := 168.0
const BUBBLE_MARGIN := 12.0
const CHAT_SIDE_OFFSET_X := -72.0
const CHAT_SIDE_OFFSET_Y := 10.0
const BUBBLE_BACKGROUND_COLOR := Color(1.0, 0.995, 0.98, 0.78)
const BUBBLE_BORDER_COLOR := Color(0.96, 0.79, 0.71, 0.95)
const BUBBLE_FONT_COLOR := Color(0.34, 0.25, 0.21, 1.0)
const BUBBLE_SHADOW_COLOR := Color(0.18, 0.17, 0.15, 0.16)
const TAIL_BASE_OFFSET_X := 34.0
const TAIL_BASE_EDGE_OFFSET_X := 18.0
const TAIL_TIP_OFFSET_X := 22.0
const TAIL_TIP_OFFSET_Y := 20.0
const TAIL_SHADOW_OFFSET := Vector2(0, 4)
const TAIL_BORDER_WIDTH := 2.0

@onready var bubble_panel: PanelContainer = $PanelContainer
@onready var bubble_label: Label = $PanelContainer/MarginContainer/Label
@onready var hide_timer: Timer = $HideTimer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	z_as_relative = false
	z_index = 50
	bubble_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	bubble_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bubble_panel.gui_input.connect(_on_bubble_panel_gui_input)
	hide_timer.timeout.connect(hide_bubble)
	_apply_visual_theme()
	hide_bubble()
	resized.connect(_layout_bubble)
	set_process(false)
	_sync_overlay_rect()


func show_text(text: String, visible_seconds: float = DEFAULT_VISIBLE_SECONDS) -> void:
	var safe_text := text.strip_edges()
	if safe_text.is_empty():
		return

	_sync_overlay_rect()
	bubble_label.text = safe_text
	visible = true
	set_process(true)
	call_deferred("_layout_bubble")
	hide_timer.start(max(visible_seconds, 0.5))
	queue_redraw()
	bubble_visibility_changed.emit()


func update_text(text: String) -> void:
	var safe_text := text.strip_edges()
	if safe_text.is_empty():
		return
	bubble_label.text = safe_text
	call_deferred("_layout_bubble")
	queue_redraw()


func hide_bubble() -> void:
	hide_timer.stop()
	visible = false
	set_process(false)
	queue_redraw()
	bubble_visibility_changed.emit()


func _on_bubble_panel_gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		bubble_clicked.emit()


func _process(_delta: float) -> void:
	_sync_overlay_rect()
	_layout_bubble()


func _draw() -> void:
	if not visible or bubble_panel == null:
		return

	var tail_points := PackedVector2Array(_build_tail_points())
	if tail_points.size() < 3:
		return

	var shadow_points := PackedVector2Array()
	for point in tail_points:
		shadow_points.append(point + TAIL_SHADOW_OFFSET)

	draw_colored_polygon(shadow_points, BUBBLE_SHADOW_COLOR)
	draw_colored_polygon(tail_points, BUBBLE_BACKGROUND_COLOR)
	_draw_tail_outline(tail_points)


func _apply_visual_theme() -> void:
	if bubble_panel == null or bubble_label == null:
		return

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = BUBBLE_BACKGROUND_COLOR
	panel_style.border_color = BUBBLE_BORDER_COLOR
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(20)
	panel_style.shadow_color = BUBBLE_SHADOW_COLOR
	panel_style.shadow_size = 10
	panel_style.shadow_offset = Vector2(0, 4)
	bubble_panel.add_theme_stylebox_override("panel", panel_style)

	bubble_label.add_theme_color_override("font_color", BUBBLE_FONT_COLOR)
	bubble_label.add_theme_font_size_override("font_size", 17)


func _layout_bubble() -> void:
	if bubble_panel == null:
		return

	bubble_label.custom_minimum_size = Vector2(MIN_BUBBLE_WIDTH, 0.0)
	bubble_panel.size = bubble_panel.get_combined_minimum_size()

	var parent_size := size
	if parent_size == Vector2.ZERO and get_parent() is Control:
		parent_size = (get_parent() as Control).size

	var min_x: float = -bubble_panel.size.x + BUBBLE_MARGIN
	var max_x: float = max(parent_size.x - bubble_panel.size.x - BUBBLE_MARGIN, min_x)
	bubble_panel.position = Vector2(
		clampf(CHAT_SIDE_OFFSET_X, min_x, max_x),
		CHAT_SIDE_OFFSET_Y
	)
	queue_redraw()


func _sync_overlay_rect() -> void:
	var parent_control := get_parent() as Control
	if parent_control == null:
		return

	global_position = parent_control.global_position
	size = parent_control.size


func _build_tail_points() -> Array[Vector2]:
	var panel_position := bubble_panel.position
	var panel_size := bubble_panel.size
	if panel_size == Vector2.ZERO:
		return []

	var tail_base_y := panel_size.y
	var base_left := panel_position + Vector2(
		panel_size.x - TAIL_BASE_OFFSET_X,
		tail_base_y
	)
	var base_right := panel_position + Vector2(
		panel_size.x - TAIL_BASE_EDGE_OFFSET_X,
		tail_base_y
	)
	var tip := base_right + Vector2(TAIL_TIP_OFFSET_X, TAIL_TIP_OFFSET_Y)
	return [base_left, base_right, tip]


func _draw_tail_outline(tail_points: PackedVector2Array) -> void:
	if tail_points.size() < 3:
		return

	draw_polyline(
		PackedVector2Array([tail_points[0], tail_points[2], tail_points[1]]),
		BUBBLE_BORDER_COLOR,
		TAIL_BORDER_WIDTH,
		true
	)
