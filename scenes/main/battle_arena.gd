extends Node3D

enum Phase { PREPARE, WAVE, EVALUATION, GAME_OVER }

const ENEMY_SCENE := preload("res://scenes/enemies/slime_enemy.tscn")
const MAX_BASE_HEALTH := 100
const BASE_WAVE_SIZE := 5
const WAVE_GROWTH := 2
const MAX_WAVE_SIZE := 35
const SPAWN_INTERVAL := 0.35
const SPAWN_JITTER := 0.12
const RATING_CELLS := {&"S": 100, &"A": 75, &"B": 50, &"C": 25}

var phase: Phase = Phase.PREPARE
var base_health: int = MAX_BASE_HEALTH
var round_number: int = 1
var spawn_cell: Vector2i = Vector2i.ZERO
var last_rating: StringName = &""
var last_cells_gained: int = 0

var _wave_enemy_count: int = 0
var _enemies_spawned: int = 0
var _enemies_killed: int = 0
var _enemies_alive: int = 0
var _hp_lost_this_round: int = 0
var _all_spawned: bool = false
var _has_last_spawn: bool = false
var _last_spawn_cell: Vector2i = Vector2i(-1, -1)

@onready var grid: GridManager = $GridManager
@onready var enemies_root: Node3D = $Enemies
@onready var portal_marker: Node3D = $PortalMarker
@onready var end_marker: Node3D = $EndMarker
@onready var camera_rig: CameraRig = $CameraRig
@onready var info_koku_label: Label = $HUD/Root/VBox/InfoKoku
@onready var info_status_label: Label = $HUD/Root/VBox/InfoStatus
@onready var wave_button: Button = $HUD/Root/VBox/WaveButton
@onready var eval_label: Label = $HUD/Root/VBox/EvalLabel


func _ready() -> void:
	randomize()
	EventBus.enemy_reached_base.connect(_on_enemy_reached_base)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.koku_changed.connect(_on_koku_changed)
	wave_button.pressed.connect(_on_primary_pressed)

	phase = Phase.PREPARE
	end_marker.position = grid.cell_to_world(GridManager.END_CELL)
	grid.territory.reset(GridManager.END_CELL)
	spawn_cell = _roll_spawn_cell()
	_last_spawn_cell = spawn_cell
	_has_last_spawn = true
	grid.set_spawn_cell(spawn_cell)
	portal_marker.position = grid.cell_to_world(spawn_cell)

	var centroid := grid.territory.get_owned_centroid()
	camera_rig.set_distance(26.0, true)
	camera_rig.focus_on_world(Vector3(centroid.x, 0.0, centroid.y), true)

	grid.interaction_enabled = true
	EventBus.spawn_cell_changed.emit(spawn_cell, round_number)
	_refresh_hud()


func _exit_tree() -> void:
	if EventBus.enemy_reached_base.is_connected(_on_enemy_reached_base):
		EventBus.enemy_reached_base.disconnect(_on_enemy_reached_base)
	if EventBus.enemy_died.is_connected(_on_enemy_died):
		EventBus.enemy_died.disconnect(_on_enemy_died)
	if EventBus.koku_changed.is_connected(_on_koku_changed):
		EventBus.koku_changed.disconnect(_on_koku_changed)


func _process(delta: float) -> void:
	portal_marker.rotation.y += delta * 1.8


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		if phase == Phase.PREPARE or phase == Phase.EVALUATION or phase == Phase.GAME_OVER:
			get_viewport().set_input_as_handled()
			_on_primary_pressed()


func _on_primary_pressed() -> void:
	match phase:
		Phase.PREPARE:
			start_round()
		Phase.EVALUATION:
			_advance_round()
		Phase.GAME_OVER:
			get_tree().reload_current_scene()
		_:
			pass


func start_round() -> void:
	if phase != Phase.PREPARE:
		return
	phase = Phase.WAVE
	_enemies_spawned = 0
	_enemies_killed = 0
	_enemies_alive = 0
	_hp_lost_this_round = 0
	_all_spawned = false
	_wave_enemy_count = mini(BASE_WAVE_SIZE + WAVE_GROWTH * (round_number - 1), MAX_WAVE_SIZE)
	EventBus.wave_started.emit(round_number, _wave_enemy_count)
	_refresh_hud()
	_spawn_wave_async()


func _spawn_wave_async() -> void:
	for i in range(_wave_enemy_count):
		if not is_inside_tree() or phase != Phase.WAVE:
			return
		_spawn_enemy()
		if i < _wave_enemy_count - 1:
			await get_tree().create_timer(SPAWN_INTERVAL).timeout
	if not is_inside_tree() or phase != Phase.WAVE:
		return
	_all_spawned = true
	_check_round_end()


func _spawn_enemy() -> void:
	var enemy := ENEMY_SCENE.instantiate() as Node3D
	var spawn_pos := grid.cell_to_world(spawn_cell)
	spawn_pos.x += randf_range(-SPAWN_JITTER, SPAWN_JITTER)
	spawn_pos.z += randf_range(-SPAWN_JITTER, SPAWN_JITTER)
	enemy.position = spawn_pos
	_enemies_spawned += 1
	_enemies_alive += 1
	enemies_root.add_child(enemy)


func _on_enemy_died(_world_position: Vector3) -> void:
	if phase != Phase.WAVE:
		return
	_enemies_killed += 1
	_enemies_alive = maxi(_enemies_alive - 1, 0)
	_check_round_end()


func _on_enemy_reached_base(damage: int) -> void:
	if phase != Phase.WAVE:
		return
	_hp_lost_this_round += damage
	_enemies_alive = maxi(_enemies_alive - 1, 0)
	base_health = maxi(base_health - damage, 0)
	EventBus.base_health_changed.emit(base_health, MAX_BASE_HEALTH)
	_refresh_hud()
	if base_health <= 0:
		_enter_game_over()
	else:
		_check_round_end()


func _check_round_end() -> void:
	if phase == Phase.WAVE and _all_spawned and _enemies_alive <= 0:
		_evaluate_round()


func _evaluate_round() -> void:
	phase = Phase.EVALUATION
	grid.interaction_enabled = false
	var spawned := maxi(_enemies_spawned, 1)
	var kill_ratio := float(_enemies_killed) / float(spawned)
	var defense_ratio := clampf(1.0 - float(_hp_lost_this_round) / float(MAX_BASE_HEALTH), 0.0, 1.0)
	var score := 0.7 * kill_ratio + 0.3 * defense_ratio
	var rating: StringName = &"C"
	if score >= 0.9:
		rating = &"S"
	elif score >= 0.75:
		rating = &"A"
	elif score >= 0.6:
		rating = &"B"
	var added := grid.territory.expand_by(int(RATING_CELLS[rating]))
	last_rating = rating
	last_cells_gained = added.size()
	eval_label.text = "Round %d Evaluation\nRating: %s\nDefeated: %d / %d\nTerritory +%d cells (+%s koku)" % [
		round_number,
		String(rating),
		_enemies_killed,
		_enemies_spawned,
		last_cells_gained,
		_fmt(last_cells_gained * TerritoryManager.CELL_KOKU),
	]
	eval_label.visible = true
	EventBus.round_evaluated.emit(round_number, _enemies_killed, _enemies_spawned, base_health, last_cells_gained, rating)
	_refresh_hud()


func _advance_round() -> void:
	if phase != Phase.EVALUATION:
		return
	phase = Phase.PREPARE
	round_number += 1
	eval_label.visible = false
	eval_label.text = ""
	spawn_cell = _roll_spawn_cell()
	_last_spawn_cell = spawn_cell
	_has_last_spawn = true
	grid.set_spawn_cell(spawn_cell)
	portal_marker.position = grid.cell_to_world(spawn_cell)
	EventBus.spawn_cell_changed.emit(spawn_cell, round_number)
	grid.interaction_enabled = true
	_refresh_hud()


func _enter_game_over() -> void:
	phase = Phase.GAME_OVER
	grid.interaction_enabled = false
	eval_label.text = "Defeat\nBase destroyed"
	eval_label.visible = true
	_refresh_hud()


func _roll_spawn_cell() -> Vector2i:
	var dist := _distance_from_territory()
	var reachable := _reachable_from_base()
	var preferred: Array[Vector2i] = []
	var near: Array[Vector2i] = []
	var enemy_fallback: Array[Vector2i] = []
	var any_fallback: Array[Vector2i] = []
	for z in range(GridManager.GRID_HEIGHT):
		for x in range(GridManager.GRID_WIDTH):
			var cell := Vector2i(x, z)
			var idx := z * GridManager.GRID_WIDTH + x
			var d := dist[idx]
			if d <= 0 or reachable[idx] == 0:
				continue
			if cell == GridManager.END_CELL or grid.territory.is_owned(cell) or grid.astar.is_point_solid(cell):
				continue
			if _has_last_spawn and cell == _last_spawn_cell:
				continue
			if OwariMap.is_enemy_land(cell):
				enemy_fallback.append(cell)
				if d <= 15:
					near.append(cell)
					if d >= 8:
						preferred.append(cell)
			else:
				any_fallback.append(cell)
	var pool: Array[Vector2i] = preferred
	if pool.is_empty():
		pool = near
	if pool.is_empty():
		pool = enemy_fallback
	if pool.is_empty():
		pool = any_fallback
	if pool.is_empty():
		return GridManager.END_CELL
	return pool[randi() % pool.size()]


func _reachable_from_base() -> PackedByteArray:
	var w := GridManager.GRID_WIDTH
	var h := GridManager.GRID_HEIGHT
	var reach := PackedByteArray()
	reach.resize(w * h)
	reach[GridManager.END_CELL.y * w + GridManager.END_CELL.x] = 1
	var queue: Array[Vector2i] = [GridManager.END_CELL]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for offset in TerritoryManager.NEIGHBOR_OFFSETS:
			var next: Vector2i = cell + offset
			if not grid.is_in_bounds(next):
				continue
			var idx := next.y * w + next.x
			if reach[idx] != 0 or grid.astar.is_point_solid(next):
				continue
			reach[idx] = 1
			queue.append(next)
	return reach


func _distance_from_territory() -> PackedInt32Array:
	var w := GridManager.GRID_WIDTH
	var h := GridManager.GRID_HEIGHT
	var dist := PackedInt32Array()
	dist.resize(w * h)
	dist.fill(-1)
	var queue: Array[Vector2i] = []
	for z in range(h):
		for x in range(w):
			var cell := Vector2i(x, z)
			if grid.territory.is_owned(cell):
				dist[z * w + x] = 0
				queue.append(cell)
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		var next_dist := dist[cell.y * w + cell.x] + 1
		for offset in TerritoryManager.NEIGHBOR_OFFSETS:
			var next: Vector2i = cell + offset
			if not grid.is_in_bounds(next):
				continue
			var idx := next.y * w + next.x
			if dist[idx] >= 0 or grid.astar.is_point_solid(next):
				continue
			dist[idx] = next_dist
			queue.append(next)
	return dist


func _on_koku_changed(_koku: int, _cells: int) -> void:
	_refresh_hud()


func _refresh_hud() -> void:
	var cells := grid.territory.owned_cells()
	var koku := grid.territory.total_koku()
	info_koku_label.text = "Koku: %s / %s  (%s / %s cells)" % [
		_fmt(koku),
		_fmt(TerritoryManager.TOTAL_CELLS * TerritoryManager.CELL_KOKU),
		_fmt(cells),
		_fmt(TerritoryManager.TOTAL_CELLS),
	]
	info_status_label.text = "Round: %d    Base HP: %d / %d" % [round_number, base_health, MAX_BASE_HEALTH]
	match phase:
		Phase.PREPARE:
			wave_button.text = "Start Round (Space)"
			wave_button.disabled = false
		Phase.WAVE:
			wave_button.text = "Wave %d..." % round_number
			wave_button.disabled = true
		Phase.EVALUATION:
			wave_button.text = "Next Round (Space)"
			wave_button.disabled = false
		Phase.GAME_OVER:
			wave_button.text = "Restart"
			wave_button.disabled = false


func _fmt(value: int) -> String:
	var s := str(value)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out
