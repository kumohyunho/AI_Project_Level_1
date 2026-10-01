extends Node


func process_cell(
	cell: String,
	player_controller,
	maze_manager,
	key_door_manager,
	trap_manager
) -> String:


	# =====================================================
	# 열쇠 K
	# =====================================================

	if cell == "K":

		key_door_manager.add_key()


		# 먹은 열쇠는 바닥으로 변경
		maze_manager.set_cell(
			player_controller.player_position,
			"."
		)


		return (
			"열쇠를 획득했습니다!"
		)


	# =====================================================
	# 잠긴 문 D
	#
	# 문 한 개를 열 때 열쇠 한 개 소비
	# =====================================================

	if cell == "D":

		var opened: bool = (
			key_door_manager.consume_key()
		)


		if opened:

			# 열린 문은 일반 바닥으로 변경
			# 다시 지나갈 때 열쇠를 또 사용하지 않음
			maze_manager.set_cell(
				player_controller.player_position,
				"."
			)


			return (
				"열쇠 1개를 사용해 문을 열었습니다!"
			)


		return ""


	# =====================================================
	# 이동 횟수 패널티 함정 T
	# =====================================================

	if trap_manager.is_penalty_trap(
		cell
	):

		return (
			trap_manager.apply_penalty_trap(
				player_controller
			)
		)


	# =====================================================
	# 시작점 복귀 R
	# =====================================================

	if trap_manager.is_reset_trap(
		cell
	):

		return (
			trap_manager.apply_reset_trap(
				player_controller,
				maze_manager.start_position
			)
		)


	return ""
