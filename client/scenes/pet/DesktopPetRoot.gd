extends Control

## 保留主项目窗口、动画、气泡和拖拽实现，只裁掉成长、专注与动作调度。

signal chat_requested
signal context_menu_requested(screen_position: Vector2i)

@onready var pet_body = $PetBody
@onready var pet_bubble = $PetBubble
@onready var pet_state_controller = $PetStateController
@onready var desktop_window_controller = $DesktopWindowController
@onready var drag_controller = $DragController

var _startup_preparing := false


func _ready() -> void:
	pet_state_controller.state_changed.connect(_on_state_changed)
	pet_state_controller.configure_available_states(AppState.available_pet_states)
	drag_controller.pet_left_clicked.connect(_on_pet_left_clicked)
	drag_controller.pet_right_clicked.connect(_on_pet_right_clicked)
	drag_controller.drag_started.connect(_on_drag_started)
	drag_controller.drag_finished.connect(_on_drag_finished)
	pet_bubble.bubble_clicked.connect(request_chat_open)
	pet_bubble.bubble_visibility_changed.connect(_refresh_mouse_region)


func begin_startup_animation_preparation() -> void:
	_startup_preparing = true
	pet_body.show_startup_loading()


func prepare_startup_animation_frames() -> void:
	await pet_body.wait_until_frames_prewarmed()


func complete_startup_animation_preparation() -> void:
	_startup_preparing = false
	pet_body.hide_startup_loading()
	pet_state_controller.transition_to("idle", "startup")


func set_placeholder_state(state_name: String) -> void:
	pet_state_controller.transition_to(state_name, "app_state")


func preview_state(state_name: String) -> void:
	pet_state_controller.transition_to(state_name, "manual_preview")


func begin_chat_reply() -> void:
	pet_state_controller.trigger_chat_replying()


func complete_chat_reply(suggested_state: String, reply_text: String = "") -> void:
	pet_state_controller.complete_chat_reply(suggested_state)
	if not reply_text.strip_edges().is_empty():
		var bubble_text := reply_text.strip_edges()
		if bubble_text.length() > 42:
			bubble_text = bubble_text.substr(0, 42) + "…"
		pet_bubble.show_text(bubble_text)


func fail_chat_reply() -> void:
	pet_state_controller.transition_to("idle", "chat_failed")


func request_chat_open() -> void:
	pet_bubble.hide_bubble()
	chat_requested.emit()


func note_user_activity(_source: String = "") -> void:
	pass


func hide_active_bubble() -> void:
	pet_bubble.hide_bubble()


func show_bubble_text(text: String) -> void:
	pet_bubble.show_text(text)


func _on_state_changed(state_name: String, state_definition: Dictionary) -> void:
	AppState.sync_pet_state(state_name)
	pet_body.apply_state_presentation(state_name, state_definition)
	_refresh_mouse_region()


func _on_pet_left_clicked() -> void:
	if _startup_preparing:
		return
	pet_state_controller.trigger_click_happy()


func _on_pet_right_clicked() -> void:
	context_menu_requested.emit(DisplayServer.mouse_get_position())


func _on_drag_started() -> void:
	desktop_window_controller.begin_drag_passthrough_region_lock()


func _on_drag_finished() -> void:
	desktop_window_controller.end_drag_passthrough_region_lock()


func _refresh_mouse_region() -> void:
	desktop_window_controller.refresh_mouse_passthrough_region()
