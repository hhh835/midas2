extends Node

## Owns the minimal pet state machine.
## Handles supported states, presentation mapping, and timed fallback to idle.

signal state_changed(state_name: String, state_definition: Dictionary)

const STATE_IDLE := "idle"
const STATE_FOCUS := "focus"
const STATE_REPLYING := "replying"
const STATE_HAPPY := "happy"
const STATE_SAD := "sad"
const STATE_ANNOYED := "annoyed"
const STATE_REST := "rest"
const STATE_DRAG := "drag"

const PRESENTATION_IDLE := "pose_idle"
const PRESENTATION_FOCUS := "pose_focus"
const PRESENTATION_REPLYING := "pose_replying"
const PRESENTATION_HAPPY := "pose_happy"
const PRESENTATION_SAD := "pose_sad"
const PRESENTATION_ANNOYED := "pose_annoyed"
const PRESENTATION_REST := "pose_rest"
const PRESENTATION_DRAG := "pose_drag"

const DEFAULT_HAPPY_DURATION_SECONDS := 7.0

const STATE_DEFINITIONS := {
	STATE_IDLE: {
		"presentation_id": PRESENTATION_IDLE,
		"duration_seconds": 0.0,
		"auto_return_state": "",
		"implemented": true,
	},
	STATE_FOCUS: {
		"presentation_id": PRESENTATION_FOCUS,
		"duration_seconds": 0.0,
		"auto_return_state": "",
		"implemented": true,
	},
	STATE_REPLYING: {
		"presentation_id": PRESENTATION_REPLYING,
		"duration_seconds": 0.0,
		"auto_return_state": "",
		"implemented": true,
	},
	STATE_HAPPY: {
		"presentation_id": PRESENTATION_HAPPY,
		"duration_seconds": DEFAULT_HAPPY_DURATION_SECONDS,
		"auto_return_state": STATE_IDLE,
		"implemented": true,
	},
	STATE_SAD: {
		"presentation_id": PRESENTATION_SAD,
		"duration_seconds": 7.0,
		"auto_return_state": STATE_IDLE,
		"implemented": true,
	},
	STATE_ANNOYED: {
		"presentation_id": PRESENTATION_ANNOYED,
		"duration_seconds": 2.4,
		"auto_return_state": STATE_IDLE,
		"implemented": true,
	},
	STATE_REST: {
		"presentation_id": PRESENTATION_REST,
		"duration_seconds": 3.0,
		"auto_return_state": STATE_IDLE,
		"implemented": true,
	},
	STATE_DRAG: {
		"presentation_id": PRESENTATION_DRAG,
		"duration_seconds": 0.0,
		"auto_return_state": "",
		"implemented": true,
	},
}

var _current_state := STATE_IDLE
var _available_states: Array[String] = []
var _local_available_states: Array[String] = []
var _pending_auto_return_state := ""
var _resume_state_after_local := ""
var _held_local_state := ""
var _resume_state_after_drag := ""
var _drag_locked := false

@onready var _auto_return_timer: Timer = Timer.new()


func _ready() -> void:
	_auto_return_timer.one_shot = true
	_auto_return_timer.timeout.connect(_on_auto_return_timeout)
	add_child(_auto_return_timer)


func configure_available_states(states: Array[String]) -> void:
	_available_states.clear()
	for state_name in states:
		var normalized := state_name.strip_edges()
		if normalized.is_empty() or _available_states.has(normalized):
			continue
		_available_states.append(normalized)


func add_local_available_states(states: Array[String]) -> void:
	for state_name in states:
		var normalized := state_name.strip_edges()
		if normalized.is_empty() or _local_available_states.has(normalized):
			continue
		_local_available_states.append(normalized)


func get_current_state() -> String:
	return _current_state


func get_state_duration_seconds(state_name: String) -> float:
	var resolved_state := _resolve_state(state_name)
	var state_definition := _get_state_definition(resolved_state)
	return float(state_definition.get("duration_seconds", 0.0))


func trigger_click_happy() -> bool:
	return transition_to(STATE_HAPPY, "pet_click")


func trigger_chat_replying() -> bool:
	return transition_to(STATE_REPLYING, "chat_send", 0.0)


func complete_chat_reply(suggested_state: String) -> bool:
	var safe_state := suggested_state.strip_edges()

	if safe_state == STATE_HAPPY:
		return transition_to(STATE_HAPPY, "chat_reply_complete")
	if safe_state == STATE_SAD:
		return transition_to(STATE_SAD, "chat_reply_complete")

	return transition_to(STATE_IDLE, "chat_reply_complete")


func apply_server_suggestion(suggested_state: String) -> bool:
	var safe_state := suggested_state.strip_edges()
	if safe_state.is_empty():
		return false

	if safe_state == STATE_HAPPY and _current_state != STATE_REPLYING:
		return transition_to(STATE_HAPPY, "server_suggestion")
	if safe_state == STATE_SAD and _current_state != STATE_REPLYING:
		return transition_to(STATE_SAD, "server_suggestion")
	if safe_state == STATE_IDLE and _current_state != STATE_REPLYING:
		return transition_to(STATE_IDLE, "server_suggestion")

	return false


func push_local_state(next_state: String, hold_until_interaction: bool = false) -> bool:
	var resolved_state := _resolve_state(next_state)
	if resolved_state == STATE_IDLE and next_state.strip_edges() != STATE_IDLE:
		return false

	_resume_state_after_local = _current_state
	_held_local_state = resolved_state if hold_until_interaction else ""

	var override_duration_seconds := -1.0
	if hold_until_interaction:
		override_duration_seconds = 0.0

	return transition_to(resolved_state, "local_state", override_duration_seconds)


func clear_held_state_on_interaction() -> bool:
	if _held_local_state.is_empty():
		return false

	var resume_state := _resume_state_after_local
	_clear_local_state_tracking()
	return transition_to(resume_state, "interaction_resume")


func begin_drag() -> bool:
	if _current_state == STATE_DRAG:
		return true

	_resume_state_after_drag = _current_state
	_drag_locked = true
	return transition_to(STATE_DRAG, "drag_started", 0.0)


func complete_drag() -> bool:
	if _current_state != STATE_DRAG:
		_drag_locked = false
		_resume_state_after_drag = ""
		return false

	var resume_state := _resume_state_after_drag
	if resume_state.strip_edges().is_empty() or resume_state == STATE_DRAG:
		resume_state = STATE_IDLE

	_drag_locked = false
	_resume_state_after_drag = ""
	return transition_to(resume_state, "drag_finished")


func transition_to(next_state: String, _reason: String = "", override_duration_seconds: float = -1.0) -> bool:
	var resolved_state := _resolve_state(next_state)
	if _drag_locked and _current_state == STATE_DRAG and resolved_state != STATE_DRAG:
		return false

	if not _is_local_state(resolved_state):
		_clear_held_local_state()
	var state_definition := _get_state_definition(resolved_state)

	if not bool(state_definition.get("implemented", false)):
		var fallback_state := str(state_definition.get("fallback_state", STATE_IDLE))
		resolved_state = _resolve_state(fallback_state)
		state_definition = _get_state_definition(resolved_state)

	_current_state = resolved_state

	var duration_seconds := float(state_definition.get("duration_seconds", 0.0))
	if override_duration_seconds >= 0.0:
		duration_seconds = override_duration_seconds

	_schedule_auto_return(str(state_definition.get("auto_return_state", "")), duration_seconds)
	state_changed.emit(resolved_state, state_definition.duplicate(true))
	return true


func _resolve_state(next_state: String) -> String:
	var safe_state := next_state.strip_edges()
	if safe_state.is_empty():
		return STATE_IDLE
	if not STATE_DEFINITIONS.has(safe_state):
		return STATE_IDLE
	if _is_available_state(safe_state):
		return safe_state
	return STATE_IDLE


func _is_available_state(state_name: String) -> bool:
	if state_name == STATE_DRAG:
		return true
	if _available_states.is_empty():
		return true
	if _available_states.has(state_name):
		return true
	if _local_available_states.has(state_name):
		return true
	return false


func _is_local_state(state_name: String) -> bool:
	return (
		state_name == STATE_FOCUS
		or state_name == STATE_ANNOYED
		or state_name == STATE_REST
		or state_name == STATE_DRAG
	)


func _clear_held_local_state() -> void:
	_held_local_state = ""


func _clear_local_state_tracking() -> void:
	_resume_state_after_local = ""
	_held_local_state = ""


func _consume_local_resume_state() -> String:
	var resume_state := _resume_state_after_local
	_clear_local_state_tracking()
	if resume_state.strip_edges().is_empty():
		return STATE_IDLE
	return resume_state


func _get_state_definition(state_name: String) -> Dictionary:
	return STATE_DEFINITIONS.get(state_name, STATE_DEFINITIONS[STATE_IDLE])


func _schedule_auto_return(target_state: String, duration_seconds: float) -> void:
	_pending_auto_return_state = target_state.strip_edges()
	_auto_return_timer.stop()

	if _pending_auto_return_state.is_empty() or duration_seconds <= 0.0:
		return

	_auto_return_timer.start(duration_seconds)


func _on_auto_return_timeout() -> void:
	if _pending_auto_return_state.is_empty():
		return

	if _is_local_state(_current_state) and not _resume_state_after_local.is_empty():
		var resume_state := _consume_local_resume_state()
		transition_to(resume_state, "local_auto_return")
		return

	var target_state := _pending_auto_return_state
	_pending_auto_return_state = ""
	transition_to(target_state, "auto_return")
