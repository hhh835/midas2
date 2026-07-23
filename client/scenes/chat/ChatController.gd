extends Node

## 主项目聊天面板的最小非流式控制器。

const EMPTY_MESSAGE_ERROR := "请先输入消息。"
const OPEN_SESSION_ERROR := "无法打开本地聊天会话。"
const SEND_MESSAGE_ERROR := "消息发送失败，请检查本地模型服务。"

@onready var chat_panel: Control = get_parent()
@onready var chat_message_list = chat_panel.get_node("PanelContainer/Margin/Content/ChatMessageList")
@onready var chat_input_bar = chat_panel.get_node("PanelContainer/Margin/Content/ChatInputBar")

var _opening := false
var _sending := false


func _ready() -> void:
	chat_input_bar.send_requested.connect(_on_send_requested)


func on_panel_opened() -> void:
	chat_message_list.render_messages(ChatSession.messages)
	if ChatSession.has_active_session() or _opening:
		chat_input_bar.focus_text_input()
		return
	await _open_session(false)


func reset_session() -> void:
	if _opening or _sending:
		return
	await _open_session(true)


func _open_session(reset: bool) -> void:
	_opening = true
	chat_input_bar.clear_validation_error()
	chat_input_bar.set_send_button_state(true, "正在打开")
	var response: Dictionary
	if reset:
		response = await ApiClient.reset_chat_session()
	else:
		response = await ApiClient.open_chat_session()
	_opening = false
	chat_input_bar.set_send_button_state(false)
	if not bool(response.get("ok", false)):
		chat_input_bar.show_validation_error(_error_message(response, OPEN_SESSION_ERROR))
		return
	var data: Dictionary = response.get("data", {})
	ChatSession.replace_session(str(data.get("sessionId", "")), data.get("messages", []))
	chat_message_list.render_messages(ChatSession.messages)
	chat_input_bar.focus_text_input()


func _on_send_requested(raw_text: String) -> void:
	if _sending or _opening:
		return
	var text := raw_text.strip_edges()
	if text.is_empty():
		chat_input_bar.show_validation_error(EMPTY_MESSAGE_ERROR)
		return
	if not ChatSession.has_active_session():
		await _open_session(false)
		if not ChatSession.has_active_session():
			return

	_sending = true
	chat_input_bar.clear_validation_error()
	chat_input_bar.clear_input()
	chat_input_bar.set_send_button_state(true, "回复中")
	var user_message := ChatSession.append_message(ChatSession.ROLE_USER, text)
	chat_message_list.add_message(user_message)
	var pet_root = AppState.desktop_pet_root
	if pet_root != null:
		pet_root.begin_chat_reply()

	var response := await ApiClient.send_chat_message(ChatSession.session_id, text)
	_sending = false
	chat_input_bar.set_send_button_state(false)
	if not bool(response.get("ok", false)):
		ChatSession.messages.erase(user_message)
		chat_message_list.render_messages(ChatSession.messages)
		chat_input_bar.set_input_text(text)
		chat_input_bar.show_validation_error(_error_message(response, SEND_MESSAGE_ERROR))
		if pet_root != null:
			pet_root.fail_chat_reply()
		return

	var data: Dictionary = response.get("data", {})
	var reply := str(data.get("reply", "")).strip_edges()
	var pet_message := ChatSession.append_message(ChatSession.ROLE_PET, reply)
	chat_message_list.add_message(pet_message)
	if pet_root != null:
		pet_root.complete_chat_reply(str(data.get("suggestedPetState", "idle")), reply)
	chat_input_bar.focus_text_input()


func _error_message(response: Dictionary, fallback: String) -> String:
	var error_value = response.get("error", {})
	if error_value is Dictionary:
		return str(error_value.get("message", fallback))
	return fallback
