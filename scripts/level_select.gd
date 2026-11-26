extends Control
## 选关界面：中间横排两个关卡格子，点哪个加载哪关。

const LEVELS := [
	{"label": "1", "scene": "res://scenes/main.tscn", "no_enemies": true},
	{"label": "2", "scene": "res://scenes/main.tscn", "no_enemies": false},
]
const TILE_SIZE := Vector2(150.0, 150.0)


func _ready() -> void:
	get_tree().paused = false
	_build()
	print("LEVELSELECT ok | 关卡数=%d" % LEVELS.size())
	if OS.get_cmdline_user_args().has("--level-check"):
		_level_check()
	if OS.get_cmdline_user_args().has("--shot"):
		_shot()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 44)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "选择关卡"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("#f7f2e2"))
	title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	title.add_theme_constant_override("outline_size", 8)
	vbox.add_child(title)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	vbox.add_child(row)

	for lv in LEVELS:
		row.add_child(_make_tile(String(lv["label"]), lv))


func _make_tile(label_text: String, level: Dictionary) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = TILE_SIZE
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 64)
	b.add_theme_color_override("font_color", Color("#f7f2e2"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.14, 0.12)
	sb.set_corner_radius_all(10)
	sb.border_color = Color(0.85, 0.8, 0.68, 0.75)
	sb.set_border_width_all(2)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = Color(0.26, 0.23, 0.18)
	var sb_pressed := sb.duplicate() as StyleBoxFlat
	sb_pressed.bg_color = Color(0.11, 0.09, 0.08)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_pressed)
	b.pressed.connect(func() -> void: _load_level(level))
	return b


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	print("SHOT err=%d size=%s" % [img.save_png("res://level_select_shot.png"), img.get_size()])
	get_tree().quit()


func _load_level(level: Dictionary) -> void:
	GameData.no_enemies = bool(level.get("no_enemies", false))
	get_tree().change_scene_to_file(String(level["scene"]))


func _level_check() -> void:
	await get_tree().create_timer(0.2).timeout
	print("LEVELCHECK 第1关=%s 无敌人=%s | 第2关=%s 无敌人=%s" % [LEVELS[0]["scene"], str(LEVELS[0]["no_enemies"]), LEVELS[1]["scene"], str(LEVELS[1]["no_enemies"])])
	print("LEVELCHECK 点第 1 关（无敌人），切场景…")
	_load_level(LEVELS[0])


