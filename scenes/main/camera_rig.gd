class_name CameraRig
extends Node3D

const YAW := PI / 4.0
const PITCH := -25.0 * PI / 180.0

@export var min_distance: float = 12.0
@export var max_distance: float = 112.0
@export var zoom_step: float = 4.0
@export var pan_speed: float = 22.0
@export var smoothing: float = 8.0
@export var focus_min := Vector2(-2.0, -2.0)
@export var focus_max := Vector2(float(OwariMap.WIDTH) + 2.0, float(OwariMap.HEIGHT) + 2.0)

var _focus := Vector3.ZERO
var _target_focus := Vector3.ZERO
var _distance: float = 16.0
var _target_distance: float = 16.0

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	add_to_group(&"camera_rig")
	_apply_transform()


func focus_on_world(world_pos: Vector3, snap: bool = false) -> void:
	_target_focus = Vector3(
		clampf(world_pos.x, focus_min.x, focus_max.x),
		0.0,
		clampf(world_pos.z, focus_min.y, focus_max.y)
	)
	if snap:
		_focus = _target_focus
		_apply_transform()


func set_distance(distance: float, snap: bool = false) -> void:
	_target_distance = clampf(distance, min_distance, max_distance)
	if snap:
		_distance = _target_distance
		_apply_transform()


func get_focus_xz() -> Vector2:
	return Vector2(_focus.x, _focus.z)


func get_distance() -> float:
	return _distance


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_distance(_target_distance - zoom_step)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_distance(_target_distance + zoom_step)


func _process(delta: float) -> void:
	var pan := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		pan.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		pan.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		pan.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		pan.y += 1.0
	if pan != Vector2.ZERO:
		pan = pan.normalized()
		var speed := pan_speed * (_target_distance / 20.0) * delta
		var forward := Vector3(-sin(YAW), 0.0, -cos(YAW))
		var right := Vector3(cos(YAW), 0.0, -sin(YAW))
		var move := right * pan.x - forward * pan.y
		_target_focus.x = clampf(_target_focus.x + move.x * speed, focus_min.x, focus_max.x)
		_target_focus.z = clampf(_target_focus.z + move.z * speed, focus_min.y, focus_max.y)

	var t := 1.0 - exp(-smoothing * delta)
	_focus = _focus.lerp(_target_focus, t)
	_distance = lerpf(_distance, _target_distance, t)
	_apply_transform()


func _apply_transform() -> void:
	global_position = _focus
	rotation = Vector3(PITCH, YAW, 0.0)
	if camera:
		camera.position = Vector3(0.0, 0.0, _distance)


func get_ground_view_polygon() -> PackedVector2Array:
	if camera == null:
		return _fallback_view_polygon()
	var viewport := get_viewport()
	if viewport == null:
		return _fallback_view_polygon()
	var size := viewport.get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		size = Vector2(1152.0, 648.0)
	var corners: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(size.x, 0.0),
		Vector2(size.x, size.y),
		Vector2(0.0, size.y),
	]
	var result := PackedVector2Array()
	for corner in corners:
		var origin := camera.project_ray_origin(corner)
		var dir := camera.project_ray_normal(corner)
		if dir.y >= -0.001:
			return _fallback_view_polygon()
		var t := -origin.y / dir.y
		if t <= 0.0:
			return _fallback_view_polygon()
		var hit := origin + dir * t
		result.append(Vector2(hit.x, hit.z))
	return result


func _fallback_view_polygon() -> PackedVector2Array:
	var half := _distance * 0.9
	return PackedVector2Array([
		Vector2(_focus.x - half, _focus.z - half),
		Vector2(_focus.x + half, _focus.z - half),
		Vector2(_focus.x + half, _focus.z + half),
		Vector2(_focus.x - half, _focus.z + half),
	])
