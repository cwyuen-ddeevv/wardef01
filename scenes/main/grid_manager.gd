class_name GridManager
extends Node3D

const GRID_WIDTH := OwariMap.WIDTH
const GRID_HEIGHT := OwariMap.HEIGHT
const BLOCK_HEIGHT := 1.0
const END_CELL := OwariMap.BASE_CELL
const KNIGHT_SCENE := preload("res://scenes/units/paper_knight.tscn")
const TILE_COLOR := Color(0.17, 0.42, 0.12, 1.0)
const TILE_FLASH_COLOR := Color(0.95, 0.62, 0.08, 1.0)
const HIGHLIGHT_DURATION := 1.2
const FOG_COLOR := Color(0.012, 0.018, 0.035, 0.9)
const ENEMY_FOG_COLOR := Color(0.0, 0.0, 0.0, 1.0)

enum HoverKind { NONE, GROUND, BLOCK_TOP, UNOWNED }

var start_cell: Vector2i = Vector2i.ZERO
var interaction_enabled: bool = true
var astar := AStarGrid2D.new()
var blocks: Dictionary = {}
var knights: Dictionary = {}

var _hover_kind: HoverKind = HoverKind.NONE
var _hover_cell := Vector2i(-1, -1)
var _hover_placeable := false
var _hover_warn := false
var _flash_timer := 0.0
var _cursor_mat: StandardMaterial3D
var _block_mesh: BoxMesh
var _tile_multimesh: MultiMesh
var _tile_indices: Dictionary = {}
var _tile_count: int = 0
var _highlight_indices: Array[int] = []
var _highlight_time: float = 0.0
var _fog_multimesh: MultiMesh
var _fog_revealed: PackedByteArray = PackedByteArray()
var _route_mesh: ImmediateMesh
var _route_instance: MeshInstance3D
var _route_mat: StandardMaterial3D

@onready var territory: TerritoryManager = $Territory
@onready var pointer_ray: RayCast3D = $PointerRay
@onready var cursor: MeshInstance3D = $Cursor
@onready var blocks_root: Node3D = $Blocks
@onready var units_root: Node3D = $Units


func _ready() -> void:
	add_to_group(&"grid_manager")
	_setup_astar()
	_setup_visuals()
	var ground := get_node_or_null("../Ground")
	if ground:
		ground.set_meta("ground", true)
	pointer_ray.top_level = true
	pointer_ray.collision_mask = 1
	pointer_ray.enabled = true
	cursor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cursor.visible = false
	EventBus.territory_expanded.connect(_on_territory_expanded)


func _exit_tree() -> void:
	if EventBus.territory_expanded.is_connected(_on_territory_expanded):
		EventBus.territory_expanded.disconnect(_on_territory_expanded)


func _setup_astar() -> void:
	astar.region = Rect2i(0, 0, GRID_WIDTH, GRID_HEIGHT)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	for z in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var cell := Vector2i(x, z)
			if not OwariMap.is_passable(cell):
				astar.set_point_solid(cell, true)


func _setup_visuals() -> void:
	var cursor_mesh := cursor.mesh as BoxMesh
	_cursor_mat = cursor_mesh.material.duplicate() as StandardMaterial3D
	cursor.material_override = _cursor_mat

	var block_mat := StandardMaterial3D.new()
	block_mat.albedo_color = Color(0.87, 0.69, 0.44)
	block_mat.roughness = 0.9
	_block_mesh = BoxMesh.new()
	_block_mesh.size = Vector3(0.96, BLOCK_HEIGHT, 0.96)
	_block_mesh.material = block_mat

	_build_grid_lines()
	_build_terrain_tiles()
	_build_territory_overlay()
	_build_fog()
	_build_route_preview()
	_rebuild_route_preview()


func _build_grid_lines() -> void:
	var line_mesh := ImmediateMesh.new()
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.33, 0.26, 0.18, 0.55)
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var y := 0.02
	var h := 0.5
	line_mesh.surface_begin(Mesh.PRIMITIVE_LINES, line_mat)
	for z in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			if not OwariMap.is_ownable(Vector2i(x, z)):
				continue
			var cx := float(x)
			var cz := float(z)
			line_mesh.surface_add_vertex(Vector3(cx - h, y, cz - h))
			line_mesh.surface_add_vertex(Vector3(cx + h, y, cz - h))
			line_mesh.surface_add_vertex(Vector3(cx + h, y, cz - h))
			line_mesh.surface_add_vertex(Vector3(cx + h, y, cz + h))
			line_mesh.surface_add_vertex(Vector3(cx + h, y, cz + h))
			line_mesh.surface_add_vertex(Vector3(cx - h, y, cz + h))
			line_mesh.surface_add_vertex(Vector3(cx - h, y, cz + h))
			line_mesh.surface_add_vertex(Vector3(cx - h, y, cz - h))
	line_mesh.surface_end()

	var lines_instance := MeshInstance3D.new()
	lines_instance.name = "GridLines"
	lines_instance.mesh = line_mesh
	lines_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines_instance)


func _build_terrain_tiles() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = GRID_WIDTH * GRID_HEIGHT
	multimesh.visible_instance_count = GRID_WIDTH * GRID_HEIGHT

	var basis := Basis.from_euler(Vector3(-PI / 2.0, 0.0, 0.0))
	for z in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var idx := z * GRID_WIDTH + x
			multimesh.set_instance_transform(idx, Transform3D(basis, Vector3(float(x), 0.01, float(z))))
			var terrain := OwariMap.get_terrain(Vector2i(x, z))
			var color := OwariMap.terrain_color(terrain)
			var h := ((x * 73856093) ^ (z * 19349663)) & 0xff
			var shade := 0.94 + float(h % 13) * 0.01
			multimesh.set_instance_color(idx, Color(color.r * shade, color.g * shade, color.b * shade, 1.0))

	var terrain_instance := MultiMeshInstance3D.new()
	terrain_instance.name = "TerrainTiles"
	terrain_instance.multimesh = multimesh
	terrain_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(terrain_instance)


func _build_fog() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat

	_fog_multimesh = MultiMesh.new()
	_fog_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_fog_multimesh.use_colors = true
	_fog_multimesh.mesh = quad
	_fog_multimesh.instance_count = GRID_WIDTH * GRID_HEIGHT
	_fog_multimesh.visible_instance_count = GRID_WIDTH * GRID_HEIGHT

	var basis := Basis.from_euler(Vector3(-PI / 2.0, 0.0, 0.0))
	for z in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			var idx := z * GRID_WIDTH + x
			_fog_multimesh.set_instance_transform(idx, Transform3D(basis, Vector3(float(x), 0.03, float(z))))
			var fog_color := ENEMY_FOG_COLOR if OwariMap.is_enemy_territory(Vector2i(x, z)) else FOG_COLOR
			_fog_multimesh.set_instance_color(idx, fog_color)
	_fog_revealed.resize(GRID_WIDTH * GRID_HEIGHT)

	var fog_instance := MultiMeshInstance3D.new()
	fog_instance.name = "FogOfWar"
	fog_instance.multimesh = _fog_multimesh
	fog_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fog_instance)


func _build_territory_overlay() -> void:
	var tile_mesh := QuadMesh.new()
	tile_mesh.size = Vector2(0.94, 0.94)
	var tile_mat := StandardMaterial3D.new()
	tile_mat.albedo_color = Color.WHITE
	tile_mat.vertex_color_use_as_albedo = true
	tile_mat.roughness = 1.0
	tile_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	tile_mesh.material = tile_mat

	_tile_multimesh = MultiMesh.new()
	_tile_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_tile_multimesh.use_colors = true
	_tile_multimesh.mesh = tile_mesh
	_tile_multimesh.instance_count = TerritoryManager.TOTAL_CELLS
	_tile_multimesh.visible_instance_count = 0

	var overlay := MultiMeshInstance3D.new()
	overlay.name = "TerritoryOverlay"
	overlay.multimesh = _tile_multimesh
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(overlay)


func _on_territory_expanded(cells: Array[Vector2i]) -> void:
	var new_indices: Array[int] = []
	for cell in cells:
		if _tile_indices.has(cell):
			continue
		var idx := _tile_count
		_tile_indices[cell] = idx
		_tile_count += 1
		var basis := Basis.from_euler(Vector3(-PI / 2.0, 0.0, 0.0))
		_tile_multimesh.set_instance_transform(idx, Transform3D(basis, Vector3(float(cell.x), 0.016, float(cell.y))))
		_tile_multimesh.set_instance_color(idx, TILE_FLASH_COLOR)
		new_indices.append(idx)
	_tile_multimesh.visible_instance_count = _tile_count
	for cell in cells:
		_reveal_fog_around(cell)
	if not new_indices.is_empty():
		_highlight_indices = new_indices
		_highlight_time = HIGHLIGHT_DURATION


func _reveal_fog_around(center: Vector2i) -> void:
	if _fog_multimesh == null or _fog_revealed.is_empty():
		return
	var radius := OwariMap.VISION_RADIUS
	for dz in range(-radius, radius + 1):
		var span := radius - absi(dz)
		var z := center.y + dz
		if z < 0 or z >= GRID_HEIGHT:
			continue
		for dx in range(-span, span + 1):
			var x := center.x + dx
			if x < 0 or x >= GRID_WIDTH:
				continue
			if OwariMap.is_enemy_territory(Vector2i(x, z)):
				continue
			var idx := z * GRID_WIDTH + x
			if _fog_revealed[idx] != 0:
				continue
			_fog_revealed[idx] = 1
			_fog_multimesh.set_instance_color(idx, Color(FOG_COLOR.r, FOG_COLOR.g, FOG_COLOR.b, 0.0))


func _build_route_preview() -> void:
	_route_mesh = ImmediateMesh.new()
	_route_mat = StandardMaterial3D.new()
	_route_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_route_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_route_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_route_mat.albedo_color = Color(1.0, 0.36, 0.12, 0.85)

	_route_instance = MeshInstance3D.new()
	_route_instance.name = "RoutePreview"
	_route_instance.mesh = _route_mesh
	_route_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_route_instance)
	_route_instance.visible = false


func route_cells() -> Array[Vector2i]:
	return astar.get_id_path(start_cell, END_CELL)


func _rebuild_route_preview() -> void:
	if _route_mesh == null:
		return
	_route_mesh.clear_surfaces()
	var route := route_cells()
	if route.is_empty():
		_route_instance.visible = false
		return
	_route_instance.visible = true
	var y := 0.035

	_route_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _route_mat)
	for cell in route:
		_route_mesh.surface_add_vertex(Vector3(float(cell.x), y, float(cell.y)))
	_route_mesh.surface_end()

	var half := 0.09
	_route_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _route_mat)
	for cell in route:
		var cx := float(cell.x)
		var cz := float(cell.y)
		var v0 := Vector3(cx - half, y, cz - half)
		var v1 := Vector3(cx + half, y, cz - half)
		var v2 := Vector3(cx + half, y, cz + half)
		var v3 := Vector3(cx - half, y, cz + half)
		_route_mesh.surface_add_vertex(v0)
		_route_mesh.surface_add_vertex(v3)
		_route_mesh.surface_add_vertex(v2)
		_route_mesh.surface_add_vertex(v0)
		_route_mesh.surface_add_vertex(v2)
		_route_mesh.surface_add_vertex(v1)
	_route_mesh.surface_end()


func set_spawn_cell(cell: Vector2i) -> void:
	start_cell = cell
	_rebuild_route_preview()


func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_WIDTH and cell.y >= 0 and cell.y < GRID_HEIGHT


func is_protected(cell: Vector2i) -> bool:
	return cell == start_cell or cell == END_CELL


func cell_to_world(cell: Vector2i, y: float = 0.0) -> Vector3:
	return Vector3(float(cell.x), y, float(cell.y))


func world_to_cell(world_pos: Vector3) -> Vector2i:
	return Vector2i(
		clampi(roundi(world_pos.x), 0, GRID_WIDTH - 1),
		clampi(roundi(world_pos.z), 0, GRID_HEIGHT - 1)
	)


func get_cell_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	return astar.get_id_path(from_cell, to_cell)


func would_block_path(cell: Vector2i) -> bool:
	if astar.is_point_solid(cell):
		return false
	astar.set_point_solid(cell, true)
	var blocked := astar.get_id_path(start_cell, END_CELL).is_empty()
	astar.set_point_solid(cell, false)
	return blocked


func find_path_from_world(world_pos: Vector3) -> Array[Vector2i]:
	var center := world_to_cell(world_pos)
	var candidates: Array[Vector2i] = []
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var cell := center + Vector2i(dx, dz)
			if is_in_bounds(cell) and not astar.is_point_solid(cell):
				candidates.append(cell)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return _distance_sq_to_cell(a, world_pos) < _distance_sq_to_cell(b, world_pos)
	)
	for cell in candidates:
		var path: Array[Vector2i] = astar.get_id_path(cell, END_CELL)
		if not path.is_empty():
			return path
	return []


func _distance_sq_to_cell(cell: Vector2i, world_pos: Vector3) -> float:
	var center := cell_to_world(cell)
	return Vector2(center.x - world_pos.x, center.z - world_pos.z).length_squared()


func try_place_block(cell: Vector2i) -> bool:
	if not is_in_bounds(cell) or not territory.is_owned(cell):
		return false
	if is_protected(cell) or blocks.has(cell):
		return false
	if would_block_path(cell):
		return false
	astar.set_point_solid(cell, true)
	var block := _spawn_block(cell)
	blocks[cell] = block
	_rebuild_route_preview()
	EventBus.block_placed.emit(cell)
	return true


func try_place_knight(cell: Vector2i) -> bool:
	if not territory.is_owned(cell):
		return false
	if not blocks.has(cell) or knights.has(cell):
		return false
	var knight := KNIGHT_SCENE.instantiate() as Node3D
	knight.position = cell_to_world(cell, BLOCK_HEIGHT)
	units_root.add_child(knight)
	knights[cell] = knight
	return true


func _spawn_block(cell: Vector2i) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Block_%d_%d" % [cell.x, cell.y]
	body.position = cell_to_world(cell, BLOCK_HEIGHT * 0.5)
	body.set_meta("block_cell", cell)

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = _block_mesh
	body.add_child(mesh_instance)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.96, BLOCK_HEIGHT, 0.96)
	collision.shape = shape
	body.add_child(collision)

	blocks_root.add_child(body)
	return body


func _physics_process(_delta: float) -> void:
	_update_hover()


func _update_hover() -> void:
	_clear_hover()
	if not interaction_enabled:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse_pos := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse_pos)
	var direction := camera.project_ray_normal(mouse_pos)
	pointer_ray.global_position = origin
	pointer_ray.global_rotation = Vector3.ZERO
	pointer_ray.target_position = direction * 500.0
	pointer_ray.force_raycast_update()
	if not pointer_ray.is_colliding():
		return

	var collider := pointer_ray.get_collider()
	if collider == null:
		return
	var collision_point := pointer_ray.get_collision_point()
	var collision_normal := pointer_ray.get_collision_normal()
	var cursor_y := 0.04

	if collider.has_meta("block_cell"):
		if collision_normal.y < 0.5:
			return
		var block_cell: Vector2i = collider.get_meta("block_cell")
		_hover_cell = block_cell
		_hover_kind = HoverKind.BLOCK_TOP
		_hover_placeable = territory.is_owned(block_cell) and not knights.has(block_cell)
		cursor_y = BLOCK_HEIGHT + 0.04
	elif collider.has_meta("ground"):
		var ground_cell := world_to_cell(collision_point)
		if blocks.has(ground_cell):
			return
		_hover_cell = ground_cell
		if not territory.is_owned(ground_cell):
			_hover_kind = HoverKind.UNOWNED
			_hover_placeable = false
			_hover_warn = true
		else:
			_hover_kind = HoverKind.GROUND
			_hover_warn = is_protected(ground_cell) or would_block_path(ground_cell)
			_hover_placeable = not _hover_warn
	else:
		return

	cursor.visible = true
	cursor.global_position = cell_to_world(_hover_cell, cursor_y)


func _clear_hover() -> void:
	_hover_kind = HoverKind.NONE
	_hover_cell = Vector2i(-1, -1)
	_hover_placeable = false
	_hover_warn = false
	cursor.visible = false


func _process(delta: float) -> void:
	if _highlight_time > 0.0:
		_highlight_time = maxf(_highlight_time - delta, 0.0)
		var ratio := _highlight_time / HIGHLIGHT_DURATION
		var color := TILE_COLOR.lerp(TILE_FLASH_COLOR, ratio)
		for idx in _highlight_indices:
			_tile_multimesh.set_instance_color(idx, color)
		if _highlight_time <= 0.0:
			for idx in _highlight_indices:
				_tile_multimesh.set_instance_color(idx, TILE_COLOR)
			_highlight_indices.clear()

	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
	if not cursor.visible or _cursor_mat == null:
		return
	if _flash_timer > 0.0:
		var blink := 0.5 + 0.5 * sin(_flash_timer * 45.0)
		_set_cursor_color(Color(1.0, 0.12, 0.12, 0.2 + 0.65 * blink))
	elif _hover_kind == HoverKind.BLOCK_TOP:
		if _hover_placeable:
			_set_cursor_color(Color(1.0, 0.82, 0.2, 0.45))
		else:
			_set_cursor_color(Color(0.6, 0.6, 0.65, 0.28))
	elif _hover_kind == HoverKind.UNOWNED:
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
		_set_cursor_color(Color(1.0, 0.15, 0.15, 0.3 + 0.35 * pulse))
	elif _hover_warn:
		var pulse := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
		_set_cursor_color(Color(1.0, 0.15, 0.15, 0.3 + 0.35 * pulse))
	else:
		_set_cursor_color(Color(0.25, 0.9, 0.5, 0.45))


func _set_cursor_color(color: Color) -> void:
	_cursor_mat.albedo_color = color


func _flash_red() -> void:
	_flash_timer = 0.8


func _unhandled_input(event: InputEvent) -> void:
	if not interaction_enabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _hover_kind == HoverKind.GROUND:
			if not try_place_block(_hover_cell):
				_flash_red()
		elif _hover_kind == HoverKind.BLOCK_TOP:
			if not try_place_knight(_hover_cell):
				_flash_red()
		elif _hover_kind == HoverKind.UNOWNED:
			_flash_red()
		else:
			return
		_update_hover()
