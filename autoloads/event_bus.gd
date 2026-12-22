extends Node

signal block_placed(cell: Vector2i)
signal enemy_reached_base(damage: int)
signal enemy_died(world_position: Vector3)
signal base_health_changed(current: int, maximum: int)
signal wave_started(wave_index: int, enemy_count: int)
signal territory_expanded(cells: Array[Vector2i])
signal koku_changed(koku: int, cells: int)
signal spawn_cell_changed(cell: Vector2i, round_number: int)
signal round_evaluated(round_number: int, enemies_killed: int, enemies_spawned: int, base_health: int, cells_gained: int, rating: StringName)
