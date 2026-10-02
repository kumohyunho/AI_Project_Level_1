extends Node


func build_status_text(
	game_manager
) -> String:

	var result: String = ""


	# =====================================================
	# 현재 미로
	# =====================================================

	if game_manager.is_stage_mode():

		result += (
			"스테이지 : "
			+ str(
				game_manager.get_stage_number()
			)
			+ " / "
			+ str(
				game_manager.get_total_stages()
			)
			+ "  ("
			+ game_manager.get_current_maze_id()
			+ ")"
		)

	else:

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
	# 열쇠
	#
	# bool 대신 실제 개수 출력
	# =====================================================

	result += (
		"\n열쇠 : "
		+ str(
			game_manager.get_key_count()
		)
		+ "개"
	)


	# =====================================================
	# 중요
	#
	# 여기에는 state_manager.message를 추가하지 않는다.
	#
	# 열쇠 획득 / 문 개방 / 함정 메시지가 HUD 줄 수를
	# 증가시키면서 미로 크기를 줄이는 문제를 방지한다.
	# =====================================================


	if game_manager.used_bfs:
		result += "\n기록 집계 : BFS 사용으로 제외"
	elif game_manager.is_stage_mode():
		result += "\n기록 집계 : 연속 스테이지 제외"

	if not game_manager.stress_manager.enabled:
		return result
	var stress_system = game_manager.stress_manager
	var stress_status: String = "정상"
	if stress_system.is_seizing:
		stress_status = "발작 %.1f초 · 조작 불가" % stress_system.remaining_seconds
	elif stress_system.stress >= stress_system.MAX_STRESS:
		stress_status = "발작 확률 30%/초"
	result += "\n스트레스 : %d / 10 · %s" % [stress_system.stress, stress_status]
	result += "\n횃불 : " + ("근처 · -2/초" if stress_system.torches.is_near(game_manager.get_player_position()) else "멀리 · +1/초")
	return result
