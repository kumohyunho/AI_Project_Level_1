extends Node


const SAVE_PATH := "user://game_save.json"


func has_save_file() -> bool:

	return (
		FileAccess.file_exists(
			SAVE_PATH
		)
	)


# =========================================================
# 저장
# =========================================================

func save_game(
	game_manager
) -> bool:

	var path_data: Array = []


	for position in (
		game_manager.player_controller.visited_path
	):

		path_data.append(
			{
				"x": position.x,
				"y": position.y
			}
		)


	var player_position: Vector2i = (
		game_manager.player_controller.player_position
	)


	# =====================================================
	# 현재 미로 상태 저장
	#
	# 먹은 K → .
	# 열린 D → .
	# 상태까지 그대로 보존
	# =====================================================

	var maze_rows: Array[String] = (
		_serialize_maze(
			game_manager.maze_manager.maze
		)
	)


	var data: Dictionary = {
		"game_mode": game_manager.current_game_mode,
		"used_bfs": game_manager.used_bfs,
		"stress_system": game_manager.stress_manager.serialize(),
		"stage_system": game_manager.stage_mode_manager.serialize(),

		"maze_id":
			game_manager.get_current_maze_id(),

		"player_x":
			player_position.x,

		"player_y":
			player_position.y,

		"move_count":
			game_manager.player_controller.move_count,

		"step_count":
			game_manager.player_controller.step_count,

		"remaining_time":
			game_manager.timer_manager.remaining_time,

		"key_count":
			game_manager.key_door_manager.key_count,

		# 구버전 호환
		"has_key":
			game_manager.key_door_manager.has_key,

		"visited_path":
			path_data,

		"maze_rows":
			maze_rows
	}


	var file: FileAccess = (
		FileAccess.open(
			SAVE_PATH,
			FileAccess.WRITE
		)
	)


	if file == null:

		return false


	file.store_string(
		JSON.stringify(
			data,
			"\t"
		)
	)


	file.close()


	return true


# =========================================================
# 불러오기
# =========================================================

func load_game() -> Dictionary:

	if not has_save_file():

		return {}


	var file: FileAccess = (
		FileAccess.open(
			SAVE_PATH,
			FileAccess.READ
		)
	)


	if file == null:

		return {}


	var text: String = (
		file.get_as_text()
	)


	file.close()


	var data: Variant = (
		JSON.parse_string(
			text
		)
	)


	if typeof(data) == TYPE_DICTIONARY:

		return (
			data as Dictionary
		)


	return {}


# =========================================================
# 저장 삭제
# =========================================================

func delete_save() -> bool:

	if not FileAccess.file_exists(
		SAVE_PATH
	):

		return true


	var error: Error = (
		DirAccess.remove_absolute(
			ProjectSettings.globalize_path(
				SAVE_PATH
			)
		)
	)


	return error == OK


# =========================================================
# 현재 미로 → 문자열 배열
# =========================================================

func _serialize_maze(
	maze: Array
) -> Array[String]:

	var rows: Array[String] = []


	for row_value in maze:

		var row: Array = (
			row_value
		)


		var text: String = ""


		for cell_value in row:

			text += str(
				cell_value
			)


		rows.append(
			text
		)


	return rows
