extends Node


func move_player(
	game_manager,
	direction: Vector2i,
	from_auto: bool = false
) -> bool:

	if game_manager.state_manager.is_finished:
		return false

	if game_manager.timer_manager.remaining_time <= 0:
		return false

	if (
		game_manager.auto_solver_manager.auto_solving
		and not from_auto
	):
		return false



	var moved: bool = (
		game_manager.player_controller.try_move(
			direction
		)
	)


	# =========================
	# 이동 실패
	# =========================

	if not moved:
		var next_position: Vector2i = (
			game_manager.player_controller.player_position
			+ direction
		)

		if (
			game_manager.maze_manager.get_cell(
				next_position
			)
			== "D"
		):
			game_manager.state_manager.set_message(
				"문이 잠겨 있습니다. 열쇠가 필요합니다."
			)

			return true

		return false


	# =========================
	# 현재 칸 이벤트
	# =========================

	var current_cell: String = (
		game_manager.maze_manager.get_cell(
			game_manager.player_controller.player_position
		)
	)


	var event_message: String = (
		game_manager.cell_event_manager.process_cell(
			current_cell,
			game_manager.player_controller,
			game_manager.maze_manager,
			game_manager.key_door_manager,
			game_manager.trap_manager
		)
	)


	if event_message != "":
		game_manager.state_manager.set_message(
			event_message
		)


	return true
