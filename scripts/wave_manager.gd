extends Node
## 波次管理：直接读 GameData.WAVES 表。
## 每 1 秒放一只，一波清空后等 3 秒开下一波，七波清完算赢。

signal spawn_requested(cfg: Dictionary)
signal wave_started(index: int, total: int)
signal wave_cleared(index: int)
signal all_waves_cleared()

const SPAWN_INTERVAL := 1.0
const REST_BETWEEN_WAVES := 3.0
const FIRST_WAVE_DELAY := 2.0

var waves: Array = []
var wave_index := -1
var alive_count := 0
var running := false
var finished := false

var _queue: Array = []
var _spawn_timer := 0.0
var _rest_timer := 0.0
var _state := "idle"


func _ready() -> void:
	waves = GameData.WAVES


func start() -> void:
	if waves.is_empty():
		push_error("WaveManager: WAVES 表是空的")
		return
	running = true
	_state = "resting"
	_rest_timer = FIRST_WAVE_DELAY


func stop() -> void:
	running = false


func on_enemy_removed() -> void:
	if alive_count > 0:
		alive_count -= 1


func current_wave() -> Dictionary:
	if wave_index < 0 or wave_index >= waves.size():
		return {}
	return waves[wave_index]


func _process(delta: float) -> void:
	if not running or finished:
		return
	match _state:
		"resting":
			_rest_timer -= delta
			if _rest_timer <= 0.0:
				_start_next_wave()
		"spawning":
			_spawn_timer -= delta
			if _spawn_timer <= 0.0:
				_spawn_next()
		"waiting_clear":
			if alive_count <= 0:
				_wave_finished()


## 把 {兵种: 数量} 展开成出怪序列（按表里的顺序）
func _build_queue(wave: Dictionary) -> Array:
	var queue: Array = []
	for unit_name in wave:
		var count := int(wave[unit_name])
		for i in count:
			queue.append(unit_name)
	return queue


func _start_next_wave() -> void:
	wave_index += 1
	_queue = _build_queue(current_wave())
	_spawn_timer = 0.0
	_state = "spawning"
	wave_started.emit(wave_index, waves.size())


func _spawn_next() -> void:
	if _queue.is_empty():
		_state = "waiting_clear"
		return
	var unit_name: String = _queue.pop_front()
	_spawn_timer = SPAWN_INTERVAL
	alive_count += 1
	spawn_requested.emit({"unit": unit_name})


func _wave_finished() -> void:
	wave_cleared.emit(wave_index)
	if wave_index + 1 >= waves.size():
		finished = true
		_state = "done"
		all_waves_cleared.emit()
	else:
		_state = "resting"
		_rest_timer = REST_BETWEEN_WAVES
