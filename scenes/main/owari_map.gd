class_name OwariMap
extends RefCounted

enum Terrain { PLAIN, BRIDGE, RIVER, MOUNTAIN, SEA, FOREIGN }

const WIDTH := 100
const HEIGHT := 70
const TOTAL_LAND := 4700
const VISION_RADIUS := 5
const BASE_CELL := Vector2i(96, 26)
const CENTER := Vector2i(51, 29)

const _ROWS: PackedStringArray = [
	"ff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"ff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^",
	"fff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^............^^^^^^^^^^^^^^~^^^^^^^^^^^^^^^^^^^^^~^^^^^^^^^^^",
	"fff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^....................^^^^^^^^^~^^^^^^^^^^^^^^^^^^^^^~^^^^^^^^^^^",
	"fff~~^^^^^^^^^^^^^^^^^^^^^^^^^^^^^................................~...........^^^^^^^^^^~^^^^^^^^^..",
	"fff~~....................^^^......................................~...............^^^^^^~^^^^^^.....",
	"fff~~.............................................................~.....................~...........",
	"fff~~.............................................................~.....................~...........",
	"fff~~............................................................~..........^^^^........~...........",
	"fff~~...........................................................~.........^^^^^^^^.....~............",
	"fff~~...........................................................~........^^^^^^^^^^....~............",
	"fff~~...........................................................~.........^^^^^^^^.....~............",
	"fff~~..........................................................~............^^^^......~.............",
	"ff~~..........................................................~.......................~.............",
	"ff~~..........................................................~.......................~.............",
	"ff~~..........................................................~.......................~.............",
	"f~~..........................................................~........................~.............",
	"f~~.........................................................b..........................~............",
	"f~~.........................................................~..........................~............",
	"f~~........................................................~...........................~............",
	"f~~........................................................~............................b...........",
	"f~~.......................................................~.............................~...........",
	"f~~......................................................~..............................~...........",
	"f~~......................................................~..............................~...........",
	"f~~.....................................................~...............................~...........",
	"f~~....................................................~...............................~............",
	"f~~...................................................~................................~............",
	"ff~~..................................................~................................~............",
	"ff~~.................................................b................................~.............",
	"ff~~................................................~.................................~.............",
	"ff~~...............................................~..................................~.............",
	"fff~~.............................................~...................................~.............",
	"fff~~............................................~....................................~.............",
	"fff~~...........................................~....................................~..............",
	"fff~~..........................................~.....................................~..............",
	"fff~~.........................................~......................................~..............",
	"fff~~.......................................~~......................................b...............",
	"fff~~......................................~........................................~...............",
	"fff~~....................................~~.........................................~...............",
	"fff~~...................................b...........................................~...............",
	"fff~~................................~~~............................................~...............",
	"fff~~...............................~...............................................~...............",
	"ff~~..............................~~.................................................~..............",
	"ff~~............................~~...................................................~..............",
	"ff~~..........................~~.....................................................~..............",
	"f~~..........................~.......................................................~..............",
	"f~~..........................~.......................................................~..............",
	"f~~.........................~........................................................~..............",
	"f~~.........................~........................................................~..............",
	"f~~.........................~........................................................~..............",
	"f~~........................~.........................................................~..............",
	"f~~........................~...ssss..........sssssssssss.............................~..............",
	"f~~......................sssssssss...........ssssssssssssssssssss...................~...............",
	"f~~................sssssssssssssss..........sssssssssssssssssssssssssssss...........~...............",
	"f~~..........sssssssssssssssssssss.........sssssssssssssssssssssssssssssssssssssss..~...............",
	"f~~....ssssssssssssssssssssssssss.........sssssssssssssssssssssssssssssssssssssssssssssssss.........",
	"fssssssssssssssssssssssssssssssss.........sssssssssssssssssssssssssssssssssssssssssssssssssssssssss.",
	"sssssssssssssssssssssssssssssssss........sssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssss........ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssssss........ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssss........sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssss.......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssssss.......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssss.......sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssss......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssssss......ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssss......sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssss.....ssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"sssssssssssssssssssssssssssss....sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
	"ssssssssssssssssssssssssssss.....sssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssssss",
]
const _COLORS: Array[Color] = [
	Color(0.44, 0.40, 0.26, 1.0),
	Color(0.38, 0.24, 0.12, 1.0),
	Color(0.16, 0.36, 0.55, 1.0),
	Color(0.32, 0.28, 0.25, 1.0),
	Color(0.07, 0.20, 0.38, 1.0),
	Color(0.26, 0.29, 0.22, 1.0),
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
	return is_ownable(cell)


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
