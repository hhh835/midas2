extends RefCounted

const COLOR_BG := Color8(252, 249, 248)
const COLOR_PANEL := Color8(255, 253, 248)
const COLOR_PANEL_CLEAN := Color8(255, 255, 255)
const COLOR_PANEL_ALT := Color8(241, 238, 230)
const COLOR_PANEL_STRONG := Color8(228, 223, 214)
const COLOR_ACCENT := Color8(47, 107, 79)
const COLOR_ACCENT_DARK := Color8(31, 78, 57)
const COLOR_ACCENT_SOFT := Color8(225, 233, 224)
const COLOR_ACTION := Color8(20, 56, 32)
const COLOR_ACTION_HOVER := Color8(25, 68, 40)
const COLOR_ACTION_PRESSED := Color8(15, 45, 27)
const COLOR_ACTION_DEEP := Color8(3, 34, 16)
const COLOR_ACTION_DEEP_HOVER := Color8(14, 57, 31)
const COLOR_ACTION_DEEP_PRESSED := Color8(1, 27, 13)
const COLOR_TEXT := Color8(30, 36, 31)
const COLOR_MUTED := Color8(88, 100, 92)
const COLOR_SUBTLE := Color8(115, 128, 119)
const COLOR_ERROR := Color8(185, 74, 72)
const COLOR_SUCCESS := Color8(46, 118, 82)
const COLOR_WARNING := Color8(155, 106, 29)
const COLOR_WARNING_SOFT := Color8(247, 235, 210)
const COLOR_DOCUMENT := Color8(101, 78, 139)
const COLOR_DOCUMENT_SOFT := Color8(235, 229, 244)
const COLOR_WEATHER := Color8(34, 113, 126)
const COLOR_WEATHER_SOFT := Color8(224, 241, 242)
const COLOR_FOLDER := Color8(47, 107, 79)
const COLOR_FOLDER_SOFT := Color8(221, 235, 226)
const COLOR_TEXT_SKILL := Color8(156, 64, 44)
const COLOR_TEXT_SKILL_SOFT := Color8(247, 222, 212)
const COLOR_SIDEBAR := Color8(254, 252, 252)
const COLOR_SIDEBAR_SOFT := Color8(225, 233, 224)
const COLOR_SIDEBAR_SCREENSHOT := Color8(254, 252, 252)
const COLOR_SIDEBAR_DIVIDER := Color8(238, 234, 233)
const COLOR_SIDEBAR_HOVER := Color8(205, 226, 212)
const COLOR_SIDEBAR_ACTIVE := Color8(231, 231, 229)
const COLOR_SIDEBAR_INK := Color8(23, 51, 33)
const COLOR_SIDEBAR_ICON := Color8(78, 85, 79)
const COLOR_SIDEBAR_MUTED := Color8(104, 106, 102)
const COLOR_SIDEBAR_AVATAR := Color8(236, 236, 234)
const COLOR_SURFACE_BORDER := Color8(216, 211, 200)
const COLOR_SURFACE_BORDER_SOFT := Color8(235, 231, 226)
const COLOR_COMPANION_PINK := Color8(214, 110, 75)
const COLOR_COMPANION_PINK_SOFT := Color8(247, 222, 212)
const COLOR_FOCUS_GREEN := COLOR_ACCENT
const COLOR_FOCUS_GREEN_SOFT := COLOR_ACCENT_SOFT
const COLOR_LOGO_PEACH := Color8(214, 110, 75)
const COLOR_DISABLED := Color8(228, 223, 214)
const COLOR_SCROLL_TRACK := Color8(244, 243, 241)
const COLOR_SCROLL_GRABBER := Color8(188, 202, 191)
const COLOR_SCROLL_GRABBER_HOVER := Color8(154, 176, 160)
const COLOR_SCROLL_GRABBER_PRESSED := Color8(47, 107, 79)
const COLOR_TRANSPARENT := Color(0, 0, 0, 0)
const COLOR_TEXT_ON_ACTION := Color8(255, 253, 248)
const COLOR_DANGER_FILL := Color8(252, 238, 236)
const COLOR_DANGER_BORDER := Color8(231, 184, 180)
const COLOR_DANGER_HOVER := Color8(248, 226, 223)
const COLOR_DANGER_PRESSED := Color8(241, 211, 207)

const RADIUS_XS := 4
const RADIUS_SM := 6
const RADIUS_MD := 8

const SPACE_XS := 4
const SPACE_SM := 8
const SPACE_MD := 12
const SPACE_LG := 16
const SPACE_XL := 24
const SPACE_XXL := 32

const FONT_DISPLAY := 32
const FONT_HEADLINE := 26
const FONT_TITLE := 18
const FONT_BODY := 15
const FONT_LABEL := 14
const FONT_CONTROL := 16
const FONT_DATA := 24
const FONT_TIMER := 46
const FONT_WEATHER_TEMP := 62
const FONT_HIDDEN := 1


static func make_panel_style(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 16
	style.content_margin_top = 14
	style.content_margin_right = 16
	style.content_margin_bottom = 14
	return style


static func make_panel_style_with_padding(fill: Color, border: Color, radius: int, padding: int) -> StyleBoxFlat:
	var style := make_panel_style(fill, border, radius)
	style.content_margin_left = padding
	style.content_margin_top = padding
	style.content_margin_right = padding
	style.content_margin_bottom = padding
	return style


static func make_button_style(fill: Color, border: Color, radius := RADIUS_SM) -> StyleBoxFlat:
	var style := make_panel_style_with_padding(fill, border, radius, 10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func make_compact_button_style(fill: Color, border: Color, radius := RADIUS_SM) -> StyleBoxFlat:
	var style := make_button_style(fill, border, radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	return style


static func make_clear_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_TRANSPARENT
	style.border_color = COLOR_TRANSPARENT
	style.set_border_width_all(0)
	style.set_corner_radius_all(0)
	style.content_margin_left = 0
	style.content_margin_top = 0
	style.content_margin_right = 0
	style.content_margin_bottom = 0
	return style


static func make_divider() -> ColorRect:
	var divider := ColorRect.new()
	divider.color = COLOR_SURFACE_BORDER_SOFT
	divider.custom_minimum_size = Vector2(0, 1)
	return divider


static func make_nav_style(fill: Color, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style := make_panel_style_with_padding(fill, border, RADIUS_SM, 8)
	style.set_border_width_all(0)
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


static func make_sidebar_nav_style(fill: Color) -> StyleBoxFlat:
	var style := make_panel_style_with_padding(fill, Color(0, 0, 0, 0), RADIUS_SM, 0)
	style.set_border_width_all(0)
	return style


static func make_sidebar_indicator_style() -> StyleBoxFlat:
	var style := make_panel_style_with_padding(COLOR_SIDEBAR_INK, Color(0, 0, 0, 0), 2, 0)
	style.set_border_width_all(0)
	return style


static func make_scrollbar_style(fill: Color, radius := RADIUS_SM) -> StyleBoxFlat:
	var style := make_panel_style_with_padding(fill, Color(0, 0, 0, 0), radius, 0)
	style.set_border_width_all(0)
	return style


static func make_input_style(fill: Color = COLOR_PANEL, border: Color = COLOR_SURFACE_BORDER) -> StyleBoxFlat:
	var style := make_panel_style_with_padding(fill, border, RADIUS_SM, 8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


static func make_focus_style() -> StyleBoxFlat:
	var style := make_input_style(COLOR_PANEL, COLOR_ACCENT)
	style.set_border_width_all(2)
	return style


static func apply_blinking_caret(input: Control) -> void:
	if input is LineEdit:
		var line_edit := input as LineEdit
		line_edit.caret_blink = true
		line_edit.caret_blink_interval = 0.55
	elif input is TextEdit:
		var text_edit := input as TextEdit
		text_edit.caret_blink = true
		text_edit.caret_blink_interval = 0.55
	elif input is SpinBox:
		var spin_box := input as SpinBox
		var spin_line_edit := spin_box.get_line_edit()
		if spin_line_edit != null:
			apply_blinking_caret(spin_line_edit)


static func apply_button_theme(button: Button, variant := "secondary") -> void:
	var normal_fill := COLOR_PANEL_ALT
	var normal_border := COLOR_SURFACE_BORDER
	var hover_fill := Color8(246, 243, 236)
	var pressed_fill := COLOR_PANEL_STRONG
	var font_color := COLOR_TEXT
	if variant == "primary":
		normal_fill = COLOR_ACCENT
		normal_border = COLOR_ACCENT
		hover_fill = Color8(42, 96, 70)
		pressed_fill = COLOR_ACCENT_DARK
		font_color = COLOR_PANEL
	elif variant == "primary_deep":
		normal_fill = COLOR_ACTION_DEEP
		normal_border = COLOR_ACTION_DEEP
		hover_fill = COLOR_ACTION_DEEP_HOVER
		pressed_fill = COLOR_ACTION_DEEP_PRESSED
		font_color = COLOR_TEXT_ON_ACTION
	elif variant == "action":
		normal_fill = COLOR_ACTION
		normal_border = COLOR_ACTION
		hover_fill = COLOR_ACTION_HOVER
		pressed_fill = COLOR_ACTION_PRESSED
		font_color = COLOR_TEXT_ON_ACTION
	elif variant == "tile":
		normal_fill = COLOR_PANEL
		normal_border = COLOR_SURFACE_BORDER
		hover_fill = Color8(250, 248, 243)
		pressed_fill = COLOR_PANEL_ALT
	elif variant == "danger":
		normal_fill = COLOR_DANGER_FILL
		normal_border = COLOR_DANGER_BORDER
		hover_fill = COLOR_DANGER_HOVER
		pressed_fill = COLOR_DANGER_PRESSED
		font_color = COLOR_ERROR

	button.add_theme_stylebox_override("normal", make_button_style(normal_fill, normal_border))
	button.add_theme_stylebox_override("hover", make_button_style(hover_fill, normal_border))
	button.add_theme_stylebox_override("pressed", make_button_style(pressed_fill, normal_border))
	button.add_theme_stylebox_override("focus", make_button_style(normal_fill, COLOR_ACCENT))
	button.add_theme_stylebox_override("disabled", make_button_style(COLOR_DISABLED, COLOR_SURFACE_BORDER))
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", font_color)
	button.add_theme_color_override("font_pressed_color", font_color)
	button.add_theme_color_override("font_focus_color", font_color)
	button.add_theme_color_override("font_disabled_color", COLOR_MUTED)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func apply_nav_button_theme(button: Button) -> void:
	var empty := Color(0, 0, 0, 0)
	button.flat = true
	button.add_theme_stylebox_override("normal", make_nav_style(empty))
	button.add_theme_stylebox_override("hover", make_nav_style(COLOR_PANEL_STRONG))
	button.add_theme_stylebox_override("pressed", make_nav_style(COLOR_SIDEBAR_SOFT))
	button.add_theme_stylebox_override("focus", make_nav_style(COLOR_PANEL_STRONG))
	button.add_theme_stylebox_override("disabled", make_nav_style(COLOR_SIDEBAR_SOFT))
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", COLOR_ACCENT_DARK)
	button.add_theme_color_override("font_focus_color", COLOR_TEXT)
	button.add_theme_color_override("font_disabled_color", COLOR_ACCENT_DARK)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func apply_sidebar_nav_button_theme(button: Button) -> void:
	button.flat = true
	var normal_style := make_sidebar_nav_style(Color(0, 0, 0, 0))
	button.add_theme_stylebox_override("normal", normal_style)
	button.add_theme_stylebox_override("hover", make_sidebar_nav_style(COLOR_SIDEBAR_HOVER))
	button.add_theme_stylebox_override("pressed", make_sidebar_nav_style(COLOR_SIDEBAR_ACTIVE))
	button.add_theme_stylebox_override("focus", normal_style)
	button.add_theme_stylebox_override("disabled", make_sidebar_nav_style(COLOR_SIDEBAR_ACTIVE))
	button.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_focus_color", Color(0, 0, 0, 0))
	button.add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))
	button.mouse_default_cursor_shape = Control.CURSOR_ARROW


static func apply_scroll_container_theme(scroll: ScrollContainer) -> void:
	scroll.add_theme_constant_override("scrollbar_h_separation", 0)
	scroll.add_theme_constant_override("scrollbar_v_separation", 0)
	_apply_scroll_bar_theme(scroll.get_v_scroll_bar())
	_apply_scroll_bar_theme(scroll.get_h_scroll_bar())


static func apply_embedded_scroll_theme(control: Control) -> void:
	if control == null:
		return
	if control.has_method("get_v_scroll_bar"):
		_apply_scroll_bar_theme(control.call("get_v_scroll_bar") as ScrollBar)
	if control.has_method("get_h_scroll_bar"):
		_apply_scroll_bar_theme(control.call("get_h_scroll_bar") as ScrollBar)


static func _apply_scroll_bar_theme(scroll_bar: ScrollBar) -> void:
	if scroll_bar == null:
		return
	scroll_bar.custom_minimum_size = Vector2(8, 8)
	scroll_bar.add_theme_constant_override("scroll_width", 8)
	scroll_bar.add_theme_stylebox_override("scroll", make_scrollbar_style(COLOR_SCROLL_TRACK.lightened(0.2), RADIUS_SM))
	scroll_bar.add_theme_stylebox_override("scroll_focus", make_scrollbar_style(COLOR_SCROLL_TRACK.lightened(0.2), RADIUS_SM))
	scroll_bar.add_theme_stylebox_override("grabber", make_scrollbar_style(COLOR_SCROLL_GRABBER, RADIUS_SM))
	scroll_bar.add_theme_stylebox_override("grabber_highlight", make_scrollbar_style(COLOR_SCROLL_GRABBER_HOVER, RADIUS_SM))
	scroll_bar.add_theme_stylebox_override("grabber_pressed", make_scrollbar_style(COLOR_SCROLL_GRABBER_PRESSED, RADIUS_SM))


static func apply_line_edit_theme(input: LineEdit) -> void:
	input.add_theme_stylebox_override("normal", make_input_style())
	input.add_theme_stylebox_override("focus", make_focus_style())
	input.add_theme_stylebox_override("read_only", make_input_style(COLOR_PANEL_ALT, COLOR_SURFACE_BORDER))
	input.add_theme_color_override("font_color", COLOR_TEXT)
	input.add_theme_color_override("font_placeholder_color", COLOR_MUTED)
	input.add_theme_color_override("caret_color", COLOR_ACCENT)
	input.add_theme_font_size_override("font_size", FONT_CONTROL)
	apply_blinking_caret(input)
	apply_embedded_scroll_theme(input)


static func apply_text_edit_theme(input: TextEdit) -> void:
	input.add_theme_stylebox_override("normal", make_input_style())
	input.add_theme_stylebox_override("focus", make_focus_style())
	input.add_theme_stylebox_override("read_only", make_input_style(COLOR_PANEL_ALT, COLOR_SURFACE_BORDER))
	input.add_theme_color_override("font_color", COLOR_TEXT)
	input.add_theme_color_override("font_placeholder_color", COLOR_MUTED)
	input.add_theme_color_override("caret_color", COLOR_ACCENT)
	input.add_theme_font_size_override("font_size", FONT_CONTROL)
	apply_blinking_caret(input)
	apply_embedded_scroll_theme(input)


static func apply_option_button_theme(option: OptionButton) -> void:
	apply_button_theme(option, "secondary")
	option.add_theme_color_override("font_color", COLOR_TEXT)
	option.add_theme_font_size_override("font_size", FONT_CONTROL)


static func apply_check_box_theme(check_box: CheckBox) -> void:
	check_box.add_theme_color_override("font_color", COLOR_TEXT)
	check_box.add_theme_color_override("font_hover_color", COLOR_TEXT)
	check_box.add_theme_color_override("font_pressed_color", COLOR_TEXT)
	check_box.add_theme_color_override("font_disabled_color", COLOR_MUTED)
	check_box.add_theme_font_size_override("font_size", FONT_CONTROL)


static func apply_item_list_theme(list: ItemList) -> void:
	list.add_theme_stylebox_override("panel", make_input_style(COLOR_PANEL, COLOR_SURFACE_BORDER))
	list.add_theme_stylebox_override("focus", make_focus_style())
	list.add_theme_color_override("font_color", COLOR_TEXT)
	list.add_theme_color_override("font_selected_color", COLOR_ACCENT_DARK)
	list.add_theme_color_override("font_hovered_color", COLOR_TEXT)
	list.add_theme_color_override("guide_color", COLOR_SURFACE_BORDER)
	apply_embedded_scroll_theme(list)
