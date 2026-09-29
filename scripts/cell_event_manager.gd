extends Node


func process_cell(
	cell: String,
	player_controller,
	maze_manager,
	key_door_manager,
	trap_manager
) -> String:

	# 열쇠
	if cell == "K":
		key_door_manager.has_key = true

		maze_manager.set_cell(
			player_controller.player_position,
			"."
		)

		return "열쇠를 획득했습니다!"

	# 이동 횟수 패널티 함정
	if trap_manager.is_penalty_trap(cell):
		return trap_manager.apply_penalty_trap(
			player_controller
		)

	# 시작 위치 복귀 함정
	if trap_manager.is_reset_trap(cell):
		return trap_manager.apply_reset_trap(
			player_controller,
			maze_manager.start_position
		)

	return ""
