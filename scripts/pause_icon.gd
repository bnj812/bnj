extends Control
## 暂停图标：两条竖杠（画在右上角的设置按钮上）。

var bar_color := Color("#f7f2e2")
var bar_width := 5.0
var bar_height := 15.0
var gap := 6.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var cx := size.x * 0.5
	var cy := size.y * 0.5
	var total := bar_width * 2.0 + gap
	var x0 := cx - total * 0.5
	draw_rect(Rect2(x0, cy - bar_height * 0.5, bar_width, bar_height), bar_color)
	draw_rect(Rect2(x0 + bar_width + gap, cy - bar_height * 0.5, bar_width, bar_height), bar_color)

