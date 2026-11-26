extends Node2D
## 三条进攻路线 + 表驱动波次。没有炮塔、没有建造、不判胜。
## 敌人从三条路的入口出生，走到城堡按各自的 leak_damage 扣命；生命归零则失败。

const ENEMY_SCRIPT := preload("res://scripts/enemy.gd")
const MAP_SCRIPT := preload("res://scripts/map_view.gd")
const WAVE_MANAGER_SCRIPT := preload("res://scripts/wave_manager.gd")
const HUD_SCRIPT := preload("res://scripts/hud.gd")
const TOWER_SCRIPT := preload("res://scripts/tower.gd")

## 左路：左边缘 → 沿左边上去 → 横穿顶部 → 撞进城堡左上
const LANE_LEFT: Array[Vector2] = [
	Vector2(-60, 320), Vector2(192, 320), Vector2(192, 128), Vector2(412, 128),
]
## 右路：右边缘 → 沿右边上去 → 横穿顶部 → 撞进城堡右上
const LANE_RIGHT: Array[Vector2] = [
	Vector2(1340, 320), Vector2(1088, 320), Vector2(1088, 128), Vector2(868, 128),
]
## 下路：底部中间 → 绕一小圈 → 从城门下方进城
const LANE_BOTTOM: Array[Vector2] = [
	Vector2(640, 820), Vector2(640, 640), Vector2(896, 640),
	Vector2(896, 448), Vector2(640, 448), Vector2(640, 384),
]
const LANES := [LANE_LEFT, LANE_RIGHT, LANE_BOTTOM]

## 路"画"到城墙里面的终点：让路和城堡接上，不悬空
const ROAD_ENDS: Array[Vector2] = [
	Vector2(640, 128), Vector2(760, 128), Vector2(640, 380),
]

## 六座固定箭塔的位置（按你图上标的红框换算成游戏坐标）
const TOWER_POSITIONS: Array[Vector2] = [
	Vector2(458, 178),   # 左墙
	Vector2(545, 253),   # 左下，旗子旁
	Vector2(736, 261),   # 右下，屋顶右侧
	Vector2(812, 84),    # 右上角
	Vector2(823, 183),   # 右墙
	Vector2(472, 65),    # 左上角
]

## 两座炮楼：城堡左右两侧的城墙下段
const CANNON_POSITIONS: Array[Vector2] = [
	Vector2(452, 258), Vector2(818, 267),
]
const CANNON_CONFIG := {
	"damage": 8.0,
	"range": 260.0,
	"cooldown": 1.3,
	"color": Color("#8b3a2f"),
	"radius": 18.0,
	"bullet_color": Color("#ffc26a"),
	"heavy": true,
}

## 道路外观：土色路面 + 1px 黑描边，宽度和主城城门一致（40px）
const ROAD_WIDTH := 40.0
const ROAD_COLOR := Color("#b78f5c")
const ROAD_EDGE_COLOR := Color("#0a0605")
## 拐弯处的圆角半径（越大转弯越缓）
const TURN_RADIUS := 56.0

## 主城贴图：贴图底边中点对齐 CASTLE_BOTTOM，宽度按 CASTLE_WIDTH 缩放。
const CASTLE_TEX := "res://assets/buildings/castle2.png"
const CASTLE_WIDTH := 430.0
const CASTLE_BOTTOM := Vector2(640.0, 380.0)

var castle_hp := GameData.CASTLE_HP
var castle_max := GameData.CASTLE_HP
var game_over := false
var won := false
var elapsed := 0.0

var map_view: Node2D
var wave_manager: Node
var hud: CanvasLayer
var paths: Array[Path2D] = []
var towers: Array = []
var selected_tower: Node = null
var gold := 120



var sim_mode := false
var shot_mode := false
var fs_check := false
var unit_check := false
var ring_check := false
var tower_check := false
var explode_check := false
var damage_check := false
var pause_checked := false
var shot_done := false

var spawned := 0
var leaked := 0
var killed := 0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	get_tree().paused = false
	sim_mode = args.has("--sim")
	shot_mode = args.has("--shot")
	fs_check = args.has("--fs-check")
	unit_check = args.has("--unit-check")
	ring_check = args.has("--ring-check")
	tower_check = args.has("--tower-check")
	explode_check = args.has("--explode-check")
	damage_check = args.has("--damage-check")
	if args.has("--level1"):
		GameData.no_enemies = true
	if sim_mode:
		Engine.time_scale = 8.0

	_build_map()
	_build_roads()
	_build_paths()
	_build_castle()
	_build_towers()
	if not GameData.no_enemies:
		_setup_waves()
	_build_hud()
	hud.settings_panel.opened.connect(_on_settings_opened)
	hud.settings_panel.closed.connect(_on_settings_closed)
	hud.settings_panel.menu_requested.connect(_on_back_to_menu)
	if OS.get_cmdline_user_args().has("--settings-open"):
		hud.settings_panel.open()

	if GameData.no_enemies:
		print("READY ok | 无敌人关卡 | 路线=%d" % paths.size())
		return

	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.spawn_requested.connect(_on_spawn_requested)
	wave_manager.wave_cleared.connect(_on_wave_cleared)
	wave_manager.all_waves_cleared.connect(_on_all_waves_cleared)
	wave_manager.start()
	print("READY ok | 波次=%d 路线=%d" % [wave_manager.waves.size(), paths.size()])


func _build_map() -> void:
	map_view = MAP_SCRIPT.new()
	map_view.show_base = false
	add_child(map_view)


func _build_roads() -> void:
	var roads := Node2D.new()
	roads.name = "Roads"
	add_child(roads)
	for i in range(LANES.size()):
		# 画的路延伸到城墙里，和城堡接上；敌人仍走 LANES 那条（终点在墙外）
		var lane: Array = LANES[i].duplicate()
		lane[lane.size() - 1] = ROAD_ENDS[i]
		var pts := _fillet(lane, TURN_RADIUS)
		_make_road_line(roads, pts, ROAD_WIDTH + 2.0, ROAD_EDGE_COLOR, -9)
		_make_road_line(roads, pts, ROAD_WIDTH, ROAD_COLOR, -8)


## 把折线拐角替换成圆弧（二次贝塞尔近似），让路转弯是平滑的
func _fillet(points: Array, radius: float, segments: int = 8) -> Array:
	if points.size() < 3:
		return points.duplicate()
	var out: Array = [points[0]]
	for i in range(1, points.size() - 1):
		var prev: Vector2 = points[i - 1]
		var cur: Vector2 = points[i]
		var nxt: Vector2 = points[i + 1]
		var len_in := prev.distance_to(cur)
		var len_out := cur.distance_to(nxt)
		var r := minf(radius, minf(len_in, len_out) * 0.45)
		var a := cur + (prev - cur).normalized() * r
		var b := cur + (nxt - cur).normalized() * r
		for s in range(segments + 1):
			var t := float(s) / float(segments)
			var p1 := a.lerp(cur, t)
			var p2 := cur.lerp(b, t)
			out.append(p1.lerp(p2, t))
	out.append(points[points.size() - 1])
	return out


func _make_road_line(parent: Node, pts: Array, width: float, color: Color, z: int) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array(pts)
	line.width = width
	line.default_color = color
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.antialiased = true
	line.z_index = z
	parent.add_child(line)


func _build_paths() -> void:
	for lane in LANES:
		var p := Path2D.new()
		var curve := Curve2D.new()
		for pt in _fillet(lane, TURN_RADIUS):
			curve.add_point(pt)
		p.curve = curve
		add_child(p)
		paths.append(p)


func _build_castle() -> void:
	var tex: Texture2D = load(CASTLE_TEX)
	if tex == null:
		push_error("城堡贴图加载失败: " + CASTLE_TEX)
		return
	var sprite := Sprite2D.new()
	sprite.name = "Castle"
	sprite.texture = tex
	sprite.centered = false
	var k := CASTLE_WIDTH / float(tex.get_width())
	sprite.scale = Vector2(k, k)
	var height := float(tex.get_height()) * k
	sprite.position = CASTLE_BOTTOM - Vector2(CASTLE_WIDTH * 0.5, height)
	sprite.z_index = 2
	add_child(sprite)


func _build_towers() -> void:
	var towers_root := Node2D.new()
	towers_root.name = "Towers"
	add_child(towers_root)
	for p in TOWER_POSITIONS:
		_add_tower(towers_root, p, {})
	for p in CANNON_POSITIONS:
		_add_tower(towers_root, p, CANNON_CONFIG)

	var bullets_root := Node2D.new()
	bullets_root.name = "Bullets"
	bullets_root.add_to_group("bullets_root")
	add_child(bullets_root)


func _add_tower(parent: Node, pos: Vector2, cfg: Dictionary) -> void:
	var t := TOWER_SCRIPT.new()
	if not cfg.is_empty():
		t.base_damage = float(cfg.get("damage", t.base_damage))
		t.base_range = float(cfg.get("range", t.base_range))
		t.base_cooldown = float(cfg.get("cooldown", t.base_cooldown))
		t.tower_color = cfg.get("color", t.tower_color)
		t.tower_radius = float(cfg.get("radius", t.tower_radius))
		t.bullet_color = cfg.get("bullet_color", t.bullet_color)
		t.heavy = bool(cfg.get("heavy", false))
	parent.add_child(t)
	t.global_position = pos
	if t.heavy:
		t.title = "炮楼"
		t.max_level = 4
		t.upgrade_costs = [80, 160, 320]
	t.range_selected.connect(_on_tower_range_selected)
	towers.append(t)


## 点某座塔：显示它自己的范围圈；蓝色箭塔额外弹出升级面板，红色投石车不弹
func _on_tower_range_selected(tower: Node) -> void:
	for tw in towers:
		if is_instance_valid(tw):
			tw.show_range(tw == tower)
	selected_tower = tower
	_refresh_tower_panel()


func _refresh_tower_panel() -> void:
	if hud == null or not is_instance_valid(selected_tower):
		return
	var t = selected_tower
	if t.is_maxed():
		hud.show_tower_panel(t.title, t.global_position, t.level, t.damage, t.attack_range, 0, false, true)
	else:
		var cost: int = t.upgrade_cost()
		hud.show_tower_panel(t.title, t.global_position, t.level, t.damage, t.attack_range, cost, gold >= cost, false)


func _on_upgrade_requested() -> void:
	if not is_instance_valid(selected_tower):
		return
	var t = selected_tower
	if t.is_maxed():
		return
	var cost: int = t.upgrade_cost()
	if gold < cost:
		return
	gold -= cost
	t.upgrade()
	_refresh_tower_panel()


func _hide_all_ranges() -> void:
	for tw in towers:
		if is_instance_valid(tw):
			tw.show_range(false)
	selected_tower = null
	if hud != null:
		hud.hide_tower_panel()


func _setup_waves() -> void:
	wave_manager = WAVE_MANAGER_SCRIPT.new()
	wave_manager.name = "WaveManager"
	add_child(wave_manager)


func _build_hud() -> void:
	hud = HUD_SCRIPT.new()
	hud.name = "HUD"
	add_child(hud)
	hud.upgrade_requested.connect(_on_upgrade_requested)


func _process(delta: float) -> void:
	elapsed += delta
	_update_hud()

	if OS.get_cmdline_user_args().has("--pause-check") and elapsed > 0.3 and not pause_checked:
		pause_checked = true
		hud.settings_panel.open()
		print("PAUSECHECK 打开面板 paused=%s（应为 true）" % str(get_tree().paused))
		await get_tree().create_timer(0.3).timeout
		hud.settings_panel.close()
		print("PAUSECHECK 关闭面板 paused=%s（应为 false）" % str(get_tree().paused))
		hud.settings_panel.menu_requested.emit()
		print("PAUSECHECK 已发返回主界面信号")
		return

	if damage_check and elapsed > 0.3:
		damage_check = false
		_on_spawn_requested({"unit": "散兵"})
		await get_tree().process_frame
		var list := get_tree().get_nodes_in_group("enemies")
		if list.is_empty():
			print("DAMAGECHECK 没有敌人")
			get_tree().quit()
			return
		var e = list[0]
		GameData.show_damage_numbers = true
		e.take_damage(1.0)
		await get_tree().process_frame
		var on_count := get_tree().get_nodes_in_group("damage_numbers").size()
		GameData.show_damage_numbers = false
		e.take_damage(1.0)
		await get_tree().process_frame
		var off_count := get_tree().get_nodes_in_group("damage_numbers").size()
		print("DAMAGECHECK 开=%d 个飘字，关=%d 个（关的时候不应增加）" % [on_count, off_count])
		get_tree().quit()
		return
	if explode_check and elapsed > 0.5:
		explode_check = false
		_on_spawn_requested({"unit": "散兵"})
		await get_tree().process_frame
		var group := get_tree().get_nodes_in_group("enemies")
		if group.is_empty():
			print("EXPLODECHECK 没有敌人")
			get_tree().quit()
			return
		var e = group[0]
		var hp_before: float = e.hp
		var shell = load("res://scripts/bullet.gd").new()
		shell.damage = 2.0
		shell.homing = false
		shell.has_landing = true
		shell.landing = e.global_position + Vector2(30.0, 0.0)
		shell.explode_on_land = true
		shell.explode_radius = 120.0
		shell.fuse_time = 0.3
		shell.speed = 400.0
		shell.direction = Vector2.RIGHT
		var host: Node = get_tree().get_first_node_in_group("bullets_root")
		host.add_child(shell)
		shell.global_position = shell.landing - Vector2(100.0, 0.0)
		await get_tree().create_timer(1.5).timeout
		var hp_after := -1.0
		if is_instance_valid(e):
			hp_after = e.hp
		print("EXPLODECHECK hp %.1f → %.1f（应减 2.0，或敌人被炸死）" % [hp_before, hp_after])
		get_tree().quit()
		return
	if tower_check and elapsed > 0.3:
		tower_check = false
		gold = 10000
		var cannon = towers[towers.size() - 1]
		_on_tower_range_selected(cannon)
		for i in 5:
			print("CANNON lv=%d dmg=%.2f range=%.0f cd=%.3f cost=%d maxed=%s explode=%s homing=%s btn_vis=%s btn_dis=%s" % [
				cannon.level, cannon.damage, cannon.attack_range, cannon.cooldown_time,
				cannon.upgrade_cost(), str(cannon.is_maxed()),
				str(cannon.explode_shells), str(cannon.homing_shells),
				str(hud.upgrade_btn.visible), str(hud.upgrade_btn.disabled)])
			_on_upgrade_requested()
		print("gold=%d" % gold)
		# 钱不够：把金币压到 10，选回 Lv1 的箭塔看灰按钮
		gold = 10
		_on_tower_range_selected(towers[0])
		print("ARROW lv=%d cost=%d btn_vis=%s btn_dis=%s" % [
			towers[0].level, towers[0].upgrade_cost(), str(hud.upgrade_btn.visible), str(hud.upgrade_btn.disabled)])
		get_tree().quit()
		return
	if ring_check and elapsed > 1.0:
		ring_check = false
		if not towers.is_empty():
			_on_tower_range_selected(towers[towers.size() - 1])
	if unit_check and elapsed > 0.2:
		unit_check = false
		_run_unit_check()
		return

	if fs_check and elapsed > 0.3:
		fs_check = false
		print("FS before mode=%d size=%s" % [DisplayServer.window_get_mode(), str(DisplayServer.window_get_size())])
		_toggle_fullscreen()
		print("FS after  mode=%d size=%s" % [DisplayServer.window_get_mode(), str(DisplayServer.window_get_size())])
		get_tree().quit()
		return

	if shot_mode and not shot_done and elapsed > 10.0:
		shot_done = true
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		print("SHOT err=%d size=%s" % [img.save_png("res://shot_frame.png"), img.get_size()])
		get_tree().quit()

	if GameData.no_enemies and OS.get_cmdline_user_args().has("--level-check") and elapsed > 2.0:
		print("LEVELCHECK1 敌人数量=%d（应为 0） 波次管理器=%s" % [
			get_tree().get_nodes_in_group("enemies").size(), str(wave_manager)])
		get_tree().quit()
		return

	if sim_mode and (game_over or elapsed > 900.0):
		print("SUMMARY spawned=%d arrived=%d castle=%.0f/%.0f wave=%d game_over=%s won=%s" % [
			spawned, leaked, castle_hp, castle_max, (wave_manager.wave_index + 1) if wave_manager != null else -1, str(game_over), str(won)])
		get_tree().quit()


func _on_settings_opened() -> void:
	if shot_mode:
		return
	get_tree().paused = true


func _on_settings_closed() -> void:
	get_tree().paused = false


func _on_back_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _update_hud() -> void:
	if hud == null:
		return
	var wave_index := -1
	var wave_total := 0
	if wave_manager != null:
		wave_index = wave_manager.wave_index
		wave_total = wave_manager.waves.size()
	hud.set_stats(maxf(castle_hp, 0.0), castle_max, wave_index, wave_total, gold)


func _run_unit_check() -> void:
	for unit_name in GameData.UNIT_TYPES:
		_on_spawn_requested({"unit": unit_name})
	for e in get_tree().get_nodes_in_group("enemies"):
		print("CHECK %s | hp=%.1f speed=%.1f gold=%d attack=%.1f dmgScale=%.2f" % [
			e.sprite_path.get_file(), e.max_hp, e.move_speed, e.reward, e.attack_dps, e.damage_scale])
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if sim_mode:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			_toggle_fullscreen()
			return
		if event.keycode == KEY_R:
			get_tree().reload_current_scene()
			return
	# 点击：命中某座塔就只亮它自己的范围圈，点空地全关
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var picked: Node = null
		var best := INF
		var pos := get_global_mouse_position()
		for tw in towers:
			if not is_instance_valid(tw):
				continue
			var d: float = tw.global_position.distance_to(pos)
			if d <= tw.tower_radius + 12.0 and d < best:
				best = d
				picked = tw
		if picked != null:
			_on_tower_range_selected(picked)
		else:
			_hide_all_ranges()


func _toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _on_spawn_requested(cfg: Dictionary) -> void:
	if paths.is_empty():
		return
	var unit_name := String(cfg.get("unit", ""))
	var info: Dictionary = GameData.UNIT_TYPES.get(unit_name, {})
	if info.is_empty():
		push_error("未知兵种: " + unit_name)
		return
	var lane: Path2D = paths[spawned % paths.size()]
	var e := ENEMY_SCRIPT.new()
	e.setup({
		"hp": info.hp,
		"speed": info.speed,
		"reward": info.gold,
		"tex": info.tex,
		"height": info.height,
		"damage_scale": info.get("damage_scale", 1.0),
		"attack": info.get("attack", 1.0),
	})
	e.lane_length = lane.curve.get_baked_length()
	e.reached_end.connect(_on_reached_end)
	e.siege_damage.connect(_on_siege_damage)
	e.died.connect(_on_enemy_died)
	lane.add_child(e)
	spawned += 1


## 兵走到城下：不再消失，留在原地输出
func _on_reached_end(_e: Node) -> void:
	leaked += 1
	if wave_manager != null:
		wave_manager.on_enemy_removed()


func _on_siege_damage(amount: float) -> void:
	if game_over:
		return
	castle_hp = maxf(0.0, castle_hp - amount)
	if castle_hp <= 0.0:
		_lose()


func _win() -> void:
	if game_over:
		return
	game_over = true
	won = true
	if wave_manager != null:
		wave_manager.stop()
	hud.show_result("七波清空，主城守住了！\n按 R 再来一局")


func _lose() -> void:
	if game_over:
		return
	game_over = true
	won = false
	if wave_manager != null:
		wave_manager.stop()
	hud.show_result("主城被攻破\n按 R 重开")


func _on_enemy_died(e: Node) -> void:
	killed += 1
	gold += int(e.reward)
	if wave_manager != null:
		wave_manager.on_enemy_removed()


func _on_wave_started(index: int, total: int) -> void:
	hud.show_banner("第 %d / %d 波" % [index + 1, total])


func _on_wave_cleared(index: int) -> void:
	hud.show_banner("第 %d 波已清空" % [index + 1])


func _on_all_waves_cleared() -> void:
	_win()





































