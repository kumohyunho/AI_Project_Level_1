extends Node


var auto_solving: bool = false

var _run_id: int = 0


func cancel_auto_solve() -> void:

	_run_id += 1

	auto_solving = false


func start_auto_solve(
	game_manager,
	bfs_solver
) -> void:

	if game_manager.state_manager.is_finished:

		return


	if (
		game_manager.timer_manager.remaining_time
		<= 0
	):

		return


	if auto_solving:

		return


	# =====================================================
	# 현재 보유 열쇠 개수까지 포함해서 BFS
	# =====================================================

	var path: Array[Vector2i] = (
		bfs_solver.find_path(
			game_manager.maze_manager,
			game_manager.player_controller.player_position,
			game_manager.key_door_manager.key_count
		)
	)


	if path.is_empty():

		game_manager.state_manager.set_message(
			"출구까지 탐색 가능한 경로가 없습니다."
		)

		game_manager.state_changed.emit()

		return


	if path.size() == 1:

		game_manager.check_exit()

		return


	_run_id += 1


	var current_run: int = (
		_run_id
	)


	auto_solving = true


	game_manager.state_manager.set_message(
		"BFS 자동 탐색을 시작합니다."
	)


	game_manager.state_changed.emit()


	for i: int in range(
		1,
		path.size()
	):

		if current_run != _run_id:

			return


		if game_manager.state_manager.is_finished:

			break


		if (
			game_manager.timer_manager.remaining_time
			<= 0
		):

			break


		var entered_position: Vector2i = (
			path[i]
		)


		# =================================================
		# R 복귀를 반영하기 위해
		# 현재 실제 플레이어 위치 기준으로 계산
		# =================================================

		var direction: Vector2i = (
			entered_position
			- game_manager.player_controller.player_position
		)


		if (
			abs(direction.x)
			+ abs(direction.y)
			!= 1
		):

			game_manager.state_manager.set_message(
				"경로와 현재 위치가 달라 "
				+ "자동 탐색을 중단합니다."
			)


			game_manager.state_changed.emit()

			break


		game_manager.move_player(
			direction,
			true
		)


		if game_manager.state_manager.is_finished:

			break


		await (
			get_tree()
			.create_timer(0.15)
			.timeout
		)


		if current_run != _run_id:

			return


	if current_run == _run_id:

		auto_solving = false
