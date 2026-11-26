extends Node2D
## 追踪箭 / 炮弹。
## - 箭塔（蓝色）：追踪飞行，命中即扣血
## - 炮塔（红色）：
##   1 级 直线飞，命中即扣血，没打中就消失
##   2 级起 飞到落点；目标已死或没打中 → 停在落点，3 秒后范围爆炸（Area2D 判定，范围内所有敌人受伤）
##   4 级起 炮弹追踪；目标中途死了 → 飞到最后落点，同样引信 3 秒后爆炸

const EXPLOSION_SCRIPT := preload("res://scripts/explosion_fx.gd")

var damage := 3.0
var speed := 540.0
var color := Color("#ffe08a")
var radius := 3.5
var life := 6.0

## 追踪 / 直线
var homing := true
var target: Node2D = null
var direction := Vector2.RIGHT
var hit_radius := 10.0

## 炮弹的落点与引信
var has_landing := false
var landing := Vector2.ZERO
var explode_on_land := false
var explode_radius := 90.0
var fuse_time := 3.0

var _landed := false
var _fuse := -1.0


func _ready() -> void:
	add_to_group("bullets")
	z_index = 5


func _process(delta: float) -> void:
	if _landed:
		_fuse -= delta
		queue_redraw()
		if _fuse <= 0.0:
			_explode()
		return

	life -= delta
	if life <= 0.0:
		queue_free()
		return

	if homing:
		if is_instance_valid(target) and target.alive:
			landing = target.global_position
			var to := landing - global_position
			if to.length() < hit_radius:
				_hit(target)
				return
			global_position += to.normalized() * speed * delta
		else:
			# 目标中途死了：按最后落点处理
			_fly_to_landing(delta)
	else:
		global_position += direction * speed * delta
		# 途中撞到敌人就直接命中（穿过去了就不算）
		var victim := _find_hit()
		if victim != null:
			_hit(victim)
			return
		if has_landing and global_position.distance_to(landing) <= hit_radius + 4.0:
			_arrive()


func _find_hit() -> Node:
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.alive:
			continue
		if global_position.distance_to(e.global_position) <= hit_radius:
			return e
	return null


func _fly_to_landing(delta: float) -> void:
	var to := landing - global_position
	if to.length() <= hit_radius + 4.0:
		_arrive()
	else:
		global_position += to.normalized() * speed * delta


func _arrive() -> void:
	# 落点上目标还活着且在附近 → 直接命中
	if is_instance_valid(target) and target.alive:
		if global_position.distance_to(target.global_position) <= hit_radius + 6.0:
			_hit(target)
			return
	if explode_on_land:
		_land()
	else:
		queue_free()


func _land() -> void:
	_landed = true
	_fuse = fuse_time
	global_position = landing


func _hit(victim: Node) -> void:
	if is_instance_valid(victim) and victim.has_method("take_damage"):
		victim.take_damage(damage)
	queue_free()


## 爆炸：用 Area2D 覆盖范围，范围内所有敌人受伤
func _explode() -> void:
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 2        # 敌人 Hitbox 在第 2 层
	area.monitoring = true
	area.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = explode_radius
	shape.shape = circle
	area.add_child(shape)

	var host: Node = get_parent()
	host.add_child(area)
	area.global_position = global_position

	var fx := EXPLOSION_SCRIPT.new()
	fx.radius = explode_radius
	fx.color = color
	host.add_child(fx)
	fx.global_position = global_position

	await get_tree().physics_frame
	await get_tree().physics_frame
	for a in area.get_overlapping_areas():
		var e: Node = a.get_parent()
		if e != null and e.is_in_group("enemies") and e.alive:
			e.take_damage(damage)
	area.queue_free()
	queue_free()


func _draw() -> void:
	if _landed:
		# 引信期间：外壳闪烁提示
		var blink := 0.4 + 0.6 * absf(sin(_fuse * TAU))
		draw_circle(Vector2.ZERO, explode_radius * 0.12, Color(color.r, color.g, color.b, 0.5 * blink))
		draw_arc(Vector2.ZERO, explode_radius * 0.12, 0.0, TAU, 20, Color(1, 1, 1, 0.6 * blink), 1.5, true)
		return
	draw_circle(Vector2.ZERO, radius, color)
	draw_circle(Vector2.ZERO, radius * 0.45, Color.WHITE)
