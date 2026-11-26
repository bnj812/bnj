extends Node2D
## 固定位置的塔：冷却好了就朝射程内最接近主城的敌人射一支追踪箭 / 炮弹。
## 自带一个子节点画攻击范围（默认隐藏），点塔时由 main 统一开关。
## 外观和数值由 main.gd 传进来，箭塔和炮楼共用这一个脚本。

const BULLET_SCRIPT := preload("res://scripts/bullet.gd")
const RING_SCRIPT := preload("res://scripts/range_ring.gd")

signal range_selected(tower: Node)

var level := 1
var max_level := 3
var title := "箭塔"
## 基础数值（1 级），升级时按倍率重算，不改基础值
var base_damage := 3.0
var base_range := 170.0
var base_cooldown := 0.8
## 升到 2 级 / 3 级 / 4 级的价格（按需取用）
var upgrade_costs := [60, 120]

var attack_range := 170.0
var damage := 3.0
var cooldown_time := 0.8
var tower_color := Color("#3f6fb5")
var tower_radius := 13.0
var bullet_color := Color("#ffe08a")
var heavy := false

## 炮弹特技开关（按等级在 apply_level 里设置）
var explode_shells := false
var homing_shells := false
var explode_radius := 90.0
var fuse_time := 3.0

const MAP_RANGE := 2000.0

var _cooldown := 0.0
var _aim := -PI * 0.5
var _ring: Node2D = null


func _ready() -> void:
	add_to_group("towers")
	z_index = 4
	apply_level()
	_build_ring()
	_build_pick_area()


## 按当前等级从基础值累乘重算（不写死每级绝对值）
func apply_level() -> void:
	var dmg_mult := 1.0
	var speed_mult := 1.0
	var range_mult := 1.0

	if heavy:
		# 炮楼：1→2 伤害×1.3、射程×1.15（解锁落点引信爆炸）
		#       2→3 伤害×1.3、攻速×1.2
		#       3→4 攻速×1.2、射程全图、炮弹追踪
		if level >= 2:
			dmg_mult *= 1.3
			range_mult *= 1.15
		if level >= 3:
			dmg_mult *= 1.3
			speed_mult *= 1.2
		if level >= 4:
			speed_mult *= 1.2
	else:
		# 箭塔：1→2 伤害×1.4、攻速×1.15；2→3 伤害×1.3、射程×1.15
		if level >= 2:
			dmg_mult *= 1.4
			speed_mult *= 1.15
		if level >= 3:
			dmg_mult *= 1.3
			range_mult *= 1.15

	damage = base_damage * dmg_mult
	cooldown_time = base_cooldown / speed_mult
	if heavy and level >= 4:
		attack_range = MAP_RANGE
	else:
		attack_range = base_range * range_mult

	explode_shells = heavy and level >= 2
	homing_shells = heavy and level >= 4

	if _ring != null:
		_ring.radius = attack_range


func is_maxed() -> bool:
	return level >= max_level


func upgrade_cost() -> int:
	if is_maxed():
		return 0
	return int(upgrade_costs[level - 1])


func upgrade() -> void:
	if is_maxed():
		return
	level += 1
	apply_level()


func _build_ring() -> void:
	_ring = RING_SCRIPT.new()
	_ring.radius = attack_range
	add_child(_ring)


## 鼠标左键拾取：Area2D 的 input_event 只在本塔身上响应
func _build_pick_area() -> void:
	var area := Area2D.new()
	area.name = "PickArea"
	area.collision_layer = 1
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	area.input_pickable = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = tower_radius + 8.0
	shape.shape = circle
	area.add_child(shape)
	area.input_event.connect(_on_input_event)
	add_child(area)


func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		range_selected.emit(self)


func show_range(on: bool) -> void:
	if _ring != null:
		_ring.visible = on


func _process(delta: float) -> void:
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	var target := _pick_target()
	if target == null:
		return
	_aim = (target.global_position - global_position).angle()
	_fire(target)
	_cooldown = cooldown_time


func _pick_target() -> Node:
	var best: Node = null
	var best_remaining := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.alive:
			continue
		if global_position.distance_to(e.global_position) > attack_range:
			continue
		var rem := float(e.remaining)
		if rem < best_remaining:
			best_remaining = rem
			best = e
	return best


func _fire(target: Node) -> void:
	var bullet := BULLET_SCRIPT.new()
	bullet.damage = damage
	bullet.target = target
	bullet.color = bullet_color
	if heavy:
		# 炮楼：落点/引信/追踪按等级决定
		bullet.speed = 420.0
		bullet.radius = 5.0
		bullet.hit_radius = 14.0
		bullet.has_landing = true
		bullet.landing = target.global_position
		bullet.explode_on_land = explode_shells
		bullet.explode_radius = explode_radius
		bullet.fuse_time = fuse_time
		bullet.homing = homing_shells
		bullet.direction = (target.global_position - global_position).normalized()
	var host: Node = get_tree().get_first_node_in_group("bullets_root")
	if host == null:
		host = get_parent()
	host.add_child(bullet)
	bullet.global_position = global_position


func _draw() -> void:
	var r := tower_radius
	draw_circle(Vector2(0.0, 6.0), r + 2.0, Color(0.0, 0.0, 0.0, 0.18))

	if heavy:
		# 炮楼：石座 + 塔身 + 跟随目标的炮管
		draw_rect(Rect2(-r - 2.0, -2.0, (r + 2.0) * 2.0, r + 8.0), Color("#4a3b30"))
		draw_rect(Rect2(-r - 2.0, -2.0, (r + 2.0) * 2.0, r + 8.0), Color("#0a0605"), false, 1.5)
		draw_circle(Vector2.ZERO, r, tower_color)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color("#0a0605"), 1.6)
		var dir := Vector2.from_angle(_aim)
		var tip := dir * (r + 11.0)
		draw_line(Vector2.ZERO, tip, Color("#1a1512"), 9.0)
		draw_circle(tip, 5.0, Color("#1a1512"))
	else:
		draw_circle(Vector2.ZERO, r, tower_color)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color("#0a0605"), 1.6)
		var dir := Vector2.from_angle(_aim)
		draw_line(Vector2.ZERO, dir * (r + 5.0), Color("#0a0605"), 4.0)
