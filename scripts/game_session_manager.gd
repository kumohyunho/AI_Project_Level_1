extends Node


func start_new_game(game_manager) -> bool:
	# 새 게임 시작 시 기존 이어하기 데이터 삭제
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


	# 플레이어 초기화
	game_manager.player_controller.reset(
		game_manager.maze_manager.start_position
	)


	var maze_id: String = (
		game_manager.maze_registry.get_current_id()
	)


	# 최고 기록
	game_manager.best_record = (
		game_manager.record_manager.load_best_record(
			maze_id
		)
	)


	# BFS 경로 테스트
	var bfs_path: Array[Vector2i] = (
		game_manager.bfs_solver.find_path(
			game_manager.maze_manager,
			game_manager.player_controller.player_position,
			game_manager.key_door_manager.has_key
		)
	)

	print("BFS 경로: ", bfs_path)

	if not bfs_path.is_empty():
		print(
			"BFS 최소 이동 횟수: ",
			bfs_path.size() - 1
		)

	else:
		print(
			"출구까지 탐색 가능한 경로가 없습니다."
		)


	# 시간 제한
	game_manager.timer_manager.start_timer(60)

	return true


func save_current_game(game_manager) -> bool:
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


func continue_game(game_manager) -> bool:
	var data: Dictionary = (
		game_manager.save_manager.load_game()
	)

	if data.is_empty():
		return false


	# =========================
	# 미로 복원
	# =========================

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


	# =========================
	# 상태 복원
	# =========================

	game_manager.state_manager.reset()

	game_manager.state_manager.set_message(
		"저장된 게임을 불러왔습니다."
	)


	# 플레이어 위치
	game_manager.player_controller.player_position = (
		Vector2i(
			int(data["player_x"]),
			int(data["player_y"])
		)
	)


	# 이동 횟수
	game_manager.player_controller.move_count = int(
		data["move_count"]
	)


	# 실제 이동 횟수
	# 이전 버전 저장 파일에는 step_count가 없을 수 있으므로
	# move_count를 대체값으로 사용한다.
	if data.has("step_count"):
		game_manager.player_controller.step_count = int(
			data["step_count"]
		)
	else:
		game_manager.player_controller.step_count = int(
			data["move_count"]
		)


	# 열쇠 상태
	game_manager.key_door_manager.has_key = bool(
		data["has_key"]
	)


	# =========================
	# 지나온 경로
	# =========================

	game_manager.player_controller.visited_path.clear()

	for value in data["visited_path"]:
		game_manager.player_controller.visited_path.append(
			Vector2i(
				int(value["x"]),
				int(value["y"])
			)
		)


	# 열쇠를 이미 획득한 경우 K 제거
	if game_manager.key_door_manager.has_key:
		for y in range(
			game_manager.maze_manager.maze.size()
		):
			for x in range(
				game_manager.maze_manager.maze[y].size()
			):
				if (
					game_manager.maze_manager.maze[y][x]
					== "K"
				):
					game_manager.maze_manager.maze[y][x] = "."


	# 최고 기록
	game_manager.best_record = (
		game_manager.record_manager.load_best_record(
			maze_id
		)
	)


	# 남은 시간
	game_manager.timer_manager.start_timer(
		int(data["remaining_time"])
	)

	return true
