extends Node


func build_maze_text(game_manager) -> String:
	var result: String = ""

	var maze: Array = game_manager.get_maze()

	var player_position: Vector2i = (
		game_manager.get_player_position()
	)

	var visited_path: Array[Vector2i] = (
		game_manager.get_visited_path()
	)

	for y in range(maze.size()):
		for x in range(maze[y].size()):
			var position := Vector2i(x, y)

			if position == player_position:
				result += "P"

			elif (
				position in visited_path
				and maze[y][x] == "."
			):
				result += "*"

			else:
				result += maze[y][x]

		result += "\n"

	return result



func build_status_text(game_manager) -> String:
	var result: String = ""

	result += (
		"현재 미로: "
		+ game_manager.get_current_maze_id()
	)

	result += (
		"\n\n이동 횟수: "
		+ str(game_manager.get_move_count())
	)

	result += (
		"\n남은 시간: "
		+ str(game_manager.get_remaining_time())
		+ "초"
	)

	var best_record: int = (
		game_manager.get_current_best_record()
	)

	if best_record == -1:
		result += "\n최고 기록: 없음"
	else:
		result += (
			"\n최고 기록: "
			+ str(best_record)
		)

	if game_manager.get_has_key():
		result += "\n열쇠: 보유"
	else:
		result += "\n열쇠: 없음"

	# =========================
	# 특수 요소 설명
	# =========================

	result += "\n\n[ 특수 요소 ]"
	result += "\nK : 열쇠"
	result += "\nD : 잠긴 문"
	result += "\nT : 이동 횟수 +5"
	result += "\nR : 시작 위치로 이동"

	var message: String = game_manager.get_message()

	if message != "":
		result += "\n\n" + message

	if game_manager.get_is_finished():
		result += "\n\nR : 다시 시작"
		result += "\nESC : 메인 메뉴"

	return result	
