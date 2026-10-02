extends Node


func check_exit(game_manager) -> bool:
	# 종료된 게임의 결과를 다시 처리하지 않음
	if game_manager.state_manager.is_finished:
		return false

	# 시간이 끝난 상태에서는 성공 처리하지 않음
	if game_manager.timer_manager.remaining_time <= 0:
		return false

	if (
		game_manager.player_controller.player_position
		!= game_manager.maze_manager.exit_position
	):
		return false


	game_manager.timer_manager.stop_timer()

	# 클리어한 미로가 저장된 미로와 같을 때만 저장 삭제
	var saved_data: Dictionary = (
		game_manager.save_manager.load_game()
	)

	if (
		str(saved_data.get("maze_id", ""))
		== game_manager.get_current_maze_id()
	):
		game_manager.save_manager.delete_save()

	var maze_id: String = (
		game_manager.maze_registry.get_current_id()
	)


	var is_new_record: bool = false
	var ranked: bool = game_manager.current_game_mode in game_manager.record_manager.RANKED_MODES
	if ranked and not game_manager.used_bfs:
		is_new_record = game_manager.record_manager.save_best_record(
			maze_id,
			game_manager.player_controller.move_count,
			game_manager.current_game_mode
		)


	if is_new_record:
		game_manager.best_record = (
			game_manager.player_controller.move_count
		)

		game_manager.state_manager.finish_game(
			"출구에 도착했습니다!"
			+ "\n새로운 최고 기록입니다!"
		)

	else:
		game_manager.best_record = (
			game_manager.record_manager.load_best_record(
				maze_id, game_manager.current_game_mode
			)
		)

		game_manager.state_manager.finish_game(
			"출구에 도착했습니다!"
		)

	if game_manager.used_bfs:
		game_manager.state_manager.set_message(
			game_manager.state_manager.message + "\nBFS 사용: 최고 기록 집계 제외"
		)
	elif not ranked:
		game_manager.state_manager.set_message(
			game_manager.state_manager.message + "\n연속 스테이지: 최고 기록 집계 제외"
		)


	return true


func handle_time_up(game_manager) -> bool:
	if game_manager.state_manager.is_finished:
		return false

	game_manager.state_manager.finish_game(
		"시간 초과! 게임에 실패했습니다.",
		"timeout"
	)

	return true
