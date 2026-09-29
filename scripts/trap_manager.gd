extends Node

const PENALTY_TRAP := "T"
const RESET_TRAP := "R"

const MOVE_PENALTY := 5


func is_penalty_trap(cell: String) -> bool:
	return cell == PENALTY_TRAP


func is_reset_trap(cell: String) -> bool:
	return cell == RESET_TRAP


func apply_penalty_trap(player_controller) -> String:
	player_controller.move_count += MOVE_PENALTY

	return "함정을 밟았습니다! 이동 횟수 +" + str(MOVE_PENALTY)


func apply_reset_trap(
	player_controller,
	start_position: Vector2i
) -> String:

	player_controller.player_position = start_position

	return "함정을 밟았습니다! 시작 위치로 돌아갑니다."
