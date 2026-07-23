extends Control

## Animated pet presenter.
## Keeps the existing state-machine contract stable while upgrading the view
## layer from static sprite switching to lightweight procedural animation.

signal drag_animation_finished
signal frame_prewarm_finished
signal startup_frame_prewarm_ready
signal interaction_region_changed

const PRESENTATION_IDLE := "pose_idle"
const PRESENTATION_FOCUS := "pose_focus"
const PRESENTATION_REPLYING := "pose_replying"
const PRESENTATION_HAPPY := "pose_happy"
const PRESENTATION_SAD := "pose_sad"
const PRESENTATION_ANNOYED := "pose_annoyed"
const PRESENTATION_REST := "pose_rest"
const PRESENTATION_DRAG := "pose_drag"

const ACTION_FRAME_EXTENSIONS := [".png", ".webp"]
const ACTION_VIDEO_FRAMES_DIRECTORY := "res://resources/pet/video_frames"
const ACTION_VIDEO_FRAMES_METADATA_FILE := "metadata.json"
const DEFAULT_VIDEO_FRAME_DURATION := 1.0 / 30.0
const STARTUP_REQUIRED_ACTION_NAME := "idle"
const PREWARM_THREAD_BATCH_SIZE := 4

const SPRITE_PADDING := 24.0
const VISIBLE_REGION := Rect2(163, 141, 705, 830)
const INTERACTION_ALPHA_THRESHOLD := 0.08
const INTERACTION_POLYGON_ROW_COUNT := 56
const INTERACTION_POLYGON_COLUMN_COUNT := 96
const INTERACTION_POLYGON_PADDING := 4.0
const DEFAULT_ACTION_FRAME_DURATION := 0.24
const DRAG_ACTION_NAME := "drag"
const DRAG_HOLD_FRAME_NUMBER := 107
const DRAG_INTRO_FRAME_DURATION_SCALE := 0.25
const REST_ACTION_NAME := "rest"
const REST_PAUSE_FRAME_NUMBER := 72
const REPLYING_PROCESS_ACTION_NAME := "replying-process"
const WALKING_ACTION_NAME := "walking"
const WALKING_INTRO_START_FRAME_NUMBER := 1
const WALKING_INTRO_END_FRAME_NUMBER := 26
const WALKING_LOOP_START_FRAME_NUMBER := 26
const WALKING_LOOP_END_FRAME_NUMBER := 98
const WALKING_OUTRO_START_FRAME_NUMBER := 98
const WALKING_OUTRO_END_FRAME_NUMBER := 121
const PREWARM_ACTION_ORDER := [
	STARTUP_REQUIRED_ACTION_NAME,
	DRAG_ACTION_NAME,
	WALKING_ACTION_NAME,
	"happy",
	"stretch",
	"yawn",
	"lick",
	"replying",
	REPLYING_PROCESS_ACTION_NAME,
	"sad",
	"annoyed",
	"rest",
]
const ACTION_FRAME_DURATIONS := {
	"idle": [
		0.24,
		0.24,
		0.24,
		0.24,
		0.24,
		0.24,
		0.24,
		0.24,
		0.24,
		0.24,
	],
	"replying": [
		0.34,
		0.34,
		0.34,
		0.34,
		0.34,
		0.34,
	],
	"happy": [
		0.4,
		0.4,
		0.4,
		0.4,
		0.58,
		0.62,
	],
	"sad": [
		0.3,
		0.3,
		0.3,
		0.3,
		0.3,
		0.3,
	],
	"annoyed": [
		0.18,
		0.18,
		0.18,
		0.18,
		0.18,
		0.18,
	],
	"stretch": [
		0.3,
		0.24,
		0.2,
		0.3,
		0.34,
		0.24,
		0.2,
		0.24,
	],
	"yawn": [
		0.18,
		0.24,
		0.34,
		0.4,
		0.28,
		0.22,
	],
	"lick": [
		0.26,
		0.24,
		0.4,
		0.38,
		0.42,
		0.32,
	],
	"rest": [
		0.24,
		0.36,
		0.68,
		0.92,
		0.72,
		0.56,
	],
	"drag": [
		0.06,
		0.06,
		0.06,
		0.06,
		0.06,
		0.06,
		0.06,
		0.06,
	],
}

@onready var visual_root: Node2D = $VisualRoot
@onready var sprite: Sprite2D = $VisualRoot/Sprite
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _current_state := "idle"
var _current_presentation_id := PRESENTATION_IDLE
var _state_tween: Tween = null
var _action_tween: Tween = null
var _walk_loop_active := false
var _active_action_frames: Array = []
var _video_frames_cache: Dictionary = {}
var _current_action_visible_size := VISIBLE_REGION.size
var _current_action_center_offset := Vector2.ZERO
var _drag_animation_active := false
var _drag_hold_active := false
var _drag_frame_index := -1
var _restore_after_drag_finish := true
var _replying_frame_index := -1
var _replying_hold_active := false
var _replying_tail_active := false
var _replying_process_loop_active := false
var _pending_state_after_replying_tail: Dictionary = {}
var _queued_interaction_action_after_replying_tail := ""
var _rest_frame_index := -1
var _rest_hold_active := false
var _rest_tail_active := false
var _pending_state_after_rest_tail: Dictionary = {}
var _queued_interaction_action_after_rest_tail := ""
var _prewarm_started := false
var _prewarm_finished := false
var _startup_frame_prewarm_ready := false
var _loading_spinner_active := false
var _loading_spinner_angle := 0.0
var _texture_alpha_image_cache: Dictionary = {}
var _texture_interaction_polygon_cache: Dictionary = {}
var _is_disposing := false


func _ready() -> void:
	resized.connect(_on_resized)
	set_process(false)


func _exit_tree() -> void:
	dispose_for_quit()


func dispose_for_quit() -> void:
	if _is_disposing:
		return
	_is_disposing = true
	if resized.is_connected(_on_resized):
		resized.disconnect(_on_resized)
	_stop_state_tween()
	_stop_action_tween()
	_clear_drag_animation_state()
	_clear_replying_playback_state()
	_clear_rest_playback_state()
	_pending_state_after_replying_tail.clear()
	_pending_state_after_rest_tail.clear()
	_queued_interaction_action_after_replying_tail = ""
	_queued_interaction_action_after_rest_tail = ""
	_active_action_frames.clear()
	_video_frames_cache.clear()
	_texture_alpha_image_cache.clear()
	_texture_interaction_polygon_cache.clear()
	if sprite != null:
		sprite.texture = null
		sprite.region_enabled = false
	if visual_root != null:
		visual_root.visible = false


func is_disposing_for_test() -> bool:
	return _is_disposing


func get_texture_cache_size_for_test() -> int:
	return (
		_video_frames_cache.size()
		+ _texture_alpha_image_cache.size()
		+ _texture_interaction_polygon_cache.size()
		+ _active_action_frames.size()
	)


func show_startup_loading() -> void:
	if _is_disposing:
		return
	_stop_state_tween()
	_stop_action_tween()
	if visual_root != null:
		visual_root.visible = false
	if sprite != null:
		sprite.visible = false
	_loading_spinner_active = true
	_loading_spinner_angle = 0.0
	set_process(true)
	queue_redraw()
	interaction_region_changed.emit()


func hide_startup_loading() -> void:
	if _is_disposing:
		return
	if not _loading_spinner_active:
		return

	_loading_spinner_active = false
	set_process(false)
	queue_redraw()
	interaction_region_changed.emit()


func _process(delta: float) -> void:
	if not _loading_spinner_active:
		return

	_loading_spinner_angle = fmod(_loading_spinner_angle + delta * 4.2, PI * 2.0)
	queue_redraw()


func _draw() -> void:
	if not _loading_spinner_active:
		return
	if size.x <= 0.0 or size.y <= 0.0:
		return

	var center: Vector2 = size * 0.5
	var radius: float = max(min(size.x, size.y) * 0.105, 16.0)
	var line_width: float = max(radius * 0.12, 3.0)
	var start_angle: float = _loading_spinner_angle
	var end_angle: float = start_angle + PI * 1.32
	var track_color := Color(0.0, 0.0, 0.0, 0.12)
	var active_color := Color(0.0, 0.0, 0.0, 0.82)

	draw_arc(center, radius, 0.0, PI * 2.0, 96, track_color, line_width, true)
	draw_arc(center, radius, start_angle, end_angle, 64, active_color, line_width, true)
	draw_circle(
		center + Vector2(cos(end_angle), sin(end_angle)) * radius,
		line_width * 0.5,
		active_color
	)


func wait_until_frames_prewarmed() -> void:
	if _is_disposing:
		return
	if _startup_frame_prewarm_ready:
		return

	_start_deferred_frame_prewarm()
	await startup_frame_prewarm_ready


func apply_state_presentation(state_name: String, state_definition: Dictionary) -> void:
	if _is_disposing:
		return
	var next_presentation_id := _resolve_presentation_id(state_definition)
	if _should_finish_replying_tail_before_state(state_name):
		_queue_state_after_replying_tail(state_name, state_definition)
		_play_replying_tail_to_pending_state()
		return
	if _replying_tail_active:
		_queue_state_after_replying_tail(state_name, state_definition)
		return
	if _should_finish_rest_tail_before_state(state_name):
		_queue_state_after_rest_tail(state_name, state_definition)
		_play_rest_tail_to_pending_state()
		return
	if _rest_tail_active:
		_queue_state_after_rest_tail(state_name, state_definition)
		return

	_apply_state_presentation_now(state_name, state_definition, next_presentation_id)


func _apply_state_presentation_now(
	state_name: String,
	state_definition: Dictionary,
	presentation_id: String
) -> void:
	var presentation_library := _get_presentation_library()
	_current_state = state_name
	_current_presentation_id = presentation_id
	if _drag_animation_active:
		return

	if _current_presentation_id != PRESENTATION_REPLYING:
		_clear_replying_playback_state()
	if _current_presentation_id != PRESENTATION_REST:
		_clear_rest_playback_state()

	hide_startup_loading()
	_show_sprite_visual()
	var presentation: Dictionary = presentation_library.get(
		_current_presentation_id,
		presentation_library[PRESENTATION_IDLE]
	)
	_apply_presentation_base_visual(presentation, _current_presentation_id)

	_stop_action_tween()
	_reset_visual_state()
	_update_sprite_layout()
	_play_state_animation(_current_presentation_id)


func play_idle_action(action_name: String) -> void:
	if _is_disposing:
		return
	if _loading_spinner_active or _current_state != "idle" or _drag_animation_active:
		return

	var safe_action := action_name.strip_edges()
	if safe_action.is_empty():
		return

	_stop_action_tween()
	_stop_state_tween()
	_show_sprite_visual()
	_reset_visual_state()
	_update_sprite_layout()

	if not _play_transient_video_action(safe_action):
		_restore_current_state_animation()


func play_interaction_action(action_name: String) -> void:
	if _is_disposing:
		return
	if _loading_spinner_active or _current_state == "drag" or _drag_animation_active:
		return

	var safe_action := action_name.strip_edges()
	if safe_action.is_empty():
		return
	if _replying_tail_active:
		_queued_interaction_action_after_replying_tail = safe_action
		return
	if _rest_tail_active:
		_queued_interaction_action_after_rest_tail = safe_action
		return

	_stop_action_tween()
	_stop_state_tween()
	_show_sprite_visual()
	_reset_visual_state()
	_update_sprite_layout()

	if not _play_transient_video_action(safe_action):
		_restore_current_state_animation()


func start_drag_animation() -> void:
	if _is_disposing:
		return
	if _loading_spinner_active:
		return

	var drag_frames := _get_prepared_video_frame_sequence(DRAG_ACTION_NAME)
	if drag_frames.is_empty():
		drag_animation_finished.emit()
		return

	if _drag_animation_active:
		return

	_drag_animation_active = true
	_drag_hold_active = false
	_drag_frame_index = 0
	_show_sprite_visual()
	_stop_action_tween()
	_stop_state_tween()
	_reset_visual_state()
	_set_drag_frame(drag_frames[0], 0)
	_update_sprite_layout()

	if drag_frames.size() <= 1:
		_drag_hold_active = true
		return

	_play_drag_to_hold_frame(drag_frames)


func finish_drag_animation(restore_when_finished: bool = true) -> void:
	if _is_disposing:
		return
	if _loading_spinner_active:
		return

	_restore_after_drag_finish = restore_when_finished
	if not _drag_animation_active:
		if not _restore_after_drag_finish:
			drag_animation_finished.emit()
		return

	var drag_frames := _get_prepared_video_frame_sequence(DRAG_ACTION_NAME)
	if drag_frames.is_empty():
		_clear_drag_animation_state()
		_finish_drag_animation_playback()
		return

	var start_index := clampi(_drag_frame_index, 0, drag_frames.size() - 1)
	_stop_action_tween()
	_drag_hold_active = false

	if start_index >= drag_frames.size() - 1:
		_clear_drag_animation_state()
		_finish_drag_animation_playback()
		return

	_action_tween = create_tween()
	for index in range(start_index + 1, drag_frames.size()):
		_queue_drag_frame(_action_tween, drag_frames[index], index)
	_action_tween.finished.connect(_on_drag_tail_finished)


func set_facing_right(facing_right: bool) -> void:
	if _is_disposing or sprite == null:
		return

	sprite.flip_h = facing_right
	_update_sprite_layout()
	interaction_region_changed.emit()


func play_walk_intro() -> float:
	if _is_disposing:
		return 0.0
	var frames := _get_prepared_video_frame_segment(
		WALKING_ACTION_NAME,
		WALKING_INTRO_START_FRAME_NUMBER,
		WALKING_INTRO_END_FRAME_NUMBER
	)
	if frames.is_empty():
		return 0.0

	_stop_state_tween()
	_stop_action_tween()
	_show_sprite_visual()
	_reset_visual_state()
	_update_sprite_layout()
	_action_tween = create_tween()
	_play_action_frames(frames)
	return _get_frames_total_duration(frames)


func play_walk_loop() -> void:
	if _is_disposing:
		return
	var frames := _get_prepared_video_frame_segment(
		WALKING_ACTION_NAME,
		WALKING_LOOP_START_FRAME_NUMBER,
		WALKING_LOOP_END_FRAME_NUMBER
	)
	if frames.is_empty():
		return

	_stop_state_tween()
	_stop_action_tween()
	_show_sprite_visual()
	_reset_visual_state()
	_update_sprite_layout()
	_action_tween = create_tween()
	_action_tween.set_loops()
	_play_action_frames(frames)
	_walk_loop_active = true


func is_walk_loop_playing() -> bool:
	return (
		_walk_loop_active
		and _action_tween != null
		and _action_tween.is_valid()
		and _action_tween.is_running()
	)


func finish_walk_outro() -> float:
	if _is_disposing:
		return 0.0
	var frames := _get_prepared_video_frame_segment(
		WALKING_ACTION_NAME,
		WALKING_OUTRO_START_FRAME_NUMBER,
		WALKING_OUTRO_END_FRAME_NUMBER
	)
	_stop_action_tween()
	_stop_state_tween()
	if frames.is_empty():
		_restore_current_state_animation()
		return 0.0

	_show_sprite_visual()
	_reset_visual_state()
	_update_sprite_layout()
	_action_tween = create_tween()
	_play_action_frames(frames)
	_action_tween.finished.connect(_restore_current_state_animation)
	return _get_frames_total_duration(frames)


func _resolve_presentation_id(state_definition: Dictionary) -> String:
	var presentation_library := _get_presentation_library()
	var presentation_id := str(state_definition.get("presentation_id", PRESENTATION_IDLE)).strip_edges()
	if presentation_id.is_empty():
		return PRESENTATION_IDLE
	if not presentation_library.has(presentation_id):
		return PRESENTATION_IDLE
	return presentation_id


func _play_state_animation(presentation_id: String) -> void:
	_stop_state_tween()

	if presentation_id == PRESENTATION_DRAG:
		start_drag_animation()
		return
	_play_state_video(presentation_id)


func _restore_current_state_animation() -> void:
	if _is_disposing:
		return
	if _drag_animation_active:
		return

	var presentation_library := _get_presentation_library()
	_show_sprite_visual()
	_action_tween = null
	_active_action_frames.clear()

	var presentation: Dictionary = presentation_library.get(
		_current_presentation_id,
		presentation_library[PRESENTATION_IDLE]
	)
	_apply_presentation_base_visual(presentation, _current_presentation_id)
	_reset_visual_state()
	_update_sprite_layout()
	_play_state_animation(_current_presentation_id)


func _reset_visual_state() -> void:
	if _is_disposing:
		return
	visual_root.rotation_degrees = 0.0
	visual_root.scale = Vector2.ONE
	if size.x > 0.0 and size.y > 0.0:
		visual_root.position = size / 2.0


func _stop_state_tween() -> void:
	if _state_tween != null:
		_state_tween.kill()
		_state_tween = null


func _stop_action_tween() -> void:
	_walk_loop_active = false
	if _action_tween != null:
		_action_tween.kill()
		_action_tween = null
	_active_action_frames.clear()


func _show_sprite_visual() -> void:
	if _is_disposing:
		return
	if visual_root != null:
		visual_root.visible = true
	if sprite != null:
		sprite.visible = true


func _update_sprite_layout() -> void:
	if _is_disposing or sprite == null or sprite.texture == null:
		return
	if size.x <= 0.0 or size.y <= 0.0:
		return

	var available_size: Vector2 = Vector2(
		max(size.x - SPRITE_PADDING * 2.0, 1.0),
		max(size.y - SPRITE_PADDING * 2.0, 1.0)
	)
	var texture_size: Vector2 = VISIBLE_REGION.size
	if not sprite.region_enabled and sprite.texture != null:
		texture_size = _current_action_visible_size
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return

	var scale_factor: float = min(available_size.x / texture_size.x, available_size.y / texture_size.y)
	visual_root.position = size / 2.0
	sprite.position = -_current_action_center_offset * scale_factor
	sprite.scale = Vector2.ONE * scale_factor


func _on_resized() -> void:
	if _is_disposing:
		return
	_update_sprite_layout()
	interaction_region_changed.emit()


func is_interaction_point_opaque(parent_local_position: Vector2) -> bool:
	if _is_disposing:
		return false
	if _loading_spinner_active:
		return false
	if visual_root == null or sprite == null:
		return false
	if not visual_root.visible or not sprite.visible or sprite.texture == null:
		return false

	var parent_canvas := get_parent() as CanvasItem
	if parent_canvas == null:
		return false

	var global_point: Vector2 = parent_canvas.get_global_transform() * parent_local_position
	var texture_position := _get_sprite_texture_position(global_point)
	if texture_position.x < 0.0 or texture_position.y < 0.0:
		return false

	var alpha_image := _get_texture_alpha_image(sprite.texture)
	if alpha_image == null or alpha_image.is_empty():
		return false

	var pixel := Vector2i(floori(texture_position.x), floori(texture_position.y))
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= alpha_image.get_width() or pixel.y >= alpha_image.get_height():
		return false

	return alpha_image.get_pixelv(pixel).a * sprite.modulate.a > INTERACTION_ALPHA_THRESHOLD


func get_interaction_polygon_points() -> PackedVector2Array:
	if _is_disposing:
		return PackedVector2Array()
	if _loading_spinner_active:
		return PackedVector2Array()
	if visual_root == null or sprite == null:
		return PackedVector2Array()
	if not visual_root.visible or not sprite.visible or sprite.texture == null:
		return PackedVector2Array()

	var texture_polygon := _get_texture_interaction_polygon(sprite.texture)
	if texture_polygon.size() < 3:
		return PackedVector2Array()

	var parent_polygon := PackedVector2Array()
	for texture_point in texture_polygon:
		parent_polygon.append(_get_texture_parent_position(texture_point))
	return parent_polygon


func _get_sprite_texture_position(global_point: Vector2) -> Vector2:
	var texture := sprite.texture
	var draw_size := texture.get_size()
	var local_position: Vector2 = sprite.get_global_transform().affine_inverse() * global_point

	if sprite.region_enabled:
		draw_size = sprite.region_rect.size

	if sprite.centered:
		local_position += draw_size * 0.5

	if sprite.flip_h:
		local_position.x = draw_size.x - local_position.x
	if sprite.flip_v:
		local_position.y = draw_size.y - local_position.y

	if sprite.region_enabled:
		local_position += sprite.region_rect.position

	return local_position


func _get_texture_parent_position(texture_position: Vector2) -> Vector2:
	var texture := sprite.texture
	var draw_size := texture.get_size()
	var local_position := texture_position

	if sprite.region_enabled:
		draw_size = sprite.region_rect.size
		local_position -= sprite.region_rect.position

	if sprite.flip_h:
		local_position.x = draw_size.x - local_position.x
	if sprite.flip_v:
		local_position.y = draw_size.y - local_position.y

	if sprite.centered:
		local_position -= draw_size * 0.5

	var parent_canvas := get_parent() as CanvasItem
	if parent_canvas == null:
		return Vector2.ZERO

	var global_position := sprite.get_global_transform() * local_position
	return parent_canvas.get_global_transform().affine_inverse() * global_position


func _get_texture_alpha_image(texture: Texture2D) -> Image:
	var cache_key := texture.resource_path
	if cache_key.is_empty():
		cache_key = str(texture.get_instance_id())

	var cached_image = _texture_alpha_image_cache.get(cache_key, null)
	if cached_image is Image:
		return cached_image

	var image := texture.get_image()
	if image == null:
		return null

	_texture_alpha_image_cache[cache_key] = image
	return image


func _get_texture_interaction_polygon(texture: Texture2D) -> PackedVector2Array:
	var alpha_image := _get_texture_alpha_image(texture)
	if alpha_image == null or alpha_image.is_empty():
		return PackedVector2Array()

	var texture_rect := Rect2(Vector2.ZERO, texture.get_size())
	if sprite.region_enabled:
		texture_rect = sprite.region_rect
	if texture_rect.size.x <= 0.0 or texture_rect.size.y <= 0.0:
		return PackedVector2Array()

	var cache_key := texture.resource_path
	if cache_key.is_empty():
		cache_key = str(texture.get_instance_id())
	cache_key = "%s|%s" % [cache_key, var_to_str(texture_rect)]

	var cached_polygon = _texture_interaction_polygon_cache.get(cache_key, null)
	if cached_polygon is PackedVector2Array:
		return cached_polygon

	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	var row_count := maxi(INTERACTION_POLYGON_ROW_COUNT, 2)
	var column_count := maxi(INTERACTION_POLYGON_COLUMN_COUNT, 2)

	for row_index in range(row_count):
		var row_ratio := float(row_index) / float(row_count - 1)
		var sample_y := texture_rect.position.y + row_ratio * texture_rect.size.y
		var pixel_y := clampi(roundi(sample_y), 0, alpha_image.get_height() - 1)
		var left_x := INF
		var right_x := -INF

		for column_index in range(column_count):
			var column_ratio := float(column_index) / float(column_count - 1)
			var sample_x := texture_rect.position.x + column_ratio * texture_rect.size.x
			var pixel_x := clampi(roundi(sample_x), 0, alpha_image.get_width() - 1)
			if alpha_image.get_pixel(pixel_x, pixel_y).a <= INTERACTION_ALPHA_THRESHOLD:
				continue
			left_x = min(left_x, float(pixel_x))
			right_x = max(right_x, float(pixel_x))

		if right_x < left_x:
			continue

		left_edge.append(Vector2(
			max(texture_rect.position.x, left_x - INTERACTION_POLYGON_PADDING),
			sample_y
		))
		right_edge.append(Vector2(
			min(texture_rect.end.x, right_x + INTERACTION_POLYGON_PADDING),
			sample_y
		))

	var polygon := PackedVector2Array()
	for point in left_edge:
		polygon.append(point)
	for index in range(right_edge.size() - 1, -1, -1):
		polygon.append(right_edge[index])

	if polygon.size() < 3:
		polygon = PackedVector2Array()

	_texture_interaction_polygon_cache[cache_key] = polygon
	return polygon


func _play_action_frames(frames: Array) -> void:
	if _is_disposing:
		return
	if frames.is_empty():
		return

	_active_action_frames = frames.duplicate()
	for frame_data in _active_action_frames:
		_queue_action_frame(_action_tween, frame_data)


func _start_deferred_frame_prewarm() -> void:
	if _is_disposing:
		return
	if _prewarm_started or _prewarm_finished:
		return

	_prewarm_started = true
	call_deferred("_prewarm_action_frames_deferred")


func _prewarm_action_frames_deferred() -> void:
	await get_tree().process_frame
	if _is_disposing:
		return
	if _loading_spinner_active and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		if _is_disposing:
			return

	for action_name in PREWARM_ACTION_ORDER:
		if _is_disposing:
			return
		await _prewarm_action_frames(str(action_name))
		if _is_disposing:
			return
		if str(action_name) == STARTUP_REQUIRED_ACTION_NAME:
			_mark_startup_frame_prewarm_ready()
		if (
			str(action_name) == STARTUP_REQUIRED_ACTION_NAME
			and _current_state == "idle"
			and not _drag_animation_active
			and _action_tween == null
			and not _loading_spinner_active
		):
			_restore_current_state_animation()
		await get_tree().process_frame

	_prewarm_finished = true
	_mark_startup_frame_prewarm_ready()
	frame_prewarm_finished.emit()


func _mark_startup_frame_prewarm_ready() -> void:
	if _is_disposing:
		return
	if _startup_frame_prewarm_ready:
		return

	_startup_frame_prewarm_ready = true
	startup_frame_prewarm_ready.emit()


func _prewarm_action_frames(action_name: String) -> void:
	if _is_disposing:
		return
	var safe_action := action_name.strip_edges().to_lower()
	if safe_action.is_empty():
		return

	var cached_frames = _video_frames_cache.get(safe_action, null)
	if cached_frames is Array and not cached_frames.is_empty():
		await get_tree().process_frame
		return

	var frame_paths := _discover_prepared_video_frame_paths(safe_action)
	if frame_paths.is_empty():
		await get_tree().process_frame
		return

	var frame_durations := _load_prepared_video_frame_durations(safe_action, frame_paths)
	var loaded_frames: Array = await _load_action_frames_incremental(
		frame_paths,
		frame_durations,
		Vector2.ZERO
	)
	if _is_disposing:
		return
	if not loaded_frames.is_empty():
		_video_frames_cache[safe_action] = loaded_frames
	await get_tree().process_frame


func _get_presentation_library() -> Dictionary:
	return {
		PRESENTATION_IDLE: {
			"modulate": Color(1.0, 1.0, 1.0, 1.0),
		},
		PRESENTATION_REPLYING: {
			"modulate": Color(1.0, 1.0, 1.0, 1.0),
		},
		PRESENTATION_FOCUS: {
			"modulate": Color(1.0, 1.0, 1.0, 1.0),
		},
		PRESENTATION_HAPPY: {
			"modulate": Color(1.0, 1.0, 1.0, 1.0),
		},
		PRESENTATION_SAD: {
			"modulate": Color(1.0, 1.0, 1.0, 1.0),
		},
		PRESENTATION_ANNOYED: {
			"modulate": Color(1.0, 0.9, 0.9, 1.0),
		},
		PRESENTATION_REST: {
			"modulate": Color(0.92, 0.95, 1.0, 1.0),
		},
		PRESENTATION_DRAG: {
			"modulate": Color(1.0, 1.0, 1.0, 1.0),
		},
	}


func _apply_presentation_base_visual(presentation: Dictionary, presentation_id: String) -> void:
	var sequence_name := _resolve_presentation_video_name(presentation_id)
	if presentation_id == PRESENTATION_DRAG:
		sequence_name = DRAG_ACTION_NAME
	if not sequence_name.is_empty():
		var sequence_frames := _get_prepared_video_frame_sequence(sequence_name)
		if not sequence_frames.is_empty():
			var first_frame: Dictionary = sequence_frames[0]
			sprite.texture = first_frame.get("texture", null)
			sprite.region_enabled = false
			_current_action_visible_size = first_frame.get("visible_size", VISIBLE_REGION.size)
			_current_action_center_offset = first_frame.get("center_offset", Vector2.ZERO)
			sprite.modulate = presentation.get("modulate", Color(1.0, 1.0, 1.0, 1.0))
			return

	sprite.texture = null
	sprite.region_enabled = false
	sprite.modulate = presentation.get("modulate", Color(1.0, 1.0, 1.0, 1.0))
	_current_action_visible_size = VISIBLE_REGION.size
	_current_action_center_offset = Vector2.ZERO


func _queue_action_frame(tween: Tween, frame_data: Dictionary) -> void:
	tween.tween_callback(func() -> void:
		if _is_disposing:
			return
		_set_action_frame(frame_data)
	)
	tween.tween_interval(float(frame_data.get("duration", DEFAULT_ACTION_FRAME_DURATION)))


func _queue_drag_frame(
	tween: Tween,
	frame_data: Dictionary,
	frame_index: int,
	duration_scale: float = 1.0
) -> void:
	tween.tween_callback(func() -> void:
		if _is_disposing:
			return
		_set_drag_frame(frame_data, frame_index)
	)
	tween.tween_interval(
		float(frame_data.get("duration", DEFAULT_ACTION_FRAME_DURATION)) * max(duration_scale, 0.001)
	)


func _set_drag_frame(frame_data: Dictionary, frame_index: int) -> void:
	_drag_frame_index = frame_index
	_set_action_frame(frame_data)


func _play_drag_to_hold_frame(drag_frames: Array) -> void:
	var start_index := clampi(_drag_frame_index + 1, 0, drag_frames.size() - 1)
	var hold_index := _find_action_frame_index_by_number(drag_frames, DRAG_HOLD_FRAME_NUMBER)
	if hold_index < start_index:
		_on_drag_hold_frame_reached()
		return

	_action_tween = create_tween()
	for index in range(start_index, hold_index + 1):
		_queue_drag_frame(_action_tween, drag_frames[index], index, DRAG_INTRO_FRAME_DURATION_SCALE)
	_action_tween.finished.connect(_on_drag_hold_frame_reached)


func _on_drag_hold_frame_reached() -> void:
	_action_tween = null
	if _is_disposing or not _drag_animation_active:
		return
	_drag_hold_active = true


func _find_action_frame_index_by_number(frames: Array, frame_number: int) -> int:
	var fallback_index := 0
	for index in range(frames.size()):
		var frame_data: Dictionary = frames[index]
		var current_number := int(frame_data.get("frame_number", index + 1))
		if current_number == frame_number:
			return index
		if current_number < frame_number:
			fallback_index = index
	return fallback_index


func _on_drag_tail_finished() -> void:
	if _is_disposing:
		return
	_clear_drag_animation_state()
	_finish_drag_animation_playback()


func _clear_drag_animation_state() -> void:
	_drag_animation_active = false
	_drag_hold_active = false
	_drag_frame_index = -1


func _finish_drag_animation_playback() -> void:
	if _restore_after_drag_finish:
		_restore_current_state_animation()
		return

	drag_animation_finished.emit()


func _set_action_frame(frame_data: Dictionary) -> void:
	if _is_disposing:
		return
	var frame_texture: Texture2D = frame_data.get("texture", null)
	if frame_texture == null:
		return

	_show_sprite_visual()
	sprite.texture = frame_texture
	sprite.region_enabled = false
	_current_action_visible_size = frame_data.get("visible_size", VISIBLE_REGION.size)
	_current_action_center_offset = frame_data.get("center_offset", Vector2.ZERO)
	_update_sprite_layout()
	interaction_region_changed.emit()


func _play_state_video(presentation_id: String) -> bool:
	var video_name := _resolve_presentation_video_name(presentation_id)
	if video_name.is_empty():
		return false
	if presentation_id == PRESENTATION_REPLYING:
		return _play_replying_hold_animation(video_name)
	if presentation_id == PRESENTATION_REST:
		return _play_rest_hold_animation(video_name)
	return _play_prepared_video_frames(video_name, true)


func _play_transient_video_action(action_name: String) -> bool:
	return _play_prepared_video_frames(action_name, false)


func _play_prepared_video_frames(video_name: String, should_loop: bool) -> bool:
	if _is_disposing:
		return false
	var frames := _get_prepared_video_frame_sequence(video_name)
	if frames.is_empty():
		return false

	_show_sprite_visual()
	if should_loop:
		_state_tween = create_tween()
		_state_tween.set_loops()
		for frame_data in frames:
			_queue_action_frame(_state_tween, frame_data)
	else:
		_action_tween = create_tween()
		_play_action_frames(frames)
		_action_tween.finished.connect(_restore_current_state_animation)
	return true


func _play_replying_hold_animation(video_name: String) -> bool:
	if _is_disposing:
		return false
	var frames := _get_prepared_video_frame_sequence(video_name)
	if frames.is_empty():
		return false

	_clear_replying_playback_state()
	_show_sprite_visual()
	_state_tween = create_tween()
	var pause_index := frames.size() - 1
	for index in range(0, pause_index + 1):
		_queue_replying_frame(_state_tween, frames[index], index)
	_state_tween.finished.connect(_on_replying_hold_frame_reached)
	return true


func _queue_replying_frame(tween: Tween, frame_data: Dictionary, frame_index: int) -> void:
	tween.tween_callback(func() -> void:
		if _is_disposing:
			return
		_set_replying_frame(frame_data, frame_index)
	)
	tween.tween_interval(float(frame_data.get("duration", DEFAULT_ACTION_FRAME_DURATION)))


func _set_replying_frame(frame_data: Dictionary, frame_index: int) -> void:
	_replying_frame_index = frame_index
	_set_action_frame(frame_data)


func _on_replying_hold_frame_reached() -> void:
	_state_tween = null
	if _is_disposing or _current_presentation_id != PRESENTATION_REPLYING or _replying_tail_active:
		return
	_replying_hold_active = true
	_play_replying_process_loop()


func _play_replying_process_loop() -> void:
	if _is_disposing:
		return
	var process_frames := _get_prepared_video_frame_sequence(REPLYING_PROCESS_ACTION_NAME)
	if process_frames.is_empty():
		_replying_process_loop_active = false
		return

	_replying_process_loop_active = true
	_state_tween = create_tween()
	_state_tween.set_loops()
	_active_action_frames = process_frames.duplicate()
	for frame_data in _active_action_frames:
		_queue_action_frame(_state_tween, frame_data)


func _should_finish_replying_tail_before_state(next_state: String) -> bool:
	if _replying_tail_active:
		return false
	if _current_presentation_id != PRESENTATION_REPLYING:
		return false
	if next_state.strip_edges() == _current_state:
		return false
	return _replying_frame_index >= 0 or _replying_hold_active


func _queue_state_after_replying_tail(state_name: String, state_definition: Dictionary) -> void:
	_pending_state_after_replying_tail = {
		"state_name": state_name,
		"state_definition": state_definition.duplicate(true),
		"presentation_id": _resolve_presentation_id(state_definition),
	}


func _play_replying_tail_to_pending_state() -> void:
	if _is_disposing:
		return
	var frames := _get_prepared_video_frame_sequence("replying")
	if frames.is_empty():
		_finish_replying_tail_to_pending_state()
		return

	_replying_tail_active = true
	_replying_hold_active = false
	var was_process_loop_active := _replying_process_loop_active
	_replying_process_loop_active = false
	_stop_state_tween()
	_stop_action_tween()
	_show_sprite_visual()

	var reverse_skip_current_frame := 0 if was_process_loop_active else 1
	var start_index := clampi(_replying_frame_index - reverse_skip_current_frame, -1, frames.size() - 1)
	if start_index < 0:
		_finish_replying_tail_to_pending_state()
		return

	_action_tween = create_tween()
	for index in range(start_index, -1, -1):
		_queue_replying_frame(_action_tween, frames[index], index)
	_action_tween.finished.connect(_finish_replying_tail_to_pending_state)


func _finish_replying_tail_to_pending_state() -> void:
	if _is_disposing:
		return
	var pending_state := _pending_state_after_replying_tail.duplicate(true)
	var queued_action := _queued_interaction_action_after_replying_tail
	_action_tween = null
	_pending_state_after_replying_tail.clear()
	_queued_interaction_action_after_replying_tail = ""
	_clear_replying_playback_state()

	if not pending_state.is_empty():
		_apply_state_presentation_now(
			str(pending_state.get("state_name", "idle")),
			pending_state.get("state_definition", {"presentation_id": PRESENTATION_IDLE}),
			str(pending_state.get("presentation_id", PRESENTATION_IDLE))
		)
	if not queued_action.is_empty():
		play_interaction_action(queued_action)


func _clear_replying_playback_state() -> void:
	_replying_frame_index = -1
	_replying_hold_active = false
	_replying_tail_active = false
	_replying_process_loop_active = false


func _play_rest_hold_animation(video_name: String) -> bool:
	if _is_disposing:
		return false
	var frames := _get_prepared_video_frame_sequence(video_name)
	if frames.is_empty():
		return false

	_clear_rest_playback_state()
	_show_sprite_visual()
	_state_tween = create_tween()
	var pause_index := _find_action_frame_index_by_number(frames, REST_PAUSE_FRAME_NUMBER)
	for index in range(0, pause_index + 1):
		_queue_rest_frame(_state_tween, frames[index], index)
	_state_tween.finished.connect(_on_rest_hold_frame_reached)
	return true


func _queue_rest_frame(tween: Tween, frame_data: Dictionary, frame_index: int) -> void:
	tween.tween_callback(func() -> void:
		if _is_disposing:
			return
		_set_rest_frame(frame_data, frame_index)
	)
	tween.tween_interval(float(frame_data.get("duration", DEFAULT_ACTION_FRAME_DURATION)))


func _set_rest_frame(frame_data: Dictionary, frame_index: int) -> void:
	_rest_frame_index = frame_index
	_set_action_frame(frame_data)


func _on_rest_hold_frame_reached() -> void:
	_state_tween = null
	if _is_disposing or _current_presentation_id != PRESENTATION_REST or _rest_tail_active:
		return
	_rest_hold_active = true


func _should_finish_rest_tail_before_state(next_state: String) -> bool:
	if _rest_tail_active:
		return false
	if _current_presentation_id != PRESENTATION_REST:
		return false
	if next_state.strip_edges() == _current_state:
		return false
	return _rest_frame_index >= 0 or _rest_hold_active


func _queue_state_after_rest_tail(state_name: String, state_definition: Dictionary) -> void:
	_pending_state_after_rest_tail = {
		"state_name": state_name,
		"state_definition": state_definition.duplicate(true),
		"presentation_id": _resolve_presentation_id(state_definition),
	}


func _play_rest_tail_to_pending_state() -> void:
	if _is_disposing:
		return
	var frames := _get_prepared_video_frame_sequence(REST_ACTION_NAME)
	if frames.is_empty():
		_finish_rest_tail_to_pending_state()
		return

	_rest_tail_active = true
	_rest_hold_active = false
	_stop_state_tween()
	_stop_action_tween()
	_show_sprite_visual()

	var start_index := clampi(_rest_frame_index + 1, 0, frames.size())
	if start_index >= frames.size():
		_finish_rest_tail_to_pending_state()
		return

	_action_tween = create_tween()
	for index in range(start_index, frames.size()):
		_queue_rest_frame(_action_tween, frames[index], index)
	_action_tween.finished.connect(_finish_rest_tail_to_pending_state)


func _finish_rest_tail_to_pending_state() -> void:
	if _is_disposing:
		return
	var pending_state := _pending_state_after_rest_tail.duplicate(true)
	var queued_action := _queued_interaction_action_after_rest_tail
	_action_tween = null
	_pending_state_after_rest_tail.clear()
	_queued_interaction_action_after_rest_tail = ""
	_clear_rest_playback_state()

	if not pending_state.is_empty():
		_apply_state_presentation_now(
			str(pending_state.get("state_name", "idle")),
			pending_state.get("state_definition", {"presentation_id": PRESENTATION_IDLE}),
			str(pending_state.get("presentation_id", PRESENTATION_IDLE))
		)
	if not queued_action.is_empty():
		play_interaction_action(queued_action)


func _clear_rest_playback_state() -> void:
	_rest_frame_index = -1
	_rest_hold_active = false
	_rest_tail_active = false


func _get_prepared_video_frame_sequence(video_name: String) -> Array:
	if _is_disposing:
		return []
	var safe_video_name := _normalize_video_name(video_name)
	if safe_video_name.is_empty():
		return []

	var cached_frames = _video_frames_cache.get(safe_video_name, null)
	if cached_frames is Array and not cached_frames.is_empty():
		return cached_frames

	var frame_paths := _discover_prepared_video_frame_paths(safe_video_name)
	if frame_paths.is_empty():
		return []

	var frame_durations := _load_prepared_video_frame_durations(safe_video_name, frame_paths)
	var loaded_frames := _load_action_frames(frame_paths, frame_durations, Vector2.ZERO)
	if _is_disposing or loaded_frames.is_empty():
		return []

	_video_frames_cache[safe_video_name] = loaded_frames
	return loaded_frames


func _get_prepared_video_frame_segment(
	video_name: String,
	start_frame_number: int,
	end_frame_number: int
) -> Array:
	var frames := _get_prepared_video_frame_sequence(video_name)
	if frames.is_empty():
		return []

	var segment: Array = []
	for frame_data in frames:
		var frame_number := int(frame_data.get("frame_number", 0))
		if frame_number < start_frame_number or frame_number > end_frame_number:
			continue
		segment.append(frame_data)
	return segment


func _get_frames_total_duration(frames: Array) -> float:
	var total_duration := 0.0
	for frame_data in frames:
		total_duration += float(frame_data.get("duration", DEFAULT_ACTION_FRAME_DURATION))
	return total_duration


func _discover_prepared_video_frame_paths(video_name: String) -> Array:
	var directory_path := "%s/%s" % [ACTION_VIDEO_FRAMES_DIRECTORY, video_name]
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return []

	var prefix := "%s_" % video_name
	var frame_names: Array[String] = []
	for file_name in directory.get_files():
		var normalized_name := str(file_name).to_lower()
		if not normalized_name.begins_with(prefix):
			continue
		if not _has_supported_action_frame_extension(normalized_name):
			continue
		frame_names.append(str(file_name))

	frame_names.sort()

	var frame_paths: Array = []
	for frame_name in frame_names:
		frame_paths.append("%s/%s" % [directory_path, frame_name])
	return frame_paths


func _load_prepared_video_frame_durations(video_name: String, frame_paths: Array) -> Array:
	var frame_duration := DEFAULT_VIDEO_FRAME_DURATION
	var has_metadata_duration := false
	var frame_hold_counts := {}
	var metadata_path := "%s/%s/%s" % [
		ACTION_VIDEO_FRAMES_DIRECTORY,
		video_name,
		ACTION_VIDEO_FRAMES_METADATA_FILE,
	]
	if FileAccess.file_exists(metadata_path):
		var metadata_file := FileAccess.open(metadata_path, FileAccess.READ)
		if metadata_file != null:
			var parsed = JSON.parse_string(metadata_file.get_as_text())
			if parsed is Dictionary:
				var metadata_duration = parsed.get("frameDuration", frame_duration)
				if metadata_duration is int or metadata_duration is float:
					frame_duration = max(float(metadata_duration), 0.001)
					has_metadata_duration = true
				var metadata_hold_counts = parsed.get("frameHoldCounts", {})
				if metadata_hold_counts is Dictionary:
					frame_hold_counts = metadata_hold_counts

	var durations: Array = []
	for _index in range(max(frame_paths.size(), 0)):
		if has_metadata_duration:
			var hold_count := 1.0
			if not frame_hold_counts.is_empty():
				var frame_number := _extract_frame_number(str(frame_paths[_index]), _index)
				var hold_value = frame_hold_counts.get(str(frame_number), frame_hold_counts.get(frame_number, 1))
				if hold_value is int or hold_value is float:
					hold_count = max(float(hold_value), 0.001)
			durations.append(frame_duration * hold_count)
		else:
			durations.append(_resolve_action_frame_duration(
				ACTION_FRAME_DURATIONS.get(video_name, []),
				_index,
				frame_duration
			))
	return durations


func _normalize_video_name(video_name: String) -> String:
	var safe_video_name := video_name.strip_edges().to_lower()
	if safe_video_name.is_empty():
		return ""
	if safe_video_name.contains("/") or safe_video_name.contains("\\") or safe_video_name.contains(".."):
		return ""
	return safe_video_name


func _resolve_presentation_video_name(presentation_id: String) -> String:
	match presentation_id:
		PRESENTATION_IDLE:
			return "idle"
		PRESENTATION_REPLYING:
			return "replying"
		PRESENTATION_FOCUS:
			return "idle"
		PRESENTATION_HAPPY:
			return "happy"
		PRESENTATION_SAD:
			return "sad"
		PRESENTATION_ANNOYED:
			return "annoyed"
		PRESENTATION_REST:
			return "rest"
		_:
			return ""


func _load_action_frames(
	frame_paths: Array,
	frame_durations: Array = [],
	visible_size_override: Vector2 = VISIBLE_REGION.size
) -> Array:
	var frames: Array = []

	for index in range(frame_paths.size()):
		if _is_disposing:
			return []
		var frame_data := _load_action_frame(
			str(frame_paths[index]),
			frame_durations,
			index,
			visible_size_override
		)
		if not frame_data.is_empty():
			frames.append(frame_data)
	return frames


func _load_action_frames_incremental(
	frame_paths: Array,
	frame_durations: Array = [],
	visible_size_override: Vector2 = VISIBLE_REGION.size
) -> Array:
	var frames: Array = []
	var batch_size: int = maxi(PREWARM_THREAD_BATCH_SIZE, 1)

	for batch_start in range(0, frame_paths.size(), batch_size):
		if _is_disposing:
			return []
		var requested_paths: Array[String] = []
		var batch_end: int = mini(batch_start + batch_size, frame_paths.size())
		for index in range(batch_start, batch_end):
			if _is_disposing:
				return []
			var resource_path := str(frame_paths[index])
			var request_error: Error = ResourceLoader.load_threaded_request(
				resource_path,
				"Texture2D",
				false,
				ResourceLoader.CACHE_MODE_IGNORE
			)
			if request_error == OK:
				requested_paths.append(resource_path)
				continue

			var texture := _load_imported_texture(resource_path)
			if texture == null:
				continue

			var frame_data := _make_action_frame(
				texture,
				resource_path,
				frame_durations,
				index,
				visible_size_override
			)
			if not frame_data.is_empty():
				frames.append(frame_data)

		while _has_threaded_loads_in_progress(requested_paths):
			await get_tree().process_frame
			if _is_disposing:
				return []

		for resource_path in requested_paths:
			if _is_disposing:
				return []
			var texture := _get_threaded_texture(resource_path)
			if texture == null:
				continue

			var index := frame_paths.find(resource_path)
			if index < 0:
				continue

			var frame_data := _make_action_frame(
				texture,
				resource_path,
				frame_durations,
				index,
				visible_size_override
			)
			if not frame_data.is_empty():
				frames.append(frame_data)

		await get_tree().process_frame
		if _is_disposing:
			return []

	frames.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return int(left.get("frame_number", 0)) < int(right.get("frame_number", 0))
	)
	return frames


func _has_threaded_loads_in_progress(resource_paths: Array[String]) -> bool:
	for resource_path in resource_paths:
		if ResourceLoader.load_threaded_get_status(resource_path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return true
	return false


func _get_threaded_texture(resource_path: String) -> Texture2D:
	if _is_disposing:
		return null
	var status := ResourceLoader.load_threaded_get_status(resource_path)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		if status == ResourceLoader.THREAD_LOAD_FAILED:
			push_warning("Failed to load imported texture resource: %s" % resource_path)
		return null

	var resource := ResourceLoader.load_threaded_get(resource_path)
	if not (resource is Texture2D):
		push_warning("Failed to load imported texture resource: %s" % resource_path)
		return null

	return resource as Texture2D


func _load_action_frame(
	frame_path: String,
	frame_durations: Array,
	index: int,
	visible_size_override: Vector2 = VISIBLE_REGION.size
) -> Dictionary:
	if _is_disposing:
		return {}
	var texture := _load_imported_texture(frame_path)
	if texture == null:
		return {}

	return _make_action_frame(texture, frame_path, frame_durations, index, visible_size_override)


func _make_action_frame(
	texture: Texture2D,
	frame_path: String,
	frame_durations: Array,
	index: int,
	visible_size_override: Vector2 = VISIBLE_REGION.size
) -> Dictionary:
	if _is_disposing:
		return {}
	var visible_size := visible_size_override
	if visible_size.x <= 0.0 or visible_size.y <= 0.0:
		visible_size = texture.get_size()

	return {
		"texture": texture,
		"visible_size": visible_size,
		"center_offset": Vector2.ZERO,
		"duration": _resolve_action_frame_duration(frame_durations, index),
		"frame_number": _extract_frame_number(frame_path, index),
	}


func _load_imported_texture(resource_path: String) -> Texture2D:
	if _is_disposing:
		return null
	var resource := ResourceLoader.load(resource_path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE)
	if not (resource is Texture2D):
		push_warning("Failed to load imported texture resource: %s" % resource_path)
		return null

	return resource as Texture2D


func _extract_frame_number(frame_path: String, fallback_index: int) -> int:
	var frame_name := frame_path.get_file().get_basename()
	var parts := frame_name.split("_")
	if parts.size() <= 1:
		return fallback_index + 1

	var suffix := str(parts[parts.size() - 1])
	if suffix.is_valid_int():
		return int(suffix)
	return fallback_index + 1


func _has_supported_action_frame_extension(file_name: String) -> bool:
	for extension in ACTION_FRAME_EXTENSIONS:
		if file_name.ends_with(extension):
			return true
	return false


func _resolve_action_frame_duration(
	frame_durations: Array,
	index: int,
	default_duration: float = DEFAULT_ACTION_FRAME_DURATION
) -> float:
	if frame_durations.is_empty():
		return default_duration
	return float(frame_durations[min(index, frame_durations.size() - 1)])
