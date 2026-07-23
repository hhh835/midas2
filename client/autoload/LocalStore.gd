extends Node

## 只保存桌宠位置，不保存账户、成长或其他产品数据。

const SETTINGS_PATH := "user://client_settings.cfg"
const WINDOW_SECTION := "window"
const WINDOW_POSITION_KEY := "pet_position"

var _loaded := false
var _has_window_position := false
var _window_position := Vector2i.ZERO


func has_window_position() -> bool:
	_ensure_loaded()
	return _has_window_position


func remember_window_position(position: Vector2i) -> void:
	_ensure_loaded()
	_window_position = position
	_has_window_position = true
	var config := ConfigFile.new()
	config.set_value(WINDOW_SECTION, WINDOW_POSITION_KEY, position)
	var save_result := config.save(SETTINGS_PATH)
	if save_result != OK:
		push_warning("无法保存桌宠位置：%s" % error_string(save_result))


func get_window_position() -> Vector2i:
	_ensure_loaded()
	return _window_position


func get_pet_click_through_lock() -> bool:
	return false


func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	var saved = config.get_value(WINDOW_SECTION, WINDOW_POSITION_KEY, null)
	if saved is Vector2i:
		_window_position = saved
		_has_window_position = true
