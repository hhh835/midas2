extends ScrollContainer

## Renders chat history and keeps the latest message visible.
## Automatically scrolls to the latest message when new messages arrive.

signal action_confirm_requested(confirmation_id: String)

const DashboardTheme = preload("res://main/ui/dashboard_theme.gd")
const ChatMarkdown = preload("res://scenes/chat/ChatMarkdown.gd")

const AUTO_SCROLL_DURATION := 0.3  # Smooth scroll duration in seconds
const ACTION_BUTTON_TEXT := "确认执行"
const ACTION_BUTTON_BUSY_TEXT := "执行中..."
const ACTION_BUTTON_CONSUMED_TEXT := "已提交确认"
const MESSAGE_FONT_SIZE := 14
const MESSAGE_BUBBLE_HORIZONTAL_PADDING := 24
const MESSAGE_BUBBLE_MIN_CONTENT_WIDTH := 28
const FALLBACK_MESSAGE_AREA_WIDTH := 448.0

@onready var messages_container: VBoxContainer = $Messages

var _auto_scroll_tween: Tween
var _confirming_confirmation_id := ""
var _message_labels := {}


func _ready() -> void:
	DashboardTheme.apply_scroll_container_theme(self)
	resized.connect(_sync_messages_container_width)
	_sync_messages_container_width()


func render_messages(messages: Array[Dictionary]) -> void:
	clear_messages()
	for message in messages:
		_append_message_item(message)
	_scroll_to_bottom_deferred()


func add_message(message: Dictionary) -> void:
	_append_message_item(message)
	_scroll_to_bottom_deferred()


func clear_messages() -> void:
	_message_labels.clear()
	for child in messages_container.get_children():
		messages_container.remove_child(child)
		child.queue_free()


func update_message_text(message: Dictionary, text: String) -> void:
	message["text"] = text
	var key := _get_message_key(message)
	if key.is_empty() or not _message_labels.has(key):
		render_messages(ChatSession.messages)
		return

	var message_label: Control = _message_labels[key]
	if message_label == null or not is_instance_valid(message_label):
		render_messages(ChatSession.messages)
		return

	var render_markdown := _should_render_markdown(message)
	if render_markdown != (message_label is RichTextLabel):
		render_messages(ChatSession.messages)
		return

	_set_message_text(message_label, text, render_markdown)
	message_label.custom_minimum_size = Vector2(_get_message_content_width(text), 0)
	_scroll_to_bottom_deferred()


func set_message_status(message: Dictionary, is_status: bool) -> void:
	var key := _get_message_key(message)
	if key.is_empty() or not _message_labels.has(key):
		return

	var message_label: Control = _message_labels[key]
	if message_label == null or not is_instance_valid(message_label):
		return

	message_label.add_theme_color_override(
		"default_color" if message_label is RichTextLabel else "font_color",
		DashboardTheme.COLOR_MUTED if is_status else DashboardTheme.COLOR_TEXT
	)


func scroll_to_latest_message() -> void:
	"""Scroll to the latest message with smooth animation."""
	_scroll_to_bottom_smooth()


func set_action_confirming(confirmation_id: String, is_confirming: bool) -> void:
	var safe_id := confirmation_id.strip_edges()
	if is_confirming:
		_confirming_confirmation_id = safe_id
	elif _confirming_confirmation_id == safe_id:
		_confirming_confirmation_id = ""


func _append_message_item(message: Dictionary) -> void:
	var role := str(message.get("role", ""))
	var is_user := role == ChatSession.ROLE_USER

	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	if is_user:
		var leading_spacer := Control.new()
		leading_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(leading_spacer)

	var wrapper := PanelContainer.new()
	wrapper.size_flags_horizontal = Control.SIZE_SHRINK_END if is_user else Control.SIZE_SHRINK_BEGIN
	wrapper.add_theme_stylebox_override("panel", _build_message_style(is_user))
	row.add_child(wrapper)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	wrapper.add_child(content)

	var message_text := str(message.get("text", "")).strip_edges()
	var message_label: Control
	if _should_render_markdown(message):
		message_label = _make_markdown_label(
			message_text,
			bool(message.get("isStatus", false))
		)
	else:
		message_label = _make_plain_text_label(
			message_text,
			bool(message.get("isStatus", false))
		)
	message_label.custom_minimum_size = Vector2(_get_message_content_width(message_text), 0)
	content.add_child(message_label)
	var message_key := _get_message_key(message)
	if not message_key.is_empty():
		_message_labels[message_key] = message_label

	_add_pending_action_controls(content, message)

	if not is_user:
		var trailing_spacer := Control.new()
		trailing_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(trailing_spacer)

	messages_container.add_child(row)


func _get_message_key(message: Dictionary) -> String:
	var stream_id := str(message.get("streamId", "")).strip_edges()
	if not stream_id.is_empty():
		return "stream:%s" % stream_id
	var created_at := str(message.get("createdAt", "")).strip_edges()
	if created_at.is_empty():
		return ""
	return "%s:%s" % [str(message.get("role", "")), created_at]


func _should_render_markdown(message: Dictionary) -> bool:
	return (
		str(message.get("role", "")) == ChatSession.ROLE_PET
		and not bool(message.get("isStatus", false))
	)


func _make_plain_text_label(text: String, is_status: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", _make_message_font())
	label.add_theme_color_override(
		"font_color",
		DashboardTheme.COLOR_MUTED if is_status else DashboardTheme.COLOR_TEXT
	)
	label.add_theme_font_size_override("font_size", MESSAGE_FONT_SIZE)
	return label


func _make_markdown_label(text: String, is_status: bool) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = true
	label.context_menu_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.meta_underlined = true
	label.text = ChatMarkdown.to_bbcode(text)
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	label.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	label.add_theme_font_override("normal_font", _make_message_font())
	label.add_theme_font_override("bold_font", _make_message_font(700))
	label.add_theme_font_override("italics_font", _make_message_font())
	label.add_theme_font_override("bold_italics_font", _make_message_font(700))
	label.add_theme_font_override("mono_font", _make_monospace_font())
	label.add_theme_font_size_override("normal_font_size", MESSAGE_FONT_SIZE)
	label.add_theme_font_size_override("bold_font_size", MESSAGE_FONT_SIZE)
	label.add_theme_font_size_override("italics_font_size", MESSAGE_FONT_SIZE)
	label.add_theme_font_size_override("bold_italics_font_size", MESSAGE_FONT_SIZE)
	label.add_theme_font_size_override("mono_font_size", MESSAGE_FONT_SIZE - 1)
	label.add_theme_color_override(
		"default_color",
		DashboardTheme.COLOR_MUTED if is_status else DashboardTheme.COLOR_TEXT
	)
	label.add_theme_color_override("font_selected_color", DashboardTheme.COLOR_TEXT_ON_ACTION)
	label.add_theme_color_override("selection_color", DashboardTheme.COLOR_ACCENT)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	label.add_theme_constant_override("line_separation", 3)
	label.meta_clicked.connect(_on_markdown_meta_clicked)
	return label


func _set_message_text(label: Control, text: String, render_markdown: bool) -> void:
	var safe_text := text.strip_edges()
	if render_markdown and label is RichTextLabel:
		(label as RichTextLabel).text = ChatMarkdown.to_bbcode(safe_text)
	elif label is Label:
		(label as Label).text = safe_text


func _on_markdown_meta_clicked(meta: Variant) -> void:
	var url := str(meta).strip_edges()
	if url.begins_with("https://") or url.begins_with("http://"):
		OS.shell_open(url)


func _add_pending_action_controls(content: VBoxContainer, message: Dictionary) -> void:
	if str(message.get("role", "")) != ChatSession.ROLE_PET:
		return

	var confirmation = message.get("pendingActionConfirmation", null)
	if not (confirmation is Dictionary):
		return

	var confirmation_id := str(confirmation.get("confirmationId", "")).strip_edges()
	if confirmation_id.is_empty():
		return

	var button := Button.new()
	var is_consumed := bool(message.get("pendingActionConsumed", false))
	var is_confirming := confirmation_id == _confirming_confirmation_id
	if is_consumed:
		button.text = ACTION_BUTTON_CONSUMED_TEXT
	elif is_confirming:
		button.text = ACTION_BUTTON_BUSY_TEXT
	else:
		button.text = ACTION_BUTTON_TEXT
	button.disabled = is_consumed or is_confirming
	button.custom_minimum_size = Vector2(104, 32)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	DashboardTheme.apply_button_theme(button, "secondary")
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(func() -> void: action_confirm_requested.emit(confirmation_id))
	content.add_child(button)


func _scroll_to_bottom_deferred() -> void:
	# Cancel any pending scroll operations
	if _auto_scroll_tween:
		_auto_scroll_tween.kill()
		_auto_scroll_tween = null
	
	# Wait for layout to update before scrolling
	call_deferred("_scroll_to_bottom_smooth")


func _scroll_to_bottom() -> void:
	"""Instant scroll to bottom (used for backward compatibility)."""
	scroll_vertical = get_v_scroll_bar().max_value


func _scroll_to_bottom_smooth() -> void:
	"""Smooth scroll to bottom using Tween animation."""
	# Ensure the scroll bar has been updated
	await get_tree().process_frame
	
	var v_scroll_bar = get_v_scroll_bar()
	if v_scroll_bar == null:
		return
	
	var target_scroll: float = float(v_scroll_bar.max_value)
	
	# Kill previous tween if it exists
	if _auto_scroll_tween:
		_auto_scroll_tween.kill()
	
	# Create smooth scroll animation
	_auto_scroll_tween = create_tween()
	_auto_scroll_tween.set_trans(Tween.TRANS_CUBIC)
	_auto_scroll_tween.set_ease(Tween.EASE_OUT)
	_auto_scroll_tween.tween_property(self, "scroll_vertical", target_scroll, AUTO_SCROLL_DURATION)


func _sync_messages_container_width() -> void:
	messages_container.custom_minimum_size.x = max(size.x - 16.0, 0.0)


func _build_message_style(is_user: bool) -> StyleBoxFlat:
	var fill := Color8(242, 239, 239) if is_user else Color8(246, 242, 233)
	var style := DashboardTheme.make_panel_style_with_padding(fill, Color(0, 0, 0, 0), DashboardTheme.RADIUS_MD, 12)
	style.set_border_width_all(0)
	return style


func _get_message_content_width(text: String) -> float:
	var max_content_width := maxf(
		MESSAGE_BUBBLE_MIN_CONTENT_WIDTH,
		(_get_message_area_width() * 2.0 / 3.0) - MESSAGE_BUBBLE_HORIZONTAL_PADDING
	)
	var measured_width := _measure_text_width(ChatMarkdown.plain_text(text), MESSAGE_FONT_SIZE)
	return minf(maxf(measured_width, MESSAGE_BUBBLE_MIN_CONTENT_WIDTH), max_content_width)


func _get_message_area_width() -> float:
	if messages_container != null and messages_container.custom_minimum_size.x > 0.0:
		return messages_container.custom_minimum_size.x
	if messages_container != null and messages_container.size.x > 0.0:
		return messages_container.size.x
	return FALLBACK_MESSAGE_AREA_WIDTH


func _measure_text_width(text: String, font_size: int) -> float:
	var font := _make_message_font()

	var max_width := 0.0
	for line in text.split("\n"):
		var line_width := font.get_string_size(str(line), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		max_width = maxf(max_width, line_width)
	return ceil(max_width)


func _make_message_font(weight: int = 400) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"PingFang SC",
		"Noto Sans CJK SC",
		"system-ui",
	])
	font.font_weight = weight
	font.allow_system_fallback = true
	return font


func _make_monospace_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Cascadia Mono",
		"SFMono-Regular",
		"Menlo",
		"Consolas",
		"Noto Sans Mono CJK SC",
		"monospace",
	])
	font.font_weight = 400
	font.allow_system_fallback = true
	return font
