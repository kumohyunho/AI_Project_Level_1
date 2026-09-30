extends Node


func build_status_text(
	game_manager
) -> String:

	var result: String = ""


	# =====================================================
	# 현재 미로
	# =====================================================

	result += (
		"현재 미로 : "
		+ game_manager.get_current_maze_id()
	)


	# =====================================================
	# 이동 횟수
	# =====================================================

	result += (
		"\n이동 횟수 : "
		+ str(
			game_manager.get_move_count()
		)
	)


	# =====================================================
	# 남은 시간
	# =====================================================

	result += (
		"\n남은 시간 : "
		+ str(
			game_manager.get_remaining_time()
		)
		+ "초"
	)


	# =====================================================
	# 최고 기록
	# =====================================================

	var best_record: int = (
		game_manager.get_current_best_record()
	)

	if best_record == -1:

		result += (
			"\n최고 기록 : 없음"
		)

	else:

		result += (
			"\n최고 기록 : "
			+ str(best_record)
		)


	# =====================================================
	# 열쇠 상태
	# =====================================================

	if game_manager.get_has_key():

		result += (
			"\n열쇠 : 보유"
		)

	else:

		result += (
			"\n열쇠 : 없음"
		)


	# =====================================================
	# 일반 게임 메시지만 HUD에 출력
	#
	# 게임 종료 메시지는 Result Popup이 담당
	# =====================================================

	if not game_manager.get_is_finished():

		var message: String = (
			game_manager.get_message()
		)

		if message != "":

			result += (
				"\n\n"
				+ message
			)


	return result
