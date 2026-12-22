extends Node3D

@export var detect_radius: float = 2.5
@export var attack_interval: float = 1.0
@export var attack_damage: int = 10

@onready var sprite: Sprite3D = $Sprite3D
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var facing_left: bool = false
var _attack_timer: float = 0.0


func _ready() -> void:
	add_to_group(&"knights")
	animation_player.animation_finished.connect(_on_animation_finished)
	play_idle()


func _process(delta: float) -> void:
	_attack_timer += delta
	if _attack_timer < attack_interval:
		return
	_attack_timer = 0.0
	_try_attack()


func _try_attack() -> void:
	var target := _find_nearest_enemy()
	if target == null:
		return
	var dx := target.global_position.x - global_position.x
	if absf(dx) > 0.05:
		set_facing_left(dx < 0.0)
	play_attack()
	if is_instance_valid(target) and target.has_method("take_damage"):
		target.take_damage(attack_damage)


func _find_nearest_enemy() -> Node3D:
	var nearest: Node3D = null
	var nearest_dist := detect_radius
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if not is_instance_valid(node):
			continue
		var enemy := node as Node3D
		if enemy == null:
			continue
		var dx := enemy.global_position.x - global_position.x
		var dz := enemy.global_position.z - global_position.z
		var dist := sqrt(dx * dx + dz * dz)
		if dist <= nearest_dist:
			nearest_dist = dist
			nearest = enemy
	return nearest


func play_idle() -> void:
	animation_player.play(&"idle")


func play_attack() -> void:
	animation_player.play(&"attack")


func flip_side() -> void:
	facing_left = not facing_left
	sprite.flip_h = facing_left
	if animation_player.current_animation != &"attack":
		animation_player.play(&"flip_side")
	else:
		animation_player.play(&"attack")


func set_facing_left(face_left: bool) -> void:
	if face_left != facing_left:
		flip_side()


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"attack" or anim_name == &"flip_side":
		play_idle()
