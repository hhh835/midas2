extends Node

## 主项目桌面悬浮窗口的中期裁剪版。

const PET_WINDOW_SIZE := Vector2i(360, 360)
const MENU_CHAT := 1
const MENU_WEATHER := 2
const MENU_IDLE := 10
const MENU_REPLYING := 11
const MENU_HAPPY := 12
const MENU_QUIT := 99

@onready var pet_window: Window = $PetWindow
@onready var desktop_pet_root: Control = $PetWindow/DesktopPetRoot
@onready var chat_panel: Control = $PetWindow/ChatPanel
@onready var weather_panel: Control = $PetWindow/WeatherPanel
@onready var pet_context_menu: PopupMenu = $PetWindow/PetContextMenu


func _ready() -> void:
	_configure_root_window()
	_configure_pet_window()
	_configure_context_menu()
	AppState.register_scene_refs(desktop_pet_root, chat_panel, pet_window)
	desktop_pet_root.chat_requested.connect(_show_chat)
	desktop_pet_root.context_menu_requested.connect(_show_context_menu)
	chat_panel.hide_panel(false)
	weather_panel.hide_panel(false)
	call_deferred("_show_initial_pet")


func _configure_root_window() -> void:
	var root_window := get_tree().root
	root_window.gui_embed_subwindows = false
	root_window.transparent_bg = true
	root_window.transparent = true
	root_window.borderless = true
	root_window.unfocusable = true
	root_window.unresizable = true
	get_viewport().transparent_bg = true
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))


func _configure_pet_window() -> void:
	pet_window.title = "Desktop Pet"
	pet_window.size = PET_WINDOW_SIZE
	pet_window.content_scale_size = PET_WINDOW_SIZE
	pet_window.transparent = true
	pet_window.transparent_bg = true
	pet_window.borderless = true
	pet_window.always_on_top = true
	pet_window.unresizable = true
	pet_window.unfocusable = false
	pet_window.force_native = true
	pet_window.transient = false
	pet_window.gui_embed_subwindows = false
	pet_window.close_requested.connect(get_tree().quit)
	desktop_pet_root.custom_minimum_size = Vector2(PET_WINDOW_SIZE)
	desktop_pet_root.size = Vector2(PET_WINDOW_SIZE)


func _configure_context_menu() -> void:
	pet_context_menu.add_item("聊天", MENU_CHAT)
	pet_context_menu.add_item("实时天气", MENU_WEATHER)
	pet_context_menu.add_separator()
	pet_context_menu.add_item("播放待机动作", MENU_IDLE)
	pet_context_menu.add_item("播放回复动作", MENU_REPLYING)
	pet_context_menu.add_item("播放开心动作", MENU_HAPPY)
	pet_context_menu.add_separator()
	pet_context_menu.add_item("退出 MIDAS", MENU_QUIT)
	pet_context_menu.id_pressed.connect(_on_context_menu_pressed)


func _show_initial_pet() -> void:
	if DisplayServer.get_name() != "headless":
		desktop_pet_root.begin_startup_animation_preparation()
	pet_window.visible = true
	pet_window.show()
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await desktop_pet_root.prepare_startup_animation_frames()
	desktop_pet_root.complete_startup_animation_preparation()


func _show_chat() -> void:
	weather_panel.hide_panel(false)
	chat_panel.show_panel()


func _show_weather() -> void:
	chat_panel.hide_panel(false)
	weather_panel.show_panel()


func _show_context_menu(screen_position: Vector2i) -> void:
	pet_context_menu.popup(Rect2i(screen_position, Vector2i.ZERO))


func _on_context_menu_pressed(id: int) -> void:
	match id:
		MENU_CHAT:
			_show_chat()
		MENU_WEATHER:
			_show_weather()
		MENU_IDLE:
			desktop_pet_root.preview_state("idle")
		MENU_REPLYING:
			desktop_pet_root.preview_state("replying")
		MENU_HAPPY:
			desktop_pet_root.preview_state("happy")
		MENU_QUIT:
			get_tree().quit()
