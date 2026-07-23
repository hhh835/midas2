extends Node

## 桌面悬浮宠物与聊天面板需要的最小共享状态。

signal chat_panel_open_changed(is_open: bool)

const DEFAULT_PET_NAME := "cherries"

var pet_state := "idle"
var available_pet_states: Array[String] = ["idle", "replying", "happy"]
var is_chat_panel_open := false
var desktop_pet_root: Control = null
var chat_panel: Control = null
var pet_window: Window = null


func register_scene_refs(pet_root: Control, panel: Control, shell_window: Window) -> void:
	desktop_pet_root = pet_root
	chat_panel = panel
	pet_window = shell_window


func set_chat_panel_open(is_open: bool) -> void:
	if is_chat_panel_open == is_open:
		return
	is_chat_panel_open = is_open
	chat_panel_open_changed.emit(is_open)


func sync_pet_state(next_state: String) -> void:
	pet_state = next_state


func get_pet_name() -> String:
	return DEFAULT_PET_NAME
