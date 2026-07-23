extends Control

## 视觉与主项目 ChatPanel 一致，去掉成长等级等复杂信息。

const DashboardTheme = preload("res://main/ui/dashboard_theme.gd")
const OPEN_PANEL_POSITION := Vector2(20, 20)
const PANEL_SIZE := Vector2(480, 420)

@onready var panel_container: PanelContainer = $PanelContainer
@onready var title_label: Label = $PanelContainer/Margin/Content/Header/TitleStack/TitleLabel
@onready var new_session_button: Button = $PanelContainer/Margin/Content/Header/NewSessionButton
@onready var close_button: Button = $PanelContainer/Margin/Content/Header/CloseButton
@onready var chat_message_list: ScrollContainer = $PanelContainer/Margin/Content/ChatMessageList
@onready var chat_controller = $ChatController


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	position = OPEN_PANEL_POSITION
	title_label.text = "和 cherries 聊聊"
	_apply_visual_theme()
	new_session_button.pressed.connect(_on_new_session_button_pressed)
	close_button.pressed.connect(hide_panel)


func hide_panel(resize_window: bool = true) -> void:
	visible = false
	AppState.set_chat_panel_open(false)
	if resize_window:
		call_deferred("_sync_window_size", false)


func show_panel() -> void:
	visible = true
	AppState.set_chat_panel_open(true)
	_sync_window_size(true)
	chat_controller.on_panel_opened()


func _sync_window_size(is_open: bool) -> void:
	var pet_root = AppState.desktop_pet_root
	if pet_root == null:
		return
	var controller = pet_root.get_node_or_null("DesktopWindowController")
	if controller != null:
		controller.call("set_chat_panel_open", is_open, Vector2i(PANEL_SIZE))


func _apply_visual_theme() -> void:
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
	DashboardTheme.apply_button_theme(new_session_button, "secondary")
	DashboardTheme.apply_button_theme(close_button, "secondary")
	new_session_button.add_theme_font_size_override("font_size", 13)
	close_button.add_theme_font_size_override("font_size", 13)
	DashboardTheme.apply_scroll_container_theme(chat_message_list)


func _on_new_session_button_pressed() -> void:
	await chat_controller.reset_session()
