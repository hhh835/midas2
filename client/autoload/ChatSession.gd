extends Node

## In-memory chat session state.
## Keeps only the active runtime session id and rendered message history.

const ROLE_USER := "user"
const ROLE_PET := "pet"

var session_id: String = ""
var messages: Array[Dictionary] = []


func has_active_session() -> bool:
	return not session_id.is_empty()


func reset() -> void:
	session_id = ""
	messages.clear()


func clear_session_id() -> void:
	session_id = ""


func replace_session(next_session_id: String, next_messages: Array) -> void:
	session_id = next_session_id
	messages.clear()
	for message in next_messages:
		if message is Dictionary:
			messages.append(message.duplicate(true))


func set_session_id(next_session_id: String) -> void:
	session_id = next_session_id.strip_edges()


func append_message(
	role: String,
	text: String,
	created_at: String = "",
	extras: Dictionary = {}
) -> Dictionary:
	var safe_created_at := created_at.strip_edges()
	if safe_created_at.is_empty():
		safe_created_at = Time.get_datetime_string_from_system(true)

	var message := {
		"role": role,
		"text": text,
		"createdAt": safe_created_at,
	}
	for key in extras.keys():
		message[key] = extras[key]
	messages.append(message)
	return message


func mark_pending_confirmation_consumed(confirmation_id: String) -> void:
	var safe_id := confirmation_id.strip_edges()
	if safe_id.is_empty():
		return

	for message in messages:
		var confirmation = message.get("pendingActionConfirmation", null)
		if not (confirmation is Dictionary):
			continue
		if str(confirmation.get("confirmationId", "")).strip_edges() != safe_id:
			continue
		message["pendingActionConsumed"] = true
		return
