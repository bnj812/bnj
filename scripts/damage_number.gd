extends Node2D
## 伤害飘字：在敌人头顶冒一个数字，向上飘并淡出。

var text := ""
var color := Color("#ffe08a")
var lifetime := 0.7
var rise_speed := 46.0

var _t := 0.0


func _ready() -> void:
	add_to_group("damage_numbers")
	z_index = 7


func _process(delta: float) -> void:
	_t += delta
	position.y -= rise_speed * delta
	if _t >= lifetime:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := clampf(1.0 - _t / lifetime, 0.0, 1.0)
	var font := ThemeDB.fallback_font
	var shadow := Color(0.0, 0.0, 0.0, 0.75 * a)
	var main_color := Color(color.r, color.g, color.b, a)
	draw_string(font, Vector2(-18.0, 1.5), text, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 17, shadow)
	draw_string(font, Vector2(-18.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 17, main_color)
