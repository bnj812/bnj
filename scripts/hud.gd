extends CanvasLayer

const SETTINGS_SCRIPT := preload("res://scripts/settings_panel.gd")
const PAUSE_ICON_SCRIPT := preload("res://scripts/pause_icon.gd")
## HUD：主城血条（一段式）、波次、金币、提示横幅、失败遮罩、塔的升级面板。

signal upgrade_requested()

var castle_bar: ProgressBar
var castle_label: Label
var wave_label: Label
var gold_label: Label
var banner: Label
var hint_label: Label
var overlay: Control
var result_label: Label

var tower_panel: Panel
var lv_label: Label
var dmg_label: Label
var range_label: Label
var upgrade_btn: Button
var settings_btn: Button
var settings_panel: Control

var _banner_alpha := 0.0

const PANEL_SIZE := Vector2(210.0, 146.0)


func _ready() -> void:
	# 暂停时 HUD 和设置面板也要能点
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_build()


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)


	wave_label = _make_label(root, Vector2(24.0, 10.0), 22)
	gold_label = _make_label(root, Vector2(200.0, 10.0), 22)

	# 主城血条：一段式，没有分段刻度
	castle_bar = ProgressBar.new()
	castle_bar.position = Vector2(24.0, 58.0)
	castle_bar.size = Vector2(320.0, 24.0)
	castle_bar.show_percentage = false
	castle_bar.max_value = 1.0
	castle_bar.value = 1.0
	castle_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	bg.set_corner_radius_all(5)
	bg.border_color = Color(0.0, 0.0, 0.0, 0.9)
	bg.set_border_width_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#c9503f")
	fill.set_corner_radius_all(4)
	castle_bar.add_theme_stylebox_override("background", bg)
	castle_bar.add_theme_stylebox_override("fill", fill)
	root.add_child(castle_bar)

	castle_label = _make_label(root, Vector2(24.0, 58.0), 15)
	castle_label.size = Vector2(320.0, 24.0)
	castle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	castle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	castle_label.add_theme_constant_override("outline_size", 4)

	banner = _make_label(root, Vector2(0.0, 118.0), 34)
	banner.size = Vector2(1280.0, 48.0)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.modulate.a = 0.0

	hint_label = _make_label(root, Vector2(24.0, 722.0), 18)
	hint_label.text = "点塔看范围 / 升级   |   R 重开   |   F11 全屏"

	# 右上角暂停按钮：正方形旋转 45°（菱形），贴紧右上角
	settings_btn = Button.new()
	settings_btn.text = ""
	settings_btn.tooltip_text = "设置 / 暂停"
	settings_btn.custom_minimum_size = Vector2(34.0, 34.0)
	settings_btn.size = Vector2(34.0, 34.0)
	settings_btn.pivot_offset = Vector2(17.0, 17.0)
	settings_btn.rotation = deg_to_rad(45.0)
	settings_btn.position = Vector2(1231.0, 15.0)   # 菱形中心 ≈ (1248, 32)
	settings_btn.focus_mode = Control.FOCUS_NONE
	settings_btn.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.14, 0.12)
	sb.set_corner_radius_all(6)
	sb.border_color = Color(0.85, 0.8, 0.68, 0.75)
	sb.set_border_width_all(2)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = Color(0.24, 0.21, 0.17)
	var sb_pressed := sb.duplicate() as StyleBoxFlat
	sb_pressed.bg_color = Color(0.11, 0.09, 0.08)
	settings_btn.add_theme_stylebox_override("normal", sb)
	settings_btn.add_theme_stylebox_override("hover", sb_hover)
	settings_btn.add_theme_stylebox_override("pressed", sb_pressed)
	settings_btn.pressed.connect(_on_settings_pressed)
	root.add_child(settings_btn)

	var pause_icon := PAUSE_ICON_SCRIPT.new()
	settings_btn.add_child(pause_icon)
	# 图标反向旋转，保持竖杠是正立的
	pause_icon.pivot_offset = Vector2(17.0, 17.0)
	pause_icon.rotation = -deg_to_rad(45.0)

	settings_panel = SETTINGS_SCRIPT.new()
	add_child(settings_panel)

	_build_tower_panel(root)

	overlay = Control.new()
	overlay.name = "Overlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.visible = false
	root.add_child(overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	dim.size = Vector2(1280.0, 768.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(dim)

	result_label = _make_label(overlay, Vector2(0.0, 294.0), 48)
	result_label.size = Vector2(1280.0, 180.0)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _build_tower_panel(root: Control) -> void:
	tower_panel = Panel.new()
	tower_panel.size = PANEL_SIZE
	tower_panel.visible = false
	tower_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.08, 0.07, 0.94)
	style.set_corner_radius_all(7)
	style.border_color = Color(0.85, 0.8, 0.68, 0.9)
	style.set_border_width_all(2)
	tower_panel.add_theme_stylebox_override("panel", style)
	root.add_child(tower_panel)

	lv_label = _make_label(tower_panel, Vector2(14.0, 10.0), 19)
	dmg_label = _make_label(tower_panel, Vector2(14.0, 40.0), 16)
	range_label = _make_label(tower_panel, Vector2(14.0, 64.0), 16)

	upgrade_btn = Button.new()
	upgrade_btn.position = Vector2(14.0, 96.0)
	upgrade_btn.size = Vector2(182.0, 38.0)
	upgrade_btn.focus_mode = Control.FOCUS_NONE
	upgrade_btn.add_theme_font_size_override("font_size", 17)
	upgrade_btn.pressed.connect(_on_upgrade_pressed)
	tower_panel.add_child(upgrade_btn)


func _on_upgrade_pressed() -> void:
	upgrade_requested.emit()


func _make_label(parent: Control, pos: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color("#f7f2e2"))
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _on_settings_pressed() -> void:
	settings_panel.toggle()


func _process(delta: float) -> void:
	if _banner_alpha > 0.0:
		_banner_alpha = maxf(0.0, _banner_alpha - delta * 0.6)
		banner.modulate.a = _banner_alpha


func set_stats(castle_hp: float, castle_max: float, wave_index: int, wave_total: int, gold: int) -> void:
	castle_bar.max_value = maxf(castle_max, 1.0)
	castle_bar.value = clampf(castle_hp, 0.0, castle_max)
	castle_label.text = "主城 %d / %d" % [ceili(castle_hp), int(castle_max)]
	gold_label.text = "金币 %d" % gold
	if wave_total <= 0:
		wave_label.text = "无敌人"
	elif wave_index < 0:
		wave_label.text = "准备中…"
	else:
		wave_label.text = "波次 %d/%d" % [wave_index + 1, wave_total]


## 在建好的塔旁边弹出升级面板；maxed 时隐藏升级按钮
func show_tower_panel(title: String, tower_pos: Vector2, lv: int, dmg: float, rng: float, cost: int, affordable: bool, maxed: bool) -> void:
	tower_panel.visible = true
	tower_panel.size = PANEL_SIZE
	var x := clampf(tower_pos.x + 26.0, 8.0, 1280.0 - PANEL_SIZE.x - 8.0)
	var y := clampf(tower_pos.y - 30.0, 70.0, 768.0 - PANEL_SIZE.y - 8.0)
	tower_panel.position = Vector2(x, y)

	lv_label.text = "%s  Lv.%d" % [title, lv]
	dmg_label.text = "伤害 %.1f" % dmg
	range_label.text = "射程 %.0f" % rng
	if maxed:
		upgrade_btn.visible = false
	else:
		upgrade_btn.visible = true
		upgrade_btn.disabled = not affordable
		upgrade_btn.text = "升级  %d 金" % cost


func hide_tower_panel() -> void:
	tower_panel.visible = false


func show_banner(text: String) -> void:
	banner.text = text
	_banner_alpha = 1.0
	banner.modulate.a = 1.0


func show_result(text: String) -> void:
	result_label.text = text
	overlay.visible = true
	_banner_alpha = 0.0
	banner.modulate.a = 0.0






