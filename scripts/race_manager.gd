extends Node


const RacePathfinderScript = preload(
	"res://scripts/race_pathfinder.gd"
)

const TrailManagerScript = preload(
	"res://scripts/trail_manager.gd"
)


var race_pathfinder = (
	RacePathfinderScript.new()
)

var trail_manager = (
	TrailManagerScript.new()
)


var game_manager


var mode_enabled: bool = false
var running: bool = false


var ai_start_position: Vector2i = Vector2i(
	-1,
	-1
)

var ai_position: Vector2i = Vector2i(
	-1,
	-1
)

var ai_key_count: int = 0

var ai_move_count: int = 0
var ai_step_count: int = 0

var player_initial_distance: int = -1
var ai_initial_distance: int = -1


var winner: String = ""
var race_reason: String = ""


# =========================================================
# 초기 연결
# =========================================================

func setup(manager) -> void:
	game_manager = manager


# =========================================================
# AI 대전 시작
# =========================================================

func start_mode(
	manager
) -> bool:

	game_manager = manager

	stop_mode()


	# AI 대전에서 K가 정확히 1개라면
	# 두 번째 K를 일반 바닥에 추가한다.
	_ensure_two_keys(
		manager
	)


	ai_start_position = (
		await _select_ai_start_position(
			manager
		)
	)


	if ai_start_position == Vector2i(
		-1,
		-1
	):
		manager.state_manager.set_message(
			"AI 시작 위치를 배치할 수 없습니다."
			+ "\n다른 미로를 선택한 뒤 다시 시도하세요."
		)

		return false


	mode_enabled = true
	running = true

	winner = ""
	race_reason = ""

	ai_position = ai_start_position

	ai_key_count = 0
	ai_move_count = 0
	ai_step_count = 0

	trail_manager.reset()


	manager.state_manager.set_message(
		"AI 대전 시작!"
		+ "\n상대 경로는 통과 불가 · Space: 턴 넘기기"
	)


	return true


func stop_mode() -> void:

	mode_enabled = false
	running = false

	winner = ""
	race_reason = ""

	ai_start_position = Vector2i(
		-1,
		-1
	)

	ai_position = Vector2i(
		-1,
		-1
	)

	ai_key_count = 0
	ai_move_count = 0
	ai_step_count = 0

	player_initial_distance = -1
	ai_initial_distance = -1

	trail_manager.reset()


# 대기 턴에는 위치·이동 횟수·경로 벽을 변경하지 않는다.
func pass_player_turn(manager) -> bool:
	if not _can_take_turn(manager):
		return false
	return _take_ai_turn(manager, "플레이어가 턴을 넘겼습니다.")


func _can_take_turn(manager) -> bool:
	return (
		mode_enabled and running
		and not manager.state_manager.is_finished
		and manager.timer_manager.remaining_time > 0
		and not manager.timer_manager.timer.paused
	)


func _player_reset_blocked(manager) -> bool:
	var destination: Vector2i = manager.maze_manager.start_position
	return (
		destination == ai_position
		or not manager.maze_manager.is_walkable(destination)
		or trail_manager.is_blocked_for_player(
			destination, manager.maze_manager.start_position,
			manager.maze_manager.exit_position
		)
	)


# =========================================================
# 플레이어 1턴
# =========================================================

func handle_player_turn(
	manager,
	direction: Vector2i
) -> bool:

	if not _can_take_turn(manager):
		return false

	if (
		absi(direction.x)
		+ absi(direction.y)
		!= 1
	):
		return false


	var origin: Vector2i = (
		manager.player_controller.player_position
	)

	var entered_position: Vector2i = (
		origin + direction
	)


	# =====================================================
	# AI의 지나온 길 차단
	# =====================================================

	if trail_manager.is_blocked_for_player(
		entered_position,
		manager.maze_manager.start_position,
		manager.maze_manager.exit_position
	):

		manager.state_manager.set_message(
			"AI가 지나간 길이라 이동할 수 없습니다."
		)

		manager.state_changed.emit()

		return false


	# AI의 현재 위치에는 들어갈 수 없다.
	if entered_position == ai_position:

		manager.state_manager.set_message(
			"AI가 현재 서 있는 위치로 이동할 수 없습니다."
		)

		manager.state_changed.emit()

		return false


	# 복귀할 수 없는 R은 진입 전에 거부하여 이동 횟수도 증가시키지 않는다.
	if manager.maze_manager.get_cell(entered_position) == "R" and _player_reset_blocked(manager):
		manager.state_manager.set_message("R 복귀 위치가 막혀 있습니다. Space로 턴을 넘길 수 있습니다.")
		manager.state_changed.emit()
		return false


	manager.state_manager.set_message("")


	var steps_before: int = (
		manager.player_controller.step_count
	)


	var changed: bool = (
		manager.player_action_manager.move_player(
			manager,
			direction,
			false
		)
	)


	var moved: bool = (
		manager.player_controller.step_count
		> steps_before
	)


	# 벽 등으로 실제 상태 변화가 없음
	if not changed:
		return false


	# 잠긴 D처럼 메시지만 갱신되고 실제 이동하지 않은 경우
	if not moved:

		manager.state_changed.emit()

		return false


	var player_event_message: String = (
		manager.state_manager.message
	)


	var final_position: Vector2i = (
		manager.player_controller.player_position
	)


	trail_manager.record_player_move(
		origin,
		entered_position,
		final_position,
		manager.maze_manager.start_position,
		manager.maze_manager.exit_position
	)


	# =====================================================
	# 플레이어 선착순 도착
	# =====================================================

	if (
		entered_position
		== manager.maze_manager.exit_position
		or final_position
		== manager.maze_manager.exit_position
	):

		_finish_race(
			manager,
			"player",
			"race_player_exit",
			"플레이어가 AI보다 먼저 출구에 도착했습니다."
		)

		return true


	# 이동 성공 후 AI가 한 턴 행동한다. Space 대기도 같은 AI 턴을 사용한다.
	return _take_ai_turn(
		manager,
		player_event_message
	)


# =========================================================
# AI 1턴
# =========================================================

func _take_ai_turn(
	manager,
	player_event_message: String
) -> bool:

	if not running:
		return false


	# 플레이어의 지나온 길 + 현재 위치를 AI에게 장애물로 준다.
	var blocked_for_ai: Array[Vector2i] = (
		trail_manager.get_player_trail()
	)


	if (
		manager.player_controller.player_position
		!= manager.maze_manager.exit_position
	):

		blocked_for_ai.append(
			manager.player_controller.player_position
		)


	# 매 턴 현재 상태에서 BFS를 다시 계산한다.
	var path: Array[Vector2i] = (
		race_pathfinder.find_path(
			manager.maze_manager,
			ai_position,
			ai_key_count,
			blocked_for_ai,
			ai_start_position
		)
	)


	# 경로가 없으면 AI는 대기한다. 양쪽 모두 진행할 수 없으면 기존 시간 초과 규칙을 따른다.
	if path.is_empty():

		_set_turn_messages(
			manager,
			player_event_message,
			"AI가 현재 출구 경로를 찾지 못해 대기합니다."
		)

		manager.state_changed.emit()

		return true


	if path.size() == 1:

		_finish_race(
			manager,
			"ai",
			"race_ai_exit",
			"AI가 먼저 출구에 도착했습니다."
		)

		return true


	var origin: Vector2i = (
		ai_position
	)

	var entered_position: Vector2i = (
		path[1]
	)


	var cell: String = (
		manager.maze_manager.get_cell(
			entered_position
		)
	)


	# 안전 검사
	if (
		cell == "D"
		and ai_key_count <= 0
	):

		_set_turn_messages(
			manager,
			player_event_message,
			"AI가 잠긴 문 앞에서 대기합니다."
		)

		manager.state_changed.emit()

		return true


	# BFS 결과를 실행하기 직전에도 R 목적지를 확인한다.
	if cell == "R" and (
		blocked_for_ai.has(ai_start_position)
		or not manager.maze_manager.is_walkable(ai_start_position)
	):
		_set_turn_messages(manager, player_event_message, "AI의 R 복귀 위치가 막혀 대기합니다.")
		manager.state_changed.emit()
		return true


	ai_position = entered_position

	ai_move_count += 1
	ai_step_count += 1


	var ai_event_message: String = (
		_process_ai_cell(
			manager,
			cell,
			entered_position
		)
	)


	var final_position: Vector2i = (
		ai_position
	)


	trail_manager.record_ai_move(
		origin,
		entered_position,
		final_position,
		manager.maze_manager.start_position,
		manager.maze_manager.exit_position
	)


	# =====================================================
	# AI 선착순 도착
	# =====================================================

	if (
		entered_position
		== manager.maze_manager.exit_position
		or final_position
		== manager.maze_manager.exit_position
	):

		_finish_race(
			manager,
			"ai",
			"race_ai_exit",
			"AI가 플레이어보다 먼저 출구에 도착했습니다."
		)

		return true


	_set_turn_messages(manager, player_event_message, ai_event_message)
	manager.state_changed.emit()
	return true


# =========================================================
# AI 셀 이벤트
# =========================================================

func _process_ai_cell(
	manager,
	cell: String,
	entered_position: Vector2i
) -> String:

	match cell:

		"K":
			ai_key_count += 1

			manager.maze_manager.set_cell(
				entered_position,
				"."
			)

			return (
				"AI가 열쇠를 획득했습니다."
			)


		"D":
			if ai_key_count <= 0:
				return ""

			ai_key_count -= 1

			manager.maze_manager.set_cell(
				entered_position,
				"."
			)

			return (
				"AI가 열쇠 1개를 사용해 문을 열었습니다."
			)


		"T":
			ai_move_count += (
				manager.trap_manager.MOVE_PENALTY
			)

			return (
				"AI가 T 함정을 밟았습니다."
				+ " 이동 횟수 +"
				+ str(
					manager.trap_manager.MOVE_PENALTY
				)
			)


		"R":
			ai_position = (
				ai_start_position
			)

			return (
				"AI가 R 함정을 밟아"
				+ " AI 시작 위치로 돌아갔습니다."
			)


	return ""


# =========================================================
# 시간 초과
# =========================================================

func handle_time_up(
	manager
) -> void:

	if not mode_enabled:
		return

	if not running:
		return


	_finish_race(
		manager,
		"none",
		"race_timeout",
		"제한 시간 안에 승부가 결정되지 않았습니다."
	)


# =========================================================
# 대전 종료
# =========================================================

func _finish_race(
	manager,
	result_winner: String,
	reason: String,
	text: String
) -> void:

	if not running:
		return


	running = false

	winner = result_winner
	race_reason = reason


	manager.timer_manager.stop_timer()
	manager.auto_solver_manager.cancel_auto_solve()
	manager.stress_manager.stop_session()


	var result_text: String = (
		text
		+ "\n\n플레이어 이동 횟수 : "
		+ str(
			manager.player_controller.move_count
		)
		+ "\nAI 이동 횟수 : "
		+ str(
			ai_move_count
		)
		+ "\n플레이어 실제 이동 : "
		+ str(
			manager.player_controller.step_count
		)
		+ "\nAI 실제 이동 : "
		+ str(
			ai_step_count
		)
	)


	manager.state_manager.finish_game(
		result_text,
		reason
	)


	manager.game_finished.emit()
	manager.state_changed.emit()


# =========================================================
# AI 시작 위치 선택
#
# 플레이어 최단 경로 바깥의 일반 바닥(.) 중
# 출구까지의 BFS 길이가 플레이어와 비슷한 위치를 우선한다.
# 동일 S 출발로 인한 첫 턴 즉시 봉쇄를 피하기 위한 처리이다.
# =========================================================

func _select_ai_start_position(
	manager
) -> Vector2i:

	var player_path: Array[Vector2i] = (
		race_pathfinder.find_path(
			manager.maze_manager,
			manager.maze_manager.start_position,
			0,
			[],
			manager.maze_manager.start_position
		)
	)


	if player_path.is_empty():
		return Vector2i(
			-1,
			-1
		)


	var player_steps: int = player_path.size() - 1
	player_initial_distance = player_steps


	var player_path_lookup: Dictionary = {}

	for position: Vector2i in player_path:
		player_path_lookup[position] = true


	var best_off_path: Vector2i = Vector2i(
		-1,
		-1
	)

	var best_off_score: int = 2147483647


	var best_any: Vector2i = Vector2i(
		-1,
		-1
	)

	var best_any_score: int = 2147483647
	var best_any_steps: int = -1
	var best_off_steps: int = -1


	var evaluated_candidates: int = 0
	var frame_started_usec: int = Time.get_ticks_usec()

	for y: int in range(
		manager.maze_manager.maze.size()
	):

		var row: Array = (
			manager.maze_manager.maze[y]
		)


		for x: int in range(
			row.size()
		):

			var position := Vector2i(
				x,
				y
			)


			# 특수 셀 위에서 시작하지 않는다.
			if str(
				row[x]
			) != ".":
				continue


			if (
				_manhattan(
					position,
					manager.maze_manager.start_position
				)
				< 4
			):
				continue


			if (
				_manhattan(
					position,
					manager.maze_manager.exit_position
				)
				< 4
			):
				continue


			# 후보 평가가 8ms를 넘으면 다음 프레임으로 나눈다.
			# 한 번의 BFS 자체는 동기 실행된다.
			if is_inside_tree() and Time.get_ticks_usec() - frame_started_usec >= 8000:
				await get_tree().process_frame
				frame_started_usec = Time.get_ticks_usec()
			evaluated_candidates += 1
			if evaluated_candidates % 16 == 0:
				manager.state_manager.set_message("AI 시작 위치 계산 중: %d개 후보 검사" % evaluated_candidates)
				manager.state_changed.emit()

			var candidate_path: Array[Vector2i] = (
				race_pathfinder.find_path(
					manager.maze_manager,
					position,
					0,
					[],
					position
				)
			)


			if candidate_path.is_empty():
				continue


			var candidate_steps: int = (
				candidate_path.size() - 1
			)


			var score: int = absi(
				candidate_steps
				- player_steps
			)


			if score < best_any_score:
				best_any_score = score
				best_any = position
				best_any_steps = candidate_steps


			if (
				not player_path_lookup.has(
					position
				)
				and score < best_off_score
			):

				best_off_score = score
				best_off_path = position
				best_off_steps = candidate_steps


	if best_off_path != Vector2i(
		-1,
		-1
	):
		ai_initial_distance = best_off_steps
		return best_off_path


	ai_initial_distance = best_any_steps
	return best_any


func _manhattan(
	a: Vector2i,
	b: Vector2i
) -> int:

	return (
		absi(
			a.x - b.x
		)
		+ absi(
			a.y - b.y
		)
	)


# =========================================================
# AI 대전 열쇠 보정
# =========================================================

func _ensure_two_keys(
	manager
) -> void:

	var key_positions: Array[Vector2i] = []


	for y: int in range(
		manager.maze_manager.maze.size()
	):

		var row: Array = (
			manager.maze_manager.maze[y]
		)


		for x: int in range(
			row.size()
		):

			if str(
				row[x]
			) == "K":

				key_positions.append(
					Vector2i(
						x,
						y
					)
				)


	# 0개나 2개 이상이면 건드리지 않는다.
	if key_positions.size() != 1:
		return


	var original_key: Vector2i = (
		key_positions[0]
	)


	var reachable_cells: Array[Vector2i] = (
		_collect_reachable_floor_without_d(
			manager
		)
	)


	if reachable_cells.is_empty():

		print(
			"AI 대전: 두 번째 K를 배치할 수 있는 바닥이 없습니다."
		)

		return


	var second_key_position: Vector2i = (
		reachable_cells[0]
	)

	var best_distance: int = -1


	for position: Vector2i in reachable_cells:

		var distance: int = (
			_manhattan(
				position,
				original_key
			)
		)


		if distance > best_distance:

			best_distance = distance
			second_key_position = position


	manager.maze_manager.set_cell(
		second_key_position,
		"K"
	)


	print(
		"AI 대전: K 1개 감지 -> 두 번째 K 추가: ",
		second_key_position
	)


func _collect_reachable_floor_without_d(
	manager
) -> Array[Vector2i]:

	var result: Array[Vector2i] = []

	var start_position: Vector2i = (
		manager.maze_manager.start_position
	)


	var queue: Array[Vector2i] = [
		start_position
	]

	var visited: Dictionary = {
		start_position: true
	}

	var head: int = 0


	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]


	while head < queue.size():

		var current: Vector2i = (
			queue[head]
		)

		head += 1


		for direction: Vector2i in directions:

			var next_position: Vector2i = (
				current + direction
			)


			if not _is_inside_maze(
				manager,
				next_position
			):
				continue


			if visited.has(
				next_position
			):
				continue


			var cell: String = (
				manager.maze_manager.get_cell(
					next_position
				)
			)


			# 열쇠를 얻기 전에도 접근 가능한 영역만 사용한다.
			if (
				cell == "#"
				or cell == "D"
			):
				continue


			visited[next_position] = true

			queue.append(
				next_position
			)


			if (
				cell == "."
				and next_position
				!= manager.maze_manager.exit_position
			):

				result.append(
					next_position
				)


	return result


func _is_inside_maze(
	manager,
	position: Vector2i
) -> bool:

	if position.y < 0:
		return false

	if (
		position.y
		>= manager.maze_manager.maze.size()
	):
		return false

	if position.x < 0:
		return false

	if (
		position.x
		>= manager.maze_manager.maze[
			position.y
		].size()
	):
		return false

	return true


# =========================================================
# 메시지
# =========================================================

func _set_turn_messages(
	manager,
	player_message: String,
	ai_message: String
) -> void:

	var result: String = ""

	if player_message != "":
		result = player_message

	if ai_message != "":

		if result != "":
			result += "\n"

		result += ai_message


	manager.state_manager.set_message(
		result
	)


# =========================================================
# 외부 정보
# =========================================================

func is_mode_enabled() -> bool:
	return mode_enabled


func is_running() -> bool:
	return running


func get_result_title() -> String:

	match winner:

		"player":
			return "AI 대전 승리!"

		"ai":
			return "AI 대전 패배"

		_:
			return "AI 대전 시간 초과"


func get_ai_start_position() -> Vector2i:
	return ai_start_position


func get_ai_position() -> Vector2i:
	return ai_position


func get_ai_move_count() -> int:
	return ai_move_count


func get_ai_step_count() -> int:
	return ai_step_count


func get_ai_key_count() -> int:
	return ai_key_count


func get_player_trail() -> Array[Vector2i]:
	return trail_manager.get_player_trail()


func get_ai_trail() -> Array[Vector2i]:
	return trail_manager.get_ai_trail()


# 시작 시 K/D/R 규칙으로 계산한 값이며, 이동 중에는 다시 계산하지 않는다.
func get_player_initial_distance() -> int:
	return player_initial_distance


func get_ai_initial_distance() -> int:
	return ai_initial_distance
