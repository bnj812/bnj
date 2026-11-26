extends Node2D
## 爆炸特效：一圈快速扩散并淡出的橙色环。

var radius := 90.0
var color := Color("#ff9a3c")
var life := 0.35

var _t := 0.0


func _ready() -> void:
	z_index = 6


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var p := clampf(_t / life, 0.0, 1.0)
	var a := 1.0 - p
	var r := radius * (0.35 + 0.65 * p)
	draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, 0.22 * a))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.85 * a), 3.0, true)
