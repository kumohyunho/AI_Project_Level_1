extends Node

var maze_manager

var player_position := Vector2i.ZERO
var move_count := 0


func setup(manager) -> void:
	maze_manager = manager


func reset(start_position: Vector2i) -> void:
	player_position = start_position
	move_count = 0


func try_move(direction: Vector2i) -> bool:
	var next_position: Vector2i = player_position + direction

	if not maze_manager.is_walkable(next_position):
		return false

	player_position = next_position
	move_count += 1

	return true
