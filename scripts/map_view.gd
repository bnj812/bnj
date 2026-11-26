extends Node2D
## 只负责画地面和网格，不参与玩法逻辑（道路改由 main.gd 用 Line2D 画，拐角才干净）。
## 地图固定 20×12 格，每格 64px。

const TILE := 64.0
const COLS := 20
const ROWS := 12
const W := TILE * COLS
const H := TILE * ROWS

const GRASS := Color("#5f8f4a")
const GRASS_DARK := Color("#568444")
const GRID := Color(1.0, 1.0, 1.0, 0.05)

var base_rect := Rect2(384.0, 56.0, 512.0, 168.0)
var show_base := true


func _ready() -> void:
	z_index = -10


func _draw() -> void:
	draw_rect(Rect2(0.0, 0.0, W, H), GRASS)

	# 草地暗斑，固定种子
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261122
	for i in 70:
		var p := Vector2(rng.randf_range(0.0, W), rng.randf_range(0.0, H))
		draw_circle(p, rng.randf_range(10.0, 26.0), GRASS_DARK)

	# 64px 网格（很淡，用来对齐格子）
	for c in range(COLS + 1):
		draw_line(Vector2(c * TILE, 0.0), Vector2(c * TILE, H), GRID, 1.0)
	for r in range(ROWS + 1):
		draw_line(Vector2(0.0, r * TILE), Vector2(W, r * TILE), GRID, 1.0)

	if show_base:
		_draw_base()


func _draw_base() -> void:
	var r := base_rect
	draw_rect(Rect2(r.position + Vector2(8.0, 8.0), r.size), Color(0.0, 0.0, 0.0, 0.2))
	draw_rect(r, Color("#e9d8a6"))
	draw_rect(r, Color("#4a3b22"), false, 5.0)

	# 左右两个塔楼
	for x in [r.position.x + 28.0, r.position.x + r.size.x - 88.0]:
		draw_rect(Rect2(Vector2(x, r.position.y + 20.0), Vector2(60.0, 70.0)), Color("#d9c48f"))
		draw_rect(Rect2(Vector2(x, r.position.y + 20.0), Vector2(60.0, 70.0)), Color("#4a3b22"), false, 4.0)

	# 下边缘城垛
	var crenel := 6
	var cw := r.size.x / float(crenel)
	for i in crenel:
		if i % 2 == 1:
			continue
		var x := r.position.x + float(i) * cw
		var y := r.position.y + r.size.y - 20.0
		draw_rect(Rect2(Vector2(x, y), Vector2(cw, 20.0)), Color("#e9d8a6"))
		draw_rect(Rect2(Vector2(x, y), Vector2(cw, 20.0)), Color("#4a3b22"), false, 4.0)

	# 城门
	var gate := Rect2(576.0, r.position.y + r.size.y - 56.0, 128.0, 56.0)
	draw_rect(gate, Color("#4a3b22"))
	draw_rect(gate, Color("#2c2113"), false, 3.0)
	draw_rect(Rect2(gate.position + Vector2(28.0, 16.0), Vector2(72.0, 40.0)), Color("#6b4f2a"))
