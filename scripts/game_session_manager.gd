extends Node


# =========================================================
# 새 게임
# =========================================================

func start_new_game(
	game_manager,
	timer_seconds: int = 60,
	clear_existing_save: bool = false
) -> bool:

	if clear_existing_save:
		game_manager.save_manager.delete_save()


	game_manager.state_manager.reset()

	game_manager.key_door_manager.reset()


	var maze_path: String = (
		game_manager.maze_registry.get_current_path()
	)


	var success: bool = (
		game_manager.maze_manager.load_maze(
			maze_path
		)
	)


	if not success:

		game_manager.state_manager.set_message(
			"미로를 불러올 수 없습니다."
		)

		return false


	game_manager.player_controller.reset(
		game_manager.maze_manager.start_position
	)


	var maze_id: String = (
		game_manager.maze_registry.get_current_id()
	)


	game_manager.best_record = (
		game_manager.record_manager.load_best_record(
			maze_id
		)
	)


	# =====================================================
	# BFS 테스트
	# =====================================================

	var bfs_path: Array[Vector2i] = (
		game_manager.bfs_solver.find_path(
			game_manager.maze_manager,
			game_manager.player_controller.player_position,
			game_manager.key_door_manager.key_count
		)
	)


	print(
		"BFS 경로: ",
		bfs_path
	)


	if not bfs_path.is_empty():

		print(
			"BFS 최소 이동 횟수: ",
			bfs_path.size() - 1
		)

	else:

		print(
			"출구까지 탐색 가능한 경로가 없습니다."
		)


	game_manager.timer_manager.start_timer(
		maxi(timer_seconds, 0)
	)


	return true


# =========================================================
# 저장
# =========================================================

func save_current_game(
	game_manager
) -> bool:

	if game_manager.state_manager.is_finished:

		return false


	var success: bool = (
		game_manager.save_manager.save_game(
			game_manager
		)
	)


	if success:

		game_manager.state_manager.set_message(
			"게임을 저장했습니다."
		)

	else:

		game_manager.state_manager.set_message(
			"게임 저장에 실패했습니다."
		)


	return success


# =========================================================
# 이어하기
# =========================================================

func continue_game(
	game_manager
) -> bool:

	var data: Dictionary = (
		game_manager.save_manager.load_game()
	)


	if data.is_empty():

		return false


	# =====================================================
	# 미로
	# =====================================================

	var maze_id: String = str(
		data["maze_id"]
	)


	if not game_manager.maze_registry.select_maze(
		maze_id
	):

		return false


	var maze_path: String = (
		game_manager.maze_registry.get_current_path()
	)


	if not game_manager.maze_manager.load_maze(
		maze_path
	):

		return false


	# =====================================================
	# 저장 당시 미로 상태 복원
	# =====================================================

	if data.has(
		"maze_rows"
	):

		_restore_maze_rows(
			game_manager.maze_manager,
			data["maze_rows"]
		)


	# =====================================================
	# 게임 상태
	# =====================================================

	game_manager.state_manager.reset()


	game_manager.state_manager.set_message(
		"저장된 게임을 불러왔습니다."
	)


	# =====================================================
	# 위치
	# =====================================================

	game_manager.player_controller.player_position = (
		Vector2i(
			int(
				data["player_x"]
			),
			int(
				data["player_y"]
			)
		)
	)


	# =====================================================
	# 이동 횟수
	# =====================================================

	game_manager.player_controller.move_count = int(
		data["move_count"]
	)


	# =====================================================
	# 실제 이동 횟수
	# =====================================================

	if data.has(
		"step_count"
	):

		game_manager.player_controller.step_count = int(
			data["step_count"]
		)

	else:

		game_manager.player_controller.step_count = int(
			data["move_count"]
		)


	# =====================================================
	# 열쇠 개수
	# =====================================================

	if data.has(
		"key_count"
	):

		game_manager.key_door_manager.key_count = int(
			data["key_count"]
		)


	# 이전 저장파일 호환
	elif data.has(
		"has_key"
	):

		if bool(
			data["has_key"]
		):

			game_manager.key_door_manager.key_count = 1

		else:

			game_manager.key_door_manager.key_count = 0


	else:

		game_manager.key_door_manager.key_count = 0


	# =====================================================
	# 지나온 경로
	# =====================================================

	game_manager.player_controller.visited_path.clear()


	for value in data[
		"visited_path"
	]:

		game_manager.player_controller.visited_path.append(
			Vector2i(
				int(
					value["x"]
				),
				int(
					value["y"]
				)
			)
		)


	# =====================================================
	# 최고 기록
	# =====================================================

	game_manager.best_record = (
		game_manager.record_manager.load_best_record(
			maze_id
		)
	)


	# =====================================================
	# 시간
	# =====================================================

	var saved_mode: String = str(data.get("game_mode", "normal"))
	game_manager.current_game_mode = (
		saved_mode
		if saved_mode in [
			"normal",
			"fog",
			"stress",
			"stage"
		]
		else "normal"
	)
	game_manager.stress_manager.restore(
		data.get("stress_system", {}),
		game_manager.current_game_mode == "stress"
	)

	# =====================================================
	# 연속 스테이지 저장 정보 복원
	# =====================================================

	if game_manager.current_game_mode == "stage":

		if not game_manager.stage_mode_manager.restore_run(
			game_manager,
			data.get("stage_system", {}),
			maze_id
		):

			game_manager.state_manager.set_message(
				game_manager.stage_mode_manager.get_last_error()
			)

			return false

	else:

		game_manager.stage_mode_manager.stop_run()


	game_manager.timer_manager.start_timer(
		int(
			data["remaining_time"]
		)
	)


	return true


# =========================================================
# 저장된 미로 복원
# =========================================================

func _restore_maze_rows(
	maze_manager,
	rows_value
) -> void:

	var restored_maze: Array = []


	for row_value in rows_value:

		var row_text: String = str(
			row_value
		)


		var row: Array = []


		for x: int in range(
			row_text.length()
		):

			row.append(
				row_text[x]
			)


		restored_maze.append(
			row
		)


	if not restored_maze.is_empty():

		maze_manager.maze = (
			restored_maze
		)
