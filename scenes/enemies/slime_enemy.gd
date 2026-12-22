extends CharacterBody3D

@export var move_speed: float = 3.0
@export var max_health: int = 30
@export var base_damage: int = 10

var current_health: int = 0
var _grid: GridManager
var _path: Array[Vector2i] = []
var _path_index: int = 0
var _dead: bool = false
var _bob_time: float = 0.0

@onready var _mesh: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	current_health = max_health
	_grid = get_tree().get_first_node_in_group(&"grid_manager") as GridManager
	EventBus.block_placed.connect(_on_block_placed)
	_recalculate_path()


func _exit_tree() -> void:
	if EventBus.block_placed.is_connected(_on_block_placed):
		EventBus.block_placed.disconnect(_on_block_placed)


func _on_block_placed(_cell: Vector2i) -> void:
	_recalculate_path()


func _recalculate_path() -> void:
	if _grid == null:
		return
	_path = _grid.find_path_from_world(global_position)
	_path_index = 0


func _physics_process(delta: float) -> void:
	_bob_time += delta
	_mesh.position.y = 0.28 + absf(sin(_bob_time * 6.0)) * 0.04
	if _dead or _path.is_empty() or _grid == null:
		return

	var target_cell := _path[_path_index]
	var target := _grid.cell_to_world(target_cell)
	target.y = global_position.y
	var to_target := target - global_position
	var step := move_speed * delta
	if to_target.length() <= step:
		global_position = target
		if _path_index >= _path.size() - 1:
			_reach_base()
		else:
			_path_index += 1
	else:
		global_position += to_target.normalized() * step


func _reach_base() -> void:
	if _dead:
		return
	_dead = true
	EventBus.enemy_reached_base.emit(base_damage)
	queue_free()


func take_damage(amount: int) -> void:
	if _dead:
		return
	current_health -= amount
	if current_health <= 0:
		_dead = true
		EventBus.enemy_died.emit(global_position)
		queue_free()
		return
	_mesh.scale = Vector3(1.25, 0.8, 1.25)
	var tween := create_tween()
	tween.tween_property(_mesh, "scale", Vector3.ONE, 0.15)
