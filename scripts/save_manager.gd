extends Node

const SAVE_PATH := "user://game_save.json"


func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game(game_manager) -> bool:
	var path_data: Array = []

	for position in game_manager.player_controller.visited_path:
		path_data.append({
			"x": position.x,
			"y": position.y
		})

	var player_position: Vector2i = (
		game_manager.player_controller.player_position
	)

	var data: Dictionary = {
		"maze_id": game_manager.get_current_maze_id(),

		"player_x": player_position.x,
		"player_y": player_position.y,

		"move_count":
			game_manager.player_controller.move_count,

		"step_count":
			game_manager.player_controller.step_count,

		"remaining_time":
			game_manager.timer_manager.remaining_time,

		"has_key":
			game_manager.key_door_manager.has_key,

		"visited_path":
			path_data
	}

	var file: FileAccess = FileAccess.open(
		SAVE_PATH,
		FileAccess.WRITE
	)

	if file == null:
		return false

	file.store_string(
		JSON.stringify(data, "\t")
	)

	file.close()

	return true


func load_game() -> Dictionary:
	if not has_save_file():
		return {}

	var file: FileAccess = FileAccess.open(
		SAVE_PATH,
		FileAccess.READ
	)

	if file == null:
		return {}

	var text: String = file.get_as_text()
	file.close()

	var data: Variant = JSON.parse_string(text)

	if typeof(data) == TYPE_DICTIONARY:
		return data as Dictionary

	return {}


func delete_save() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return true

	var error: Error = DirAccess.remove_absolute(
		ProjectSettings.globalize_path(SAVE_PATH)
	)

	return error == OK
