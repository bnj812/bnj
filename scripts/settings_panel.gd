extends Control
## 设置面板：标题「设置」+ 背景音乐(Music 总线) / 音效(SFX 总线) 滑块 + 伤害数字开关 + 关闭按钮。
## 菜单和游戏 HUD 共用同一个节点。

signal opened()
signal closed()
signal menu_requested()

const PANEL_SIZE := Vector2(470.0, 396.0)

var music_slider: HSlider
var sfx_slider: HSlider
var damage_check: CheckButton
var close_button: Button
var menu_button: Button
## 是否显示「返回主界面」按钮（菜单里自己就不用显示了）
var show_menu_button := true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build()


func open() -> void:
	visible = true
	sync_from_state()
	opened.emit()


func close() -> void:
	visible = false
	closed.emit()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


## 打开时把滑条/开关同步成当前真实状态
func sync_from_state() -> void:
	music_slider.set_value_no_signal(_slider_value_for("Music"))
	sfx_slider.set_value_no_signal(_slider_value_for("SFX"))
	damage_check.set_pressed_no_signal(GameData.show_damage_numbers)


func _slider_value_for(bus_name: String) -> float:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return 1.0
	if AudioServer.is_bus_mute(idx):
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(idx)), 0.0, 1.0)


func _build() -> void:
	# 遮罩：挡住底下的点击
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := Panel.new()
	panel.custom_minimum_size = PANEL_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.07, 1.0)
	style.set_corner_radius_all(8)
	style.border_color = Color(0.85, 0.8, 0.68, 0.9)
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "设置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#f7f2e2"))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	title.add_theme_constant_override("outline_size", 6)
	vbox.add_child(title)

	music_slider = _add_slider_row(vbox, "背景音乐", "Music")
	sfx_slider = _add_slider_row(vbox, "音效", "SFX")

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var lbl := Label.new()
	lbl.text = "伤害数字"
	lbl.custom_minimum_size = Vector2(110.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color("#f7f2e2"))
	row.add_child(lbl)
	damage_check = CheckButton.new()
	damage_check.focus_mode = Control.FOCUS_NONE
	damage_check.button_pressed = GameData.show_damage_numbers
	damage_check.toggled.connect(_on_damage_numbers_toggled)
	row.add_child(damage_check)
	vbox.add_child(row)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 6.0)
	vbox.add_child(spacer)

	if show_menu_button:
		menu_button = Button.new()
		menu_button.text = "返回主界面"
		menu_button.custom_minimum_size = Vector2(150.0, 44.0)
		menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		menu_button.focus_mode = Control.FOCUS_NONE
		menu_button.add_theme_font_size_override("font_size", 18)
		_style_action_button(menu_button)
		menu_button.pressed.connect(func() -> void: menu_requested.emit())
		vbox.add_child(menu_button)

	close_button = Button.new()
	close_button.text = "关闭"
	close_button.custom_minimum_size = Vector2(150.0, 44.0)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_size_override("font_size", 18)
	_style_action_button(close_button)
	close_button.pressed.connect(close)
	vbox.add_child(close_button)


func _style_action_button(b: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.14, 0.12)
	sb.set_corner_radius_all(6)
	sb.border_color = Color(0.85, 0.8, 0.68, 0.75)
	sb.set_border_width_all(2)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = Color(0.24, 0.21, 0.17)
	var sb_pressed := sb.duplicate() as StyleBoxFlat
	sb_pressed.bg_color = Color(0.11, 0.09, 0.08)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_pressed)


func _add_slider_row(parent: VBoxContainer, label_text: String, bus_name: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(110.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color("#f7f2e2"))
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.custom_minimum_size = Vector2(240.0, 24.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = _slider_value_for(bus_name)
	slider.value_changed.connect(func(x: float) -> void: _apply_bus_volume(bus_name, x))
	row.add_child(slider)

	parent.add_child(row)
	return slider


func _apply_bus_volume(bus_name: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


func _on_damage_numbers_toggled(on: bool) -> void:
	GameData.show_damage_numbers = on



