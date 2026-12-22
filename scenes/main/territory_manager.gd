class_name TerritoryManager
extends Node

const GRID_WIDTH := OwariMap.WIDTH
const GRID_HEIGHT := OwariMap.HEIGHT
const TOTAL_CELLS := OwariMap.TOTAL_LAND
const CELL_KOKU := 100
const INITIAL_CELLS := 40
const END_CELL := OwariMap.BASE_CELL
const VISION_RADIUS := OwariMap.VISION_RADIUS
const NEIGHBOR_OFFSETS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var _owned := PackedByteArray()
var _visible := PackedByteArray()
var _frontier: Dictionary = {}
var _owned_count: int = 0
var _sum_x: int = 0
var _sum_z: int = 0
var _seed_cell: Vector2i = Vector2i.ZERO


func _init() -> void:
	_owned.resize(GRID_WIDTH * GRID_HEIGHT)
	_visible.resize(GRID_WIDTH * GRID_HEIGHT)


func reset(seed_cell: Vector2i) -> void:
	_owned.fill(0)
	_visible.fill(0)
	_frontier.clear()
	_owned_count = 0
	_sum_x = 0
	_sum_z = 0
	_seed_cell = seed_cell

	var initial: Array[Vector2i] = []
	var open: Array[Vector2i] = [seed_cell]
	while initial.size() < INITIAL_CELLS and not open.is_empty():
		open.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return _initial_key(a) < _initial_key(b)
		)
		var cell: Vector2i = open.pop_front()
		if not _in_bounds(cell) or is_owned(cell) or not OwariMap.is_ownable(cell):
			continue
		_mark_owned(cell)
		initial.append(cell)
		for neighbor in _neighbors(cell):
			if not is_owned(neighbor) and not open.has(neighbor) and OwariMap.is_ownable(neighbor):
				open.append(neighbor)

	for cell in initial:
		_reveal_around(cell)
	_rebuild_frontier()
	EventBus.territory_expanded.emit(initial)
	EventBus.koku_changed.emit(total_koku(), _owned_count)


func is_owned(cell: Vector2i) -> bool:
	if not _in_bounds(cell):
		return false
	return _owned[_index(cell)] != 0


func is_visible(cell: Vector2i) -> bool:
	if not _in_bounds(cell):
		return false
	return _visible[_index(cell)] != 0


func owned_cells() -> int:
	return _owned_count


func total_koku() -> int:
	return _owned_count * CELL_KOKU


func get_owned_centroid() -> Vector2:
	if _owned_count == 0:
		return Vector2.ZERO
	return Vector2(float(_sum_x) / _owned_count, float(_sum_z) / _owned_count)


func expand_by(cell_count: int) -> Array[Vector2i]:
	var added: Array[Vector2i] = []
	var remaining := mini(cell_count, TOTAL_CELLS - _owned_count)
	for _i in range(remaining):
		if _frontier.is_empty():
			break
		var best := Vector2i(-1, -1)
		var best_key := 0
		for cell: Vector2i in _frontier:
			var key := _expand_key(cell)
			if best.x < 0 or key < best_key:
				best = cell
				best_key = key
		_frontier.erase(best)
		if not _in_bounds(best) or is_owned(best) or not OwariMap.is_ownable(best):
			continue
		_mark_owned(best)
		added.append(best)
		_reveal_around(best)
		for neighbor in _neighbors(best):
			if not is_owned(neighbor) and OwariMap.is_ownable(neighbor):
				_frontier[neighbor] = true

	if not added.is_empty():
		EventBus.territory_expanded.emit(added)
		EventBus.koku_changed.emit(total_koku(), _owned_count)
	return added


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_WIDTH and cell.y >= 0 and cell.y < GRID_HEIGHT


func _index(cell: Vector2i) -> int:
	return cell.y * GRID_WIDTH + cell.x


func _mark_owned(cell: Vector2i) -> void:
	_owned[_index(cell)] = 1
	_owned_count += 1
	_sum_x += cell.x
	_sum_z += cell.y


func _reveal_around(center: Vector2i) -> void:
	for dz in range(-VISION_RADIUS, VISION_RADIUS + 1):
		var span := VISION_RADIUS - absi(dz)
		var z := center.y + dz
		if z < 0 or z >= GRID_HEIGHT:
			continue
		for dx in range(-span, span + 1):
			var x := center.x + dx
			if x >= 0 and x < GRID_WIDTH:
				var cell := Vector2i(x, z)
				if OwariMap.is_enemy_territory(cell):
					continue
				_visible[z * GRID_WIDTH + x] = 1


func _neighbors(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset in NEIGHBOR_OFFSETS:
		var next: Vector2i = cell + offset
		if _in_bounds(next):
			result.append(next)
	return result


func _rebuild_frontier() -> void:
	_frontier.clear()
	for z in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var cell := Vector2i(x, z)
			if is_owned(cell) or not OwariMap.is_ownable(cell):
				continue
			for offset in NEIGHBOR_OFFSETS:
				if is_owned(cell + offset):
					_frontier[cell] = true
					break


func _initial_key(cell: Vector2i) -> int:
	var layer := absi(cell.x - _seed_cell.x) + absi(cell.y - _seed_cell.y)
	var center := absi(cell.x - OwariMap.CENTER.x) + absi(cell.y - OwariMap.CENTER.y)
	return ((layer * 1000 + center) * 100 + cell.y) * 100 + cell.x


func _expand_key(cell: Vector2i) -> int:
	var layer := absi(cell.x - _seed_cell.x) + absi(cell.y - _seed_cell.y)
	var center := absi(cell.x - OwariMap.CENTER.x) + absi(cell.y - OwariMap.CENTER.y)
	var row_off := absi(cell.y - OwariMap.CENTER.y)
	return (((layer * 1000 + center) * 100 + row_off) * 100 + cell.y) * 100 + cell.x
