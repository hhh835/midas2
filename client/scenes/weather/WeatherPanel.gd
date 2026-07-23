extends Control

const DashboardTheme = preload("res://main/ui/dashboard_theme.gd")
const PANEL_SIZE := Vector2(480, 300)

@onready var panel_container: PanelContainer = $PanelContainer
@onready var title_label: Label = $PanelContainer/Margin/Content/Header/TitleLabel
@onready var close_button: Button = $PanelContainer/Margin/Content/Header/CloseButton
@onready var description: Label = $PanelContainer/Margin/Content/Description
@onready var location_input: LineEdit = $PanelContainer/Margin/Content/InputRow/LocationInput
@onready var query_button: Button = $PanelContainer/Margin/Content/InputRow/QueryButton
@onready var result_label: Label = $PanelContainer/Margin/Content/ResultLabel


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	position = Vector2(20, 20)
	_apply_theme()
	close_button.pressed.connect(hide_panel)
	query_button.pressed.connect(_query_weather)
	location_input.text_submitted.connect(func(_text: String) -> void: _query_weather())


func show_panel() -> void:
	visible = true
	_sync_window_size(true)
	location_input.grab_focus()


func hide_panel(resize_window: bool = true) -> void:
	visible = false
	if resize_window:
		call_deferred("_sync_window_size", false)


func _query_weather() -> void:
	if query_button.disabled:
		return
	var location := location_input.text.strip_edges()
	if location.is_empty():
		result_label.text = "请先输入城市。"
		return
	query_button.disabled = true
	query_button.text = "查询中"
	var response := await ApiClient.get_current_weather(location)
	query_button.disabled = false
	query_button.text = "查询天气"
	if not bool(response.get("ok", false)):
		result_label.text = _error_message(response)
		return
	var data: Dictionary = response.get("data", {})
	var summary: Dictionary = data.get("petSummary", {})
	result_label.text = str(summary.get("summary", "天气信息已返回。"))
	var pet_root = AppState.desktop_pet_root
	if pet_root != null:
		pet_root.preview_state("happy")
		pet_root.show_bubble_text(result_label.text)


func _sync_window_size(is_open: bool) -> void:
	var pet_root = AppState.desktop_pet_root
	if pet_root == null:
		return
	var controller = pet_root.get_node_or_null("DesktopWindowController")
	if controller != null:
		controller.call("set_chat_panel_open", is_open, Vector2i(PANEL_SIZE))


func _apply_theme() -> void:
	panel_container.add_theme_stylebox_override(
		"panel",
		DashboardTheme.make_panel_style_with_padding(
			DashboardTheme.COLOR_PANEL,
			DashboardTheme.COLOR_SURFACE_BORDER,
			DashboardTheme.RADIUS_MD,
			0
		)
	)
	title_label.add_theme_color_override("font_color", DashboardTheme.COLOR_TEXT)
	title_label.add_theme_font_size_override("font_size", 18)
	description.add_theme_color_override("font_color", DashboardTheme.COLOR_MUTED)
	result_label.add_theme_color_override("font_color", DashboardTheme.COLOR_TEXT)
	DashboardTheme.apply_button_theme(close_button, "secondary")
	DashboardTheme.apply_line_edit_theme(location_input)
	DashboardTheme.apply_button_theme(query_button, "primary")


func _error_message(response: Dictionary) -> String:
	var error_value = response.get("error", {})
	if error_value is Dictionary:
		return str(error_value.get("message", "天气查询失败。"))
	return "天气查询失败。"
