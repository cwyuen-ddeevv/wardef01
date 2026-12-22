class_name OwariMap
extends RefCounted

enum Terrain { PLAIN, BRIDGE, RIVER, MOUNTAIN, SEA, FOREIGN }

const WIDTH := 140
const HEIGHT := 80
const TOTAL_LAND := 4700
const VISION_RADIUS := 5
const CORE_RECT := Rect2i(16, 10, 100, 70)
const BASE_CELL := Vector2i(112, 36)
const CENTER := Vector2i(67, 39)

const _ROWS: PackedStringArray = [
	"ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff^fffffffffffffffffffffffffffffffffffffffffffffffff~~ffffffffffffffffffffff",
	"ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff^^^^^^^^^^^^^fffffffffffffffffffffffffffffffff^^^^^^^fff~~ffffffffffffffffffffff",
	"fffffffffffffffffffff^^^^^^^ffffffffffffffffffffffffffffff^^^^^^^^^^^^^^^^^ffffffffffffffff^^^^^^^fffffff^^^^^^^^^ff~~ffffffffffffffffffffff",
	"fffffffffffffffffff^^^^^^^^^^^ffffffffffffffffffffffffffffff^^^^^^^^^^^^^fffffffffffffff^^^^^^^^^^^^^fffff^^^^^^^fff~~ffffffffffffffffffffff",
	"ffffffffffffffffff^^^^^^^^^^^^^fffffffffffffffffffffffffffffffffff^ffffffffffffffffffff^^^^^^^^^^^^^^^ffffffffffffff~~ffffffffffffffffffffff",
	"fffffffffffffffffff^^^^^^^^^^^ffffffffffffffffffffffffffffffffffffffffffffffffffffffffff^^^^^^^^^^^^^fffffffffffffff~~ffffff^^^^^^^fffffffff",
	"fffffffffffffffffffff^^^^^^^fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff^^^^^^^ffffffffffffffffff~~ffff^^^^^^^^^^^fffffff",
	"ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff~~fff^^^^^^^^^^^^^ffffff",
	"ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff~~ffff^^^^^^^^^^^fffffff",
	"fff^ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff~~ffffff^^^^^^^fffffffff",
	"ff^^^fffffffffffff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^fff^^^^^^^^^^fff^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^~~ffffffffffffffffffffff",
	"f^^^^^ffffffffffff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^fff^^^^^^^^^^fff^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^~~ffffffffffffffffffffff",
	"f^^^^^fffffffffffff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^............^^^^^fff^^^^^^~^^^^^^^^^^^^^^^^^^^^^~^^^^^^^^^^^~~ffffffffffffffffffffff",
	"f^^^^^fffffffffffff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^....................fff^^^^^^~^^^^^^^^^^^^^^^^^^^^^~^^^^^^^^^^^~~ffffffffffffffffffffff",
	"ff^^^ffffffffffffff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^................................~...........^^^^^^^^^^~^^^^^^^^^..~~ffffffffffffffffffffff",
	"fff^fffffffffffffff~~....................^^^......................................~...............^^^^^^~^^^^^^.....~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~.............................................................~.....................~...........~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~.............................................................~.....................~...........~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~............................................................~..........^^^^........~...........~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~...........................................................~.........^^^^^^^^.....~............~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~...........................................................~........^^^^^^^^^^....~............~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~...........................................................~.........^^^^^^^^.....~............~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~..........................................................~............^^^^......~.............~~ffffffffffffffffffffff",
	"ffffffffffffffffff~~..........................................................~.......................~.............~~fffffffffffffffff^ffff",
	"fffff^ffffffffffff~~..........................................................~.......................~.............~~fffffffffffffff^^^^^ff",
	"ffff^^^fffffffffff~~..........................................................~.......................~.............~~ffffffffffffff^^^^^^^f",
	"fff^^^^^fffffffff~~..........................................................~........................~.............~~ffffffffffffff^^^^^^^f",
	"fff^^^^^fffffffff~~.........................................................b..........................~............~~fffffffffffff^^^^^^^^^",
	"ff^^^^^^^ffffffff~~.........................................................~..........................~............~~ffffffffffffff^^^^^^^f",
	"fff^^^^^fffffffff~~........................................................~...........................~............~~ffffffffffffff^^^^^^^f",
	"fff^^^^^fffffffff~~........................................................~............................b...........~~fffffffffffffff^^^^^ff",
	"ffff^^^ffffffffff~~.......................................................~.............................~...........~~fffffffffffffffff^ffff",
	"fffff^fffffffffff~~......................................................~..............................~...........~~ffffffffffffffffffffff",
	"fffffffffffffffff~~......................................................~..............................~...........~~ffffffffffffffffffffff",
	"fffffffffffffffffff.....................................................~...............................~...........~~ffffffffffffffffffffff",
	"fffffffffffffffff~~....................................................~...............................~............~~ffffffffffffffffffffff",
	"fffffffffffffffff~~...................................................~................................~............ffffffffffffffffffffffff",
	"ffffffffffffffffff~~..................................................~................................~............~~ffffffffffffffffffffff",
	"ffffffffffffffffff~~.................................................b................................~.............~~ffffffffffffffffffffff",
	"ffffffffffffffffff~~................................................~.................................~.............~~ffffffffffffffffffffff",
	"ffffffffffffffffff~~...............................................~..................................~.............~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~.............................................~...................................~.............~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~............................................~....................................~.............~~ffffffffffffffffffffff",
	"fffffffffffffffffff~~...........................................~....................................~..............~~fffff^ffffffffffffffff",
	"ffffffff^ffffffffff~~..........................................~.....................................~..............~~fff^^^^^ffffffffffffff",
	"fffffff^^^fffffffff~~.........................................~......................................~..............~~ff^^^^^^^fffffffffffff",
	"ffffff^^^^^ffffffff~~.......................................~~......................................b...............~~f^^^^^^^^^ffffffffffff",
	"ffffff^^^^^ffffffff~~......................................~........................................~...............~~ff^^^^^^^fffffffffffff",
	"fffff^^^^^^^fffffff~~....................................~~.........................................~...............~~fff^^^^^ffffffffffffff",
	"ffffff^^^^^ffffffff~~...................................b...........................................~...............~~fffff^ffffffffffffffff",
	"ffffff^^^^^ffffffffff................................~~~............................................~...............~~ffffffffffffffffffffff",
	"fffffff^^^fffffffff~~...............................~...............................................~...............~~ffffffffffffffffffffff",
	"ffffffff^fffffffff~~..............................~~.................................................~..............ffffffffffffffffffffffff",
	"ffffffffffffffffff~~............................~~...................................................~..............~~ffffffffffffffffffffff",
	"ffffffffffffffffff~~..........................~~.....................................................~..............~~ffffffffffffffffffffff",
	"fffffffffffffffff~~..........................~.......................................................~..............~~ffffffffffffffffffffff",
	"fffffffffffffffff~~..........................~.......................................................~..............~~fffffffffffssfffffffff",
	"fffffffffffffffff~~.........................~........................................................~..............~~ffffffffffsssssfffffff",
	"fffffffffffffffff~~.........................~........................................................~..............~~fffffffffsssssssffffff",
	"fffffffffffffffff~~.........................~........................................................~..............~~ffffffffsssssssssffffs",
	"fffffffffffffffff~~........................~.........................................................~..............~~sfffffffssssssssssffss",
	"fffffffffffffffff~~........................~...ssss..........sssssssssss.............................~..............~~sffffffsssssssssssssss",
	"fffffffffffffffff~~......................sssssssss...........ssssssssssssssssssss...................~...............~~ssffffssssssssssssssss",
	"fffffffffffffffff~~................sssssssssssssss..........sssssssssssssssssssssssssssss...........~...............~~ssssssssssssssssssssss",
	"fffffffffffffffff~~..........sssssssssssssssssssss.........sssssssssssssssssssssssssssssssssssssss..~...............~~ssssssssssssssssssssss",
	"fffffffffffffffff~~....ssssssssssssssssssssssssss.........sssssssssssssssssssssssssssssssssssssssssssssssss.........~~ssssssssssssssssssssss",
	"fffffffffffffffffssssssssssssssssssssssssssssssss.........sssssssssssssssssssssssssssssssssssssssssssssssssssssssss.~~ssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssssssssssssssssssssss........sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssssssssssssssssssss........ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssssssssssssssssssss........ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssssssssssssssssssss........sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssssssssssssssssssss.......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssssssssssssssssssss.......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssssssssssssssssss.......sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssssssssssssssssss......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssssssssssssssssss......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssssssssssssssssss......sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssssssssssssssssss.....ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssssssssssssssssss....sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssssssssssssssss.....sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
]
const _COLORS: Array[Color] = [
	Color(0.44, 0.40, 0.26, 1.0),
	Color(0.38, 0.24, 0.12, 1.0),
	Color(0.16, 0.36, 0.55, 1.0),
	Color(0.32, 0.28, 0.25, 1.0),
	Color(0.07, 0.20, 0.38, 1.0),
	Color(0.10, 0.10, 0.12, 1.0),
]

static var _terrain: PackedByteArray = PackedByteArray()
static var _land: int = -1


static func _ensure() -> void:
	if not _terrain.is_empty():
		return
	_terrain.resize(WIDTH * HEIGHT)
	_land = 0
	for z in range(HEIGHT):
		var row: String = _ROWS[z]
		for x in range(WIDTH):
			var t := _char_to_terrain(row[x])
			_terrain[z * WIDTH + x] = t
			if t == Terrain.PLAIN or t == Terrain.BRIDGE:
				_land += 1


static func _char_to_terrain(ch: String) -> Terrain:
	match ch:
		".":
			return Terrain.PLAIN
		"b":
			return Terrain.BRIDGE
		"~":
			return Terrain.RIVER
		"^":
			return Terrain.MOUNTAIN
		"s":
			return Terrain.SEA
		_:
			return Terrain.FOREIGN


static func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < WIDTH and cell.y >= 0 and cell.y < HEIGHT


static func get_terrain(cell: Vector2i) -> Terrain:
	_ensure()
	if not is_in_bounds(cell):
		return Terrain.FOREIGN
	return _terrain[cell.y * WIDTH + cell.x]


static func is_passable(cell: Vector2i) -> bool:
	return is_ownable(cell) or is_enemy_land(cell)


static func is_enemy_land(cell: Vector2i) -> bool:
	_ensure()
	if not is_in_bounds(cell):
		return false
	return _terrain[cell.y * WIDTH + cell.x] == Terrain.FOREIGN


static func is_enemy_territory(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	var t := get_terrain(cell)
	if t == Terrain.FOREIGN:
		return true
	if CORE_RECT.has_point(cell):
		return false
	return t != Terrain.SEA


static func is_ownable(cell: Vector2i) -> bool:
	_ensure()
	if not is_in_bounds(cell):
		return false
	var t := _terrain[cell.y * WIDTH + cell.x]
	return t == Terrain.PLAIN or t == Terrain.BRIDGE


static func land_count() -> int:
	_ensure()
	return _land


static func terrain_color(terrain: Terrain) -> Color:
	return _COLORS[terrain]
