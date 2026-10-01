extends Node

var maze_manager
var key_door_manager

var player_position := Vector2i.ZERO
var move_count := 0
var step_count := 0

var visited_path: Array[Vector2i] = []


func setup(manager, key_manager) -> void:
	maze_manager = manager
	key_door_manager = key_manager


func reset(start_position: Vector2i) -> void:
	player_position = start_position
	move_count = 0
	step_count = 0

	visited_path.clear()
	visited_path.append(start_position)


func try_move(direction: Vector2i) -> bool:
	var next_position: Vector2i = player_position + direction

	if not maze_manager.is_walkable(next_position):
		return false

	var cell: String = maze_manager.get_cell(next_position)

	if not key_door_manager.can_enter(cell):
		return false

	player_position = next_position
	move_count += 1
	step_count += 1

	if not visited_path.has(player_position):
		visited_path.append(player_position)

	return true
