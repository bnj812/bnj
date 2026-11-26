extends Node2D
## 塔的攻击范围：白色半透明细线，默认隐藏，点塔才显示。

var radius := 170.0


func _ready() -> void:
	visible = false
	# 相对父节点（塔）的层级：画在塔身上面
	z_index = 2


func _draw() -> void:
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(1.0, 1.0, 1.0, 0.35), 2.0, true)
