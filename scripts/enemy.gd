extends PathFollow2D
## 敌人：沿 Path2D 前进。走到终点算漏怪，扣玩家生命。
## 贴图分层（body / legL / legR），双腿绕胯部交替摆动做出走路;没有分层图时退化为单张或色块。

signal died(enemy: Node)
signal reached_end(enemy: Node)
signal siege_damage(amount: float)

const ENEMY_LAYER := 2
const DAMAGE_NUMBER_SCRIPT := preload("res://scripts/damage_number.gd")
const SPLIT_Y := 0.68      # 腰线（占整图高度比例，和拆图脚本保持一致）
const SPLIT_X := 0.52      # 左右腿分界（占整图宽度比例）
const LEG_SWING := 0.16    # 单腿最大摆角（弧度）
const BODY_BOB := 1.0      # 身体上下起伏（贴图像素）

var max_hp := 30.0
var hp := 30.0
var move_speed := 60.0
var reward := 7
var damage_scale := 1.0
var attack_dps := 1.0
var sieging := false
var body_color := Color("#c0392b")
var radius := 13.0
var sprite_path := ""
var sprite_height := 46.0
var alive := true
var hitbox: Area2D
var lane_length := 0.0
var remaining := 0.0

var _flash := 0.0
var _visual: Node2D = null
var _body: Sprite2D = null
var _leg_l: Sprite2D = null
var _leg_r: Sprite2D = null
var _tex_w := 0.0
var _tex_h := 0.0
var _hip_y := 0.0
var _k := 1.0
var _face_left := false
var _walk_phase := 0.0
var _prev_x := 0.0
var _has_prev := false


func _ready() -> void:
	add_to_group("enemies")
	loop = false
	rotates = false
	rotation = 0.0
	z_index = 1
	_build_hitbox()
	_build_sprite()


func setup(cfg: Dictionary) -> void:
	max_hp = float(cfg.get("hp", 30.0))
	hp = max_hp
	move_speed = float(cfg.get("speed", 60.0))
	reward = int(cfg.get("reward", 7))
	damage_scale = float(cfg.get("damage_scale", 1.0))
	attack_dps = float(cfg.get("attack", 1.0))
	body_color = Color(cfg.get("color", "#c0392b"))
	sprite_path = String(cfg.get("tex", ""))
	sprite_height = float(cfg.get("height", 46.0))


func _build_hitbox() -> void:
	hitbox = Area2D.new()
	hitbox.name = "Hitbox"
	hitbox.collision_layer = ENEMY_LAYER
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	hitbox.monitorable = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	hitbox.add_child(shape)
	add_child(hitbox)


func _build_sprite() -> void:
	if sprite_path == "":
		return
	var base := sprite_path.get_basename()
	var body_tex: Texture2D = _load_or_null(base + "_body.png")
	var leg_l_tex: Texture2D = _load_or_null(base + "_legL.png")
	var leg_r_tex: Texture2D = _load_or_null(base + "_legR.png")

	if body_tex == null or leg_l_tex == null or leg_r_tex == null:
		# 没有分层图就退化为整张
		_build_single_sprite()
		return

	_tex_w = float(body_tex.get_width())
	_tex_h = float(body_tex.get_height())
	_k = sprite_height / _tex_h
	_hip_y = -_tex_h + roundf(_tex_h * SPLIT_Y) - 3.0
	var split_x := int(roundf(_tex_w * SPLIT_X))

	_visual = Node2D.new()
	_visual.scale = Vector2(_k, _k)
	add_child(_visual)

	# 先加腿、后加身体：短裤会把腿根盖住，摆动时不会露出接缝
	var hip_offset_y := -(_hip_y + _tex_h)
	_leg_l = _add_part(
		leg_l_tex,
		Vector2(-split_x * 0.5, hip_offset_y),
		Vector2(split_x * 0.5 - _tex_w * 0.5, _hip_y))
	_leg_r = _add_part(
		leg_r_tex,
		Vector2(-_tex_w * 0.5 - split_x * 0.5, hip_offset_y),
		Vector2(split_x * 0.5, _hip_y))
	_body = _add_part(body_tex, Vector2(-_tex_w * 0.5, -_tex_h), Vector2(0.0, 0.0))


func _load_or_null(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path)


## offset：图片左上角相对 sprite 原点的偏移；pos：sprite 原点（旋转中心）
func _add_part(tex: Texture2D, offset: Vector2, pos: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = offset
	s.position = pos
	s.z_index = 1
	_visual.add_child(s)
	return s


func _build_single_sprite() -> void:
	var tex: Texture2D = load(sprite_path)
	if tex == null:
		push_error("敌人贴图加载失败: " + sprite_path)
		return
	_tex_w = float(tex.get_width())
	_tex_h = float(tex.get_height())
	_k = sprite_height / _tex_h
	_visual = Node2D.new()
	_visual.scale = Vector2(_k, _k)
	add_child(_visual)
	_body = _add_part(tex, Vector2(-_tex_w * 0.5, -_tex_h), Vector2.ZERO)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		queue_redraw()
	if not alive:
		return

	# 已经到城下：站定，持续输出攻城伤害
	if sieging:
		if _visual != null:
			_visual.modulate = Color(1.7, 1.7, 1.7) if _flash > 0.0 else Color.WHITE
		siege_damage.emit(attack_dps * delta)
		return

	progress += move_speed * delta
	remaining = lane_length - progress

	# 最后一段（快到城门时）就画到城堡前面，否则上半身会被城墙切掉
	if remaining < 80.0:
		z_index = 4

	if _visual != null:
		# 走路节奏跟速度走
		_walk_phase += delta * (3.0 + move_speed * 0.12)
		_animate_walk()
		if _has_prev:
			var dx := global_position.x - _prev_x
			if absf(dx) > 0.05:
				_face_left = dx < 0.0
		_prev_x = global_position.x
		_has_prev = true
		_visual.scale = Vector2(-_k if _face_left else _k, _k)
		_visual.modulate = Color(1.7, 1.7, 1.7) if _flash > 0.0 else Color.WHITE

	if progress_ratio >= 1.0:
		sieging = true
		# 站到城墙前面打，别被城堡挡住
		z_index = 4
		if _leg_l != null:
			_leg_l.rotation = 0.0
		if _leg_r != null:
			_leg_r.rotation = 0.0
		if _body != null:
			_body.position.y = 0.0
		reached_end.emit(self)


func _animate_walk() -> void:
	var swing := sin(_walk_phase) * LEG_SWING
	if _leg_l != null:
		_leg_l.rotation = swing
	if _leg_r != null:
		_leg_r.rotation = -swing
	if _body != null:
		_body.position.y = -absf(sin(_walk_phase)) * BODY_BOB


func take_damage(amount: float) -> void:
	if not alive:
		return
	var dealt := amount * damage_scale
	hp -= dealt
	_flash = 0.09
	queue_redraw()
	if GameData.show_damage_numbers:
		_spawn_damage_number(dealt)
	if hp <= 0.0:
		alive = false
		died.emit(self)
		queue_free()


## 冒一个伤害数字（开关在 GameData.show_damage_numbers）
func _spawn_damage_number(value: float) -> void:
	var host: Node = get_parent()
	if host == null:
		return
	var n := DAMAGE_NUMBER_SCRIPT.new()
	n.text = ("%d" % roundi(value)) if value >= 1.0 else ("%.1f" % value)
	host.add_child(n)
	n.global_position = global_position + Vector2(0.0, -sprite_height - 6.0)


func _draw() -> void:
	if _visual == null:
		var body := body_color
		if _flash > 0.0:
			body = body_color.lerp(Color.WHITE, 0.75)
		draw_circle(Vector2(0.0, 5.0), radius * 0.85, Color(0.0, 0.0, 0.0, 0.18))
		draw_circle(Vector2.ZERO, radius, body)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 24, body.darkened(0.45), 2.0)
	else:
		draw_circle(Vector2(0.0, 2.0), 9.0, Color(0.0, 0.0, 0.0, 0.16))

	if hp < max_hp:
		var w := 30.0
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		var top := (-sprite_height - 10.0) if _visual != null else (-radius - 12.0)
		draw_rect(Rect2(-w * 0.5, top, w, 5.0), Color(0.0, 0.0, 0.0, 0.45))
		draw_rect(Rect2(-w * 0.5, top, w * ratio, 5.0), Color("#6fce5a"))




