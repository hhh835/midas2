extends VBoxContainer

## Owns the input field, validation hint, and busy state for chat send flow.

signal send_requested(text: String)

const DashboardTheme = preload("res://main/ui/dashboard_theme.gd")

const DEFAULT_SEND_BUTTON_TEXT := "发送"
const MESSAGE_PLACEHOLDER_TEMPLATE := "和 %s 说点什么..."

@onready var message_input: LineEdit = $InputRow/MessageInput
@onready var send_button: Button = $InputRow/SendButton
@onready var validation_label: Label = $ValidationLabel

var _is_busy := false


func _ready() -> void:
	send_button.pressed.connect(_emit_send_requested)
	message_input.text_submitted.connect(_on_text_submitted)
	message_input.text_changed.connect(_on_text_changed)
	_apply_visual_theme()
	clear_validation_error()
	set_busy(false)


func clear_input() -> void:
	message_input.clear()


func set_pet_name(pet_name: String) -> void:
	message_input.placeholder_text = MESSAGE_PLACEHOLDER_TEMPLATE % pet_name


func focus_text_input() -> void:
	if message_input.editable:
		message_input.grab_focus()


func show_validation_error(message: String) -> void:
	validation_label.text = message
	validation_label.visible = true


func clear_validation_error() -> void:
	validation_label.text = ""
	validation_label.visible = false


func set_busy(is_busy: bool, busy_button_text: String = "发送") -> void:
	# Backward compatibility: set_busy now only controls send button state
	# Input field is always editable to allow writing while session is opening
	set_send_button_state(is_busy, busy_button_text)


func set_send_button_state(is_disabled: bool, button_text: String = "发送") -> void:
	_is_busy = is_disabled
	send_button.disabled = is_disabled
	send_button.text = button_text if is_disabled else DEFAULT_SEND_BUTTON_TEXT


func set_input_editable(is_editable: bool) -> void:
	message_input.editable = is_editable


func set_input_text(text: String) -> void:
	message_input.text = text


func _emit_send_requested() -> void:
	_note_user_activity("chat_send_button")
	if _is_busy:
		return
	send_requested.emit(message_input.text)


func _on_text_submitted(_submitted_text: String) -> void:
	_note_user_activity("chat_submit")
	if _is_busy:
		return
	send_requested.emit(message_input.text)


func _on_text_changed(_updated_text: String) -> void:
	_note_user_activity("chat_input_change")
	if validation_label.visible:
		clear_validation_error()


func _note_user_activity(source: String) -> void:
	var pet_root = AppState.desktop_pet_root
	if pet_root != null and pet_root.has_method("note_user_activity"):
		pet_root.note_user_activity(source)


func _apply_visual_theme() -> void:
	DashboardTheme.apply_line_edit_theme(message_input)
	DashboardTheme.apply_button_theme(send_button, "primary")
	send_button.add_theme_font_size_override("font_size", 14)
	validation_label.add_theme_color_override("font_color", DashboardTheme.COLOR_ERROR)
	validation_label.add_theme_font_size_override("font_size", 12)
