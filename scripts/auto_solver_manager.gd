extends Node

var auto_solving: bool = false


func start_auto_solve(
	game_manager,
	bfs_solver
) -> void:

	if game_manager.state_manager.is_finished:
		return

	if auto_solving:
		return

	var path: Array[Vector2i] = bfs_solver.find_path(
		game_manager.maze_manager,
		game_manager.player_controller.player_position,
		game_manager.key_door_manager.has_key
	)

	if path.is_empty():
		game_manager.state_manager.set_message(
			"출구까지 탐색 가능한 경로가 없습니다."
		)

		game_manager.state_changed.emit()
		return

	auto_solving = true

	game_manager.state_manager.set_message(
		"BFS 자동 탐색을 시작합니다."
	)

	game_manager.state_changed.emit()

	for i in range(1, path.size()):
		if game_manager.state_manager.is_finished:
			break

		var next_position: Vector2i = path[i]

		game_manager.player_controller.player_position = (
			next_position
		)

		game_manager.player_controller.move_count += 1

		if not game_manager.player_controller.visited_path.has(
			next_position
		):
			game_manager.player_controller.visited_path.append(
				next_position
			)

		var cell: String = (
			game_manager.maze_manager.get_cell(
				next_position
			)
		)

		# BFS가 열쇠를 획득
		if cell == "K":
			game_manager.key_door_manager.has_key = true

			game_manager.maze_manager.set_cell(
				next_position,
				"."
			)

			game_manager.state_manager.set_message(
				"BFS가 열쇠를 획득했습니다."
			)

		game_manager.state_changed.emit()

		await get_tree().create_timer(
			0.15
		).timeout

		if (
			next_position
			== game_manager.maze_manager.exit_position
		):
			game_manager.check_exit()
			break

	auto_solving = false
