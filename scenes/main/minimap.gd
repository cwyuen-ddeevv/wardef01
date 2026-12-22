extends Control

const CELL_PX := 2.0
const MAP_ORIGIN := Vector2(2.0, 3.0)
const MAP_SIZE := Vector2(OwariMap.WIDTH * CELL_PX, OwariMap.HEIGHT * CELL_PX)
const COLOR_OWNED := Color(0.45, 0.72, 0.34)
const COLOR_FOG_TINT := Color(0.03, 0.035, 0.05)
const COLOR_FOG_SCALE := Color(0.5, 0.52, 0.56)
const COLOR_ENEMY_FOG := Color(0.025, 0.025, 0.035)
const COLOR_PORTAL := Color(1.0, 0.25, 0.25)
const COLOR_BASE := Color(0.3, 0.65, 1.0)
const COLOR_ENEMY := Color(1.0, 0.35, 0.3)
const COLOR_KNIGHT := Color(1.0, 0.82, 0.25)

var _grid: GridManager
var _territory: TerritoryManager
var _texture: ImageTexture
var _image: Image
var _redraw_timer: float = 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	_grid = get_node("../../../GridManager") as GridManager
	_territory = _grid.get_node("Territory") as TerritoryManager
	_image = Image.create(OwariMap.WIDTH, OwariMap.HEIGHT, false, Image.FORMAT_RGBA8)
	_image.fill(Color(0.1, 0.1, 0.11))
	_texture = ImageTexture.create_from_image(_image)
	EventBus.territory_expanded.connect(_on_territory_expanded)


func _exit_tree() -> void:
	if EventBus.territory_expanded.is_connected(_on_territory_expanded):
		EventBus.territory_expanded.disconnect(_on_territory_expanded)


func _on_territory_expanded(_cells: Array[Vector2i]) -> void:
	_refresh_texture()
	queue_redraw()


func _refresh_texture() -> void:
	for z in range(OwariMap.HEIGHT):
		for x in range(OwariMap.WIDTH):
			var cell := Vector2i(x, z)
			var color: Color
			if _territory.is_owned(cell):
				color = COLOR_OWNED
			elif OwariMap.is_enemy_territory(cell):
				color = COLOR_ENEMY_FOG
			else:
				color = OwariMap.terrain_color(OwariMap.get_terrain(cell))
				if not _territory.is_visible(cell):
					color = Color(
						color.r * COLOR_FOG_SCALE.r + COLOR_FOG_TINT.r,
						color.g * COLOR_FOG_SCALE.g + COLOR_FOG_TINT.g,
						color.b * COLOR_FOG_SCALE.b + COLOR_FOG_TINT.b
					)
			_image.set_pixel(x, z, color)
	_texture.update(_image)


func _process(delta: float) -> void:
	_redraw_timer += delta
	if _redraw_timer >= 0.1:
		_redraw_timer = 0.0
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.1, 0.08, 0.72))
	draw_texture_rect(_texture, Rect2(MAP_ORIGIN, MAP_SIZE), false)
	draw_rect(Rect2(MAP_ORIGIN, MAP_SIZE), Color(0.95, 0.88, 0.7, 0.9), false, 1.5)

	var route: Array[Vector2i] = _grid.route_cells()
	if route.size() >= 2:
		var route_points := PackedVector2Array()
		for cell in route:
			route_points.append(_cell_to_px(cell))
		draw_polyline(route_points, Color(1.0, 0.45, 0.2, 0.9), 1.2)

	var spawn_cell: Vector2i = _grid.start_cell
	draw_circle(_cell_to_px(spawn_cell), 4.0, COLOR_PORTAL)
	draw_circle(_cell_to_px(GridManager.END_CELL), 4.0, COLOR_BASE)

	for node in get_tree().get_nodes_in_group(&"enemies"):
		if is_instance_valid(node):
			var enemy := node as Node3D
			var cell := _grid.world_to_cell(enemy.global_position)
			draw_circle(_cell_to_px(cell), 1.8, COLOR_ENEMY)

	for knight in get_tree().get_nodes_in_group(&"knights"):
		if is_instance_valid(knight):
			var k := knight as Node3D
			var cell := _grid.world_to_cell(k.global_position)
			draw_circle(_cell_to_px(cell), 2.4, COLOR_KNIGHT)

	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null:
		var world_poly: PackedVector2Array = rig.get_ground_view_polygon()
		if world_poly.size() >= 3:
			var view_poly := PackedVector2Array()
			for p in world_poly:
				view_poly.append(MAP_ORIGIN + (p + Vector2(0.5, 0.5)) * CELL_PX)
			var map_rect_poly := PackedVector2Array([
				MAP_ORIGIN,
				MAP_ORIGIN + Vector2(MAP_SIZE.x, 0.0),
				MAP_ORIGIN + MAP_SIZE,
				MAP_ORIGIN + Vector2(0.0, MAP_SIZE.y),
			])
			var clipped := Geometry2D.intersect_polygons(view_poly, map_rect_poly)
			for part in clipped:
				if part.size() >= 3:
					var outline := PackedVector2Array(part)
					outline.append(part[0])
					draw_polyline(outline, Color(1.0, 0.97, 0.85, 0.85), 1.2)


func _cell_to_px(cell: Vector2i) -> Vector2:
	return MAP_ORIGIN + (Vector2(cell.x, cell.y) + Vector2(0.5, 0.5)) * CELL_PX


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var local_pos: Vector2 = event.position - MAP_ORIGIN
		if local_pos.x >= 0.0 and local_pos.y >= 0.0 and local_pos.x <= MAP_SIZE.x and local_pos.y <= MAP_SIZE.y:
			var world_x := local_pos.x / CELL_PX
			var world_z := local_pos.y / CELL_PX
			var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
			if rig != null:
				rig.focus_on_world(Vector3(world_x, 0.0, world_z))
			accept_event()
