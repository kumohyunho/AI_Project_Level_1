extends Node


var current_maze_id: String = "maze_01"
var current_maze_path: String = "res://maps/maze_01.txt"


var maze_paths: Dictionary = {
	"maze_01": "res://maps/maze_01.txt",
	"maze_02": "res://maps/maze_02.txt",
	"maze_03": "res://maps/maze_03.txt"
}


var maze_order: Array[String] = [
	"maze_01",
	"maze_02",
	"maze_03"
]


func select_next_maze() -> void:
	var index: int = maze_order.find(
		current_maze_id
	)

	index += 1

	if index >= maze_order.size():
		index = 0

	current_maze_id = maze_order[index]
	current_maze_path = maze_paths[current_maze_id]


func select_maze(maze_id: String) -> bool:
	if not maze_paths.has(maze_id):
		return false

	current_maze_id = maze_id
	current_maze_path = maze_paths[maze_id]

	return true


func register_maze(
	maze_id: String,
	maze_path: String
) -> void:

	maze_paths[maze_id] = maze_path

	if not maze_order.has(maze_id):
		maze_order.append(maze_id)


func get_current_id() -> String:
	return current_maze_id


func get_current_path() -> String:
	return current_maze_path


# =========================================================
# 등록된 미로 조회
# =========================================================

func has_maze(maze_id: String) -> bool:
	return maze_paths.has(maze_id)


func get_registered_ids() -> Array[String]:
	return maze_order.duplicate()


func get_generated_ids() -> Array[String]:
	var result: Array[String] = []

	for maze_id: String in maze_order:
		if maze_id.begins_with("generated_"):
			if maze_paths.has(maze_id):
				result.append(maze_id)

	return result
