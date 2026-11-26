extends Control
## 主界面：暗色半透明背景 + 标题 + 竖排三个按钮（开始游戏 / 设置 / 退出）。

const LEVEL_SELECT_SCENE := "res://scenes/level_select.tscn"
const BUTTON_SIZE := Vector2(320.0, 60.0)
const SETTINGS_SCRIPT := preload("res://scripts/settings_panel.gd")

var settings_panel: Control
var shot_mode := false
var shot_done := false


func _ready() -> void:
	get_tree().paused = false
	print("MENU ok")
	shot_mode = OS.get_cmdline_user_args().has("--shot")
	_build()
	if OS.get_cmdline_user_args().has("--settings-open"):
		settings_panel.open()
	if OS.get_cmdline_user_args().has("--menu-check"):
		_menu_check()


func _build() -> void:
	# 暗色半透明背景
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# 中间竖排按钮组，整体居中
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	center.add_child(vbox)

	# 标题
	var title := Label.new()
	title.text = "塔防"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(BUTTON_SIZE.x, 72.0)
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color("#f7f2e2"))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	title.add_theme_constant_override("outline_size", 8)
	vbox.add_child(title)

	# 标题和按钮之间留白
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 44.0)
	vbox.add_child(spacer)

	vbox.add_child(_make_button("开始游戏", _on_start_pressed))
	vbox.add_child(_make_button("设置", _on_settings_pressed))
	vbox.add_child(_make_button("退出", _on_quit_pressed))

	settings_panel = SETTINGS_SCRIPT.new()
	settings_panel.show_menu_button = false
	add_child(settings_panel)


func _make_button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BUTTON_SIZE
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	b.pressed.connect(callback)
	return b


func _on_start_pressed() -> void:
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE)


func _on_settings_pressed() -> void:
	settings_panel.toggle()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _menu_check() -> void:
	await get_tree().create_timer(0.2).timeout
	settings_panel.open()
	print("MENUCHECK 设置面板 visible=%s | 返回主界面按钮=%s（菜单里应为 null）" % [str(settings_panel.visible), str(settings_panel.menu_button)])
	print("MENUCHECK Music 总线=%d SFX 总线=%d" % [AudioServer.get_bus_index("Music"), AudioServer.get_bus_index("SFX")])
	settings_panel.music_slider.value = 0.25
	settings_panel.sfx_slider.value = 0.6
	await get_tree().process_frame
	print("MENUCHECK Music 音量 %.2f → %.1f dB / SFX %.2f → %.1f dB" % [
		settings_panel.music_slider.value, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")),
		settings_panel.sfx_slider.value, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))])
	print("MENUCHECK 伤害数字 初始=%s" % str(GameData.show_damage_numbers))
	settings_panel.damage_check.button_pressed = false
	await get_tree().process_frame
	print("MENUCHECK 关闭后=%s" % str(GameData.show_damage_numbers))
	settings_panel.damage_check.button_pressed = true
	await get_tree().process_frame
	print("MENUCHECK 打开后=%s" % str(GameData.show_damage_numbers))
	settings_panel.close_button.pressed.emit()
	print("MENUCHECK 点关闭按钮 visible=%s（应为 false）" % str(settings_panel.visible))
	print("MENUCHECK 点开始游戏，切场景…")
	_on_start_pressed()


func _process(_delta: float) -> void:
	if shot_mode and not shot_done:
		shot_done = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		print("SHOT err=%d size=%s" % [img.save_png("res://menu_shot.png"), img.get_size()])
		get_tree().quit()





