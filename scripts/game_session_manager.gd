extends Node

const ModeRules = preload("res://scripts/mode_rules.gd")
var pending_stage_ids: Array[String] = []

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
			maze_id, game_manager.current_game_mode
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


	var saved_mode: String = str(data.get("game_mode", "normal"))
	game_manager.current_game_mode = ModeRules.normalize(saved_mode)
	# 구버전 저장은 BFS 사용 여부를 알 수 없으므로 기록에서 제외한다.
	game_manager.used_bfs = bool(data.get("used_bfs", true))

	# =====================================================
	# 최고 기록
	# =====================================================

	game_manager.best_record = (
		game_manager.record_manager.load_best_record(
			maze_id, game_manager.current_game_mode
		)
	)


	# =====================================================
	# 시간
	# =====================================================

	game_manager.stress_manager.restore(
		data.get("stress_system", {}),
		ModeRules.has_feature(game_manager.current_game_mode, "stress")
	)

	# =====================================================
	# 연속 스테이지 저장 정보 복원
	# =====================================================

	if ModeRules.has_feature(game_manager.current_game_mode, "stage"):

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



# 기존 게임을 변경하기 전에 파일과 시작 조건을 검사한다.
func check_new_game(
	game_manager,
	mode: String
) -> String:

	pending_stage_ids.clear()

	# 일반 게임은 선택된 미로 하나만 검사
	if not ModeRules.has_feature(mode, "stage"):
		return _check_maze_file(
			game_manager,
			game_manager.maze_registry.get_current_id()
		)

	var required: int = (
		game_manager.stage_mode_manager.STAGE_COUNT
	)

	var candidates: Array[String] = (
		game_manager.maze_registry.get_generated_ids()
	)

	if candidates.size() < required:
		return (
			"연속 스테이지에는 생성된 미로가 최소 %d개 필요합니다."
			+ "\n현재 생성된 미로: %d개"
		) % [required, candidates.size()]

	candidates.shuffle()

	var checked_count: int = 0

	for maze_id in candidates:
		checked_count += 1

		var error: String = _check_maze_file(
			game_manager,
			maze_id
		)

		# 사용할 수 없는 미로는 건너뛰기
		if error != "":
			continue

		pending_stage_ids.append(maze_id)

		if pending_stage_ids.size() == required:
			print(
				"스테이지 미로 검사: ",
				checked_count,
				" / ",
				candidates.size()
			)
			return ""

	var valid_count: int = pending_stage_ids.size()
	pending_stage_ids.clear()

	return (
		"연속 스테이지에 사용할 정상 미로가 부족합니다."
		+ "\n필요: %d개 / 확인된 정상 미로: %d개"
	) % [required, valid_count]


func _check_maze_file(game_manager, maze_id: String) -> String:
	if not game_manager.maze_registry.has_maze(maze_id):
		return "등록된 미로를 찾을 수 없습니다: " + maze_id
	var path: String = game_manager.maze_registry.maze_paths[maze_id]
	var result: Dictionary = game_manager.maze_creation_manager.validator.validate_file(path)
	if not result.get("valid", false):
		return "미로를 불러올 수 없습니다: " + maze_id + "\n" + "\n".join(result.get("errors", []))
	return ""


func check_saved_game(game_manager) -> String:
	var data: Dictionary = game_manager.save_manager.load_game()
	if data.is_empty():
		return "저장된 게임이 없거나 저장 파일을 읽을 수 없습니다."
	for field in ["maze_id", "player_x", "player_y", "move_count", "remaining_time", "visited_path"]:
		if not data.has(field):
			return "저장 데이터에 필요한 항목이 없습니다: " + field
	for field in ["player_x", "player_y", "move_count", "remaining_time", "step_count", "key_count"]:
		if data.has(field) and not _is_nonnegative_integer(data[field]):
			return "저장 데이터의 숫자 형식이 올바르지 않습니다: " + field
	if int(data["remaining_time"]) <= 0:
		return "이미 제한 시간이 끝난 저장 데이터입니다."
	var maze_id: String = str(data["maze_id"])
	var error: String = _check_maze_file(game_manager, maze_id)
	if error != "":
		return error
	var maze = preload("res://scripts/maze_manager.gd").new()
	if not maze.load_maze(game_manager.maze_registry.maze_paths[maze_id]):
		maze.free()
		return "저장된 미로 파일을 읽을 수 없습니다."
	if data.has("maze_rows"):
		var rows = data["maze_rows"]
		if not (rows is Array) or rows.size() != maze.maze.size():
			maze.free()
			return "저장된 미로의 크기가 원본과 다릅니다."
		for y in range(rows.size()):
			if not (rows[y] is String) or rows[y].length() != maze.maze[y].size():
				maze.free()
				return "저장된 미로의 행 길이가 올바르지 않습니다."
			for x in range(rows[y].length()):
				var original: String = maze.maze[y][x]
				if rows[y][x] != original and not (original in ["K", "D"] and rows[y][x] == "."):
					maze.free()
					return "저장 이후 미로 파일이 변경되었거나 저장 데이터가 손상되었습니다."
		_restore_maze_rows(maze, rows)
	var position := Vector2i(int(data["player_x"]), int(data["player_y"]))
	var valid_position: bool = maze.is_walkable(position) and maze.get_cell(position) != "D"
	var visited = data["visited_path"]
	if not (visited is Array):
		maze.free()
		return "저장된 이동 경로 형식이 올바르지 않습니다."
	for point in visited:
		if not (point is Dictionary) or not _is_nonnegative_integer(point.get("x", -1)) or not _is_nonnegative_integer(point.get("y", -1)):
			maze.free()
			return "저장된 이동 경로 좌표가 올바르지 않습니다."
		if not maze.is_walkable(Vector2i(int(point["x"]), int(point["y"]))):
			maze.free()
			return "저장된 이동 경로가 미로 범위를 벗어났습니다."
	maze.free()
	if not valid_position:
		return "저장된 플레이어 위치가 올바르지 않습니다."
	if not (data.get("stress_system", {}) is Dictionary):
		return "저장된 스트레스 정보 형식이 올바르지 않습니다."
	var stress_data: Dictionary = data.get("stress_system", {})
	for field in ["version", "stress", "remaining", "second_clock", "move_clock", "move_interval", "episodes", "checks"]:
		if stress_data.has(field):
			var value = stress_data[field]
			if not (value is int or value is float) or not is_finite(float(value)):
				return "저장된 스트레스 수치가 올바르지 않습니다: " + field
	for field in ["target", "previous"]:
		if stress_data.has(field) and not _is_coordinate_pair(stress_data[field]):
			return "저장된 스트레스 좌표가 올바르지 않습니다."
	for field in ["route", "torches"]:
		var points = stress_data.get(field, [])
		if not (points is Array):
			return "저장된 스트레스 경로가 올바르지 않습니다."
		for point in points:
			if not _is_coordinate_pair(point):
				return "저장된 스트레스 경로 좌표가 올바르지 않습니다."
	if ModeRules.has_feature(str(data.get("game_mode", "normal")), "stage"):
		if not (data.get("stage_system", {}) is Dictionary):
			return "저장된 스테이지 정보 형식이 올바르지 않습니다."
		var checker = preload("res://scripts/stage_mode_manager.gd").new()
		var valid: bool = checker.restore_run(game_manager, data.get("stage_system", {}), maze_id)
		var stage_error: String = checker.get_last_error()
		var stage_ids: Array[String] = checker.get_stage_ids()
		checker.free()
		if not valid:
			return stage_error
		for stage_id in stage_ids:
			error = _check_maze_file(game_manager, stage_id)
			if error != "":
				return error
	return ""


func _is_nonnegative_integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= 0.0 and float(value) == floor(float(value))


func _is_coordinate_pair(value: Variant) -> bool:
	if not (value is Array) or value.size() != 2:
		return false
	for component in value:
		if not (component is int or component is float) or not is_finite(float(component)):
			return false
	return true
