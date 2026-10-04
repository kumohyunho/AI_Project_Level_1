extends Node

const ModeRules = preload("res://scripts/mode_rules.gd")


signal state_changed
signal game_finished


# =========================
# 기본 시스템
# =========================

var maze_manager = preload(
	"res://scripts/maze_manager.gd"
).new()

var player_controller = preload(
	"res://scripts/player_controller.gd"
).new()

var record_manager = preload(
	"res://scripts/record_manager.gd"
).new()

var bfs_solver = preload(
	"res://scripts/bfs_solver.gd"
).new()

var key_door_manager = preload(
	"res://scripts/key_door_manager.gd"
).new()

var trap_manager = preload(
	"res://scripts/trap_manager.gd"
).new()

var timer_manager = preload(
	"res://scripts/timer_manager.gd"
).new()

var save_manager = preload(
	"res://scripts/save_manager.gd"
).new()

var state_manager = preload(
	"res://scripts/game_state_manager.gd"
).new()

var cell_event_manager = preload(
	"res://scripts/cell_event_manager.gd"
).new()

var auto_solver_manager = preload(
	"res://scripts/auto_solver_manager.gd"
).new()

var maze_registry = preload(
	"res://scripts/maze_registry.gd"
).new()

var session_manager = preload(
	"res://scripts/game_session_manager.gd"
).new()

var result_manager = preload(
	"res://scripts/game_result_manager.gd"
).new()

var player_action_manager = preload(
	"res://scripts/player_action_manager.gd"
).new()

var route_analysis_manager = preload(
	"res://scripts/route_analysis_manager.gd"
).new()

var maze_creation_manager = preload(
	"res://scripts/maze_creation_manager.gd"
).new()

var stage_mode_manager = preload(
	"res://scripts/stage_mode_manager.gd"
).new()

var race_manager = preload(
	"res://scripts/race_manager.gd"
).new()


# =========================
# 현재 게임 데이터
# =========================

var best_record: int = -1

var stress_manager = preload(
	"res://scripts/stress_manager.gd"
).new()

var session_maze_id: String = ""

var current_game_mode: String = "normal"

var used_bfs: bool = false


func _ready() -> void:
	add_child(maze_manager)
	add_child(player_controller)
	add_child(record_manager)
	add_child(bfs_solver)

	add_child(key_door_manager)
	add_child(trap_manager)

	add_child(timer_manager)
	add_child(save_manager)

	add_child(state_manager)
	add_child(cell_event_manager)
	add_child(auto_solver_manager)

	add_child(maze_registry)
	add_child(session_manager)
	add_child(result_manager)
	add_child(player_action_manager)
	add_child(route_analysis_manager)
	add_child(maze_creation_manager)
	add_child(stage_mode_manager)
	add_child(race_manager)
	add_child(stress_manager)

	stress_manager.setup(
		self
	)
	

	player_controller.setup(
		maze_manager,
		key_door_manager
	)


	timer_manager.time_changed.connect(
		_on_time_changed
	)

	timer_manager.time_up.connect(
		_on_time_up
	)


	maze_creation_manager.setup(
		maze_registry
	)


# =========================
# 게임 시작
# =========================

func start_game(
	mode: String = "normal"
) -> bool:



	var error: String = (
		session_manager.check_new_game(
			self,
			mode
		)
	)


	if error != "":
		state_manager.set_message(
			error
		)

		return false

	# 검증에 실패하면 기존 대전과 일시정지 상태를 보존한다.
	race_manager.stop_mode()


	current_game_mode = (
		ModeRules.normalize(
			mode
		)
	)


	auto_solver_manager.cancel_auto_solve()
	timer_manager.stop_timer()
	stress_manager.stop_session()


	# =====================================================
	# 연속 스테이지 모드
	# =====================================================

	if ModeRules.has_feature(
		current_game_mode,
		"stage"
	):

		if not stage_mode_manager.start_run(
			self,
			session_manager.pending_stage_ids
		):

			state_manager.set_message(
				stage_mode_manager.get_last_error()
			)

			state_changed.emit()

			return false

	else:

		stage_mode_manager.stop_run()


	used_bfs = false


	var success: bool = (
		session_manager.start_new_game(
			self
		)
	)


	if success:

		session_maze_id = (
			maze_registry.get_current_id()
		)


		stress_manager.start_session(
			ModeRules.has_feature(
				current_game_mode,
				"stress"
			)
		)


	state_changed.emit()

	return success


# =========================
# AI 대전 시작
# =========================

func start_race_game() -> bool:
	var error: String = session_manager.check_new_game(self, "normal")

	if error != "":
		state_manager.set_message(error)
		state_changed.emit()
		return false

	var next_maze_id: String = maze_registry.get_current_id()
	var next_maze_path: String = maze_registry.get_current_path()

	# 기존 미로와 분리된 임시 미로를 준비한다.
	var prepared_maze = preload(
		"res://scripts/maze_manager.gd"
	).new()

	if not prepared_maze.load_maze(next_maze_path):
		prepared_maze.free()
		state_manager.set_message("미로를 불러올 수 없습니다.")
		state_changed.emit()
		return false

	var prepared_race = preload(
		"res://scripts/race_manager.gd"
	).new()

	add_child(prepared_race)

	# 배치는 임시 미로에서 계산하고 안내는 기존 UI에 표시한다.
	var preparation_context: Dictionary = {
		"maze_manager": prepared_maze,
		"state_manager": state_manager,
		"state_changed": state_changed,
	}

	var timer_was_paused: bool = timer_manager.timer.paused
	var session_was_paused: bool = stress_manager.paused

	timer_manager.pause_timer()
	stress_manager.paused = true

	var prepared: bool = await prepared_race.start_mode(
		preparation_context
	)

	# 준비 실패 시 임시 객체만 정리하고 기존 대전을 보존한다.
	if not prepared:
		remove_child(prepared_race)
		prepared_race.free()
		prepared_maze.free()

		timer_manager.timer.paused = timer_was_paused
		stress_manager.paused = session_was_paused

		state_changed.emit()
		return false

	# 준비가 성공한 경우에만 기존 게임을 새 대전으로 교체한다.
	auto_solver_manager.cancel_auto_solve()
	timer_manager.stop_timer()
	stress_manager.stop_session()
	stage_mode_manager.stop_run()

	race_manager.stop_mode()

	race_manager.mode_enabled = prepared_race.mode_enabled
	race_manager.running = prepared_race.running
	race_manager.ai_start_position = prepared_race.ai_start_position
	race_manager.ai_position = prepared_race.ai_position
	race_manager.player_initial_distance = (
		prepared_race.player_initial_distance
	)
	race_manager.ai_initial_distance = (
		prepared_race.ai_initial_distance
	)

	remove_child(prepared_race)
	prepared_race.free()

	# 준비된 미로를 사용하므로 파일을 다시 읽지 않는다.
	maze_manager.maze = prepared_maze.maze
	maze_manager.start_position = prepared_maze.start_position
	maze_manager.exit_position = prepared_maze.exit_position

	prepared_maze.free()

	current_game_mode = "normal"
	session_maze_id = next_maze_id
	used_bfs = false

	state_manager.reset()
	key_door_manager.reset()
	player_controller.reset(maze_manager.start_position)

	best_record = record_manager.load_best_record(
		next_maze_id,
		current_game_mode
	)

	stress_manager.start_session(false)

	state_manager.set_message(
		"AI 대전 시작!"
		+ "\n상대 경로는 통과 불가 · Space: 턴 넘기기"
	)

	timer_manager.start_timer(60)
	state_changed.emit()

	return true


# =========================
# 이어하기
# =========================

func continue_game() -> bool:



	var error: String = (
		session_manager.check_saved_game(
			self
		)
	)


	if error != "":
		state_manager.set_message(
			error
		)

		return false

	# 검증에 실패하면 기존 대전과 일시정지 상태를 보존한다.
	race_manager.stop_mode()


	auto_solver_manager.cancel_auto_solve()
	timer_manager.stop_timer()

	stress_manager.stop_session()
	stage_mode_manager.stop_run()


	var success: bool = (
		session_manager.continue_game(
			self
		)
	)


	if success:

		session_maze_id = (
			maze_registry.get_current_id()
		)


		if not ModeRules.has_feature(
			current_game_mode,
			"stage"
		):

			stage_mode_manager.stop_run()


		state_changed.emit()


	return success


# =========================
# 저장
# =========================

func save_current_game() -> bool:

	if race_manager.is_mode_enabled():

		state_manager.set_message(
			"AI 대전 모드에서는 저장 기능을 사용할 수 없습니다."
		)

		state_changed.emit()

		return false


	var success: bool = (
		session_manager.save_current_game(
			self
		)
	)


	state_changed.emit()

	return success


# =========================
# 플레이어 이동
# =========================

func move_player(
	direction: Vector2i,
	from_auto: bool = false,
	from_stress: bool = false
) -> void:

	# AI 대전에서는 RaceManager가 플레이어와 AI의
	# 한 턴씩 이동을 모두 관리한다.
	if race_manager.is_mode_enabled():

		if (
			race_manager.is_running()
			and not from_auto
			and not from_stress
		):

			race_manager.handle_player_turn(
				self,
				direction
			)

		return


	if stress_manager.paused:
		return

	if not stress_manager.active:
		return

	if (
		stress_manager.is_seizing
		and not from_stress
	):
		return

	if (
		from_stress
		and not stress_manager.is_seizing
	):
		return

	if (
		absi(direction.x)
		+ absi(direction.y)
		!= 1
	):
		return


	var changed: bool = (
		player_action_manager.move_player(
			self,
			direction,
			from_auto
		)
	)


	if not changed:
		return


	if check_exit():
		return


	state_changed.emit()


# =========================
# 출구
# =========================

func check_exit() -> bool:

	# AI 대전은 RaceManager에서 선착순 종료를 처리한다.
	if race_manager.is_mode_enabled():
		return false


	var finished: bool = (
		result_manager.check_exit(
			self
		)
	)


	if not finished:
		return false


	stress_manager.stop_session()
	auto_solver_manager.cancel_auto_solve()


	# =====================================================
	# 연속 스테이지
	# =====================================================

	if (
		ModeRules.has_feature(
			current_game_mode,
			"stage"
		)
		and stage_mode_manager.active
		and stage_mode_manager.has_next_stage()
	):

		var cleared_stage: int = (
			stage_mode_manager.get_stage_number()
		)

		var total_stages: int = (
			stage_mode_manager.get_total_stages()
		)

		var carried_time: int = (
			timer_manager.remaining_time
		)


		if not stage_mode_manager.advance_stage(
			self
		):

			state_manager.finish_game(
				"다음 스테이지를 불러올 수 없습니다.",
				"load_error"
			)

			stage_mode_manager.stop_run()

			game_finished.emit()
			state_changed.emit()

			return true


		var success: bool = (
			session_manager.start_new_game(
				self,
				carried_time,
				false
			)
		)


		if not success:

			state_manager.finish_game(
				state_manager.message,
				"load_error"
			)

			stage_mode_manager.stop_run()

			game_finished.emit()
			state_changed.emit()

			return true


		session_maze_id = (
			maze_registry.get_current_id()
		)


		stress_manager.start_session(
			ModeRules.has_feature(
				current_game_mode,
				"stress"
			)
		)


		print(
			"연속 스테이지 클리어: ",
			cleared_stage,
			" / ",
			total_stages,
			" -> 다음 스테이지: ",
			maze_registry.get_current_id()
		)


		state_changed.emit()

		return true


	# =====================================================
	# 연속 스테이지 마지막 스테이지 완료
	# =====================================================

	if (
		ModeRules.has_feature(
			current_game_mode,
			"stage"
		)
		and stage_mode_manager.active
	):

		var result_detail: String = (
			state_manager.message
		)

		var total_stages: int = (
			stage_mode_manager.get_total_stages()
		)


		stage_mode_manager.finish_run()


		state_manager.finish_game(
			"연속 스테이지 완료!"
			+ "\n총 "
			+ str(
				total_stages
			)
			+ "개 스테이지를 모두 클리어했습니다."
			+ (
				"\n"
				+ result_detail
				if result_detail != ""
				else ""
			)
		)


	game_finished.emit()
	state_changed.emit()

	return true


# =========================
# 타이머
# =========================

func _on_time_changed() -> void:
	state_changed.emit()


func _on_time_up() -> void:

	if race_manager.is_running():

		race_manager.handle_time_up(
			self
		)

		return


	var finished: bool = (
		result_manager.handle_time_up(
			self
		)
	)


	if finished:

		stress_manager.stop_session()
		auto_solver_manager.cancel_auto_solve()


		if ModeRules.has_feature(
			current_game_mode,
			"stage"
		):

			stage_mode_manager.stop_run()


		game_finished.emit()


	state_changed.emit()


# =========================
# BFS 자동 탐색
# =========================

func start_auto_solve() -> void:

	if race_manager.is_mode_enabled():

		state_manager.set_message(
			"AI 대전 모드에서는 BFS 자동 탐색을 사용할 수 없습니다."
		)

		state_changed.emit()

		return


	if (
		stress_manager.is_seizing
		or stress_manager.paused
		or not stress_manager.active
	):
		return


	if (
		state_manager.is_finished
		or timer_manager.remaining_time <= 0
	):
		return


	used_bfs = true

	state_changed.emit()


	auto_solver_manager.start_auto_solve(
		self,
		bfs_solver
	)


# =========================
# 미로 관리
# =========================

func select_next_maze() -> void:
	maze_registry.select_next_maze()


func change_maze(
	maze_id: String
) -> void:

	if not maze_registry.select_maze(
		maze_id
	):
		return


	start_game(
		"normal"
	)


func register_maze(
	maze_id: String,
	maze_path: String
) -> void:

	maze_registry.register_maze(
		maze_id,
		maze_path
	)


# =========================
# 외부에서 사용할 정보
# =========================

func get_current_maze_id() -> String:
	return maze_registry.get_current_id()


func get_current_maze_path() -> String:
	return maze_registry.get_current_path()


func get_maze() -> Array:
	return maze_manager.maze


func get_player_position() -> Vector2i:
	return player_controller.player_position


func get_move_count() -> int:
	return player_controller.move_count


func get_step_count() -> int:
	return player_controller.step_count


func get_visited_path() -> Array[Vector2i]:
	return player_controller.visited_path


func get_remaining_time() -> int:
	return timer_manager.remaining_time


func get_has_key() -> bool:
	return key_door_manager.has_key


func get_key_count() -> int:
	return key_door_manager.key_count


func get_current_best_record() -> int:
	return best_record


func get_best_record() -> int:

	return (
		record_manager.load_best_record(
			maze_registry.get_current_id(),
			current_game_mode
		)
	)


func get_top_records() -> Array[int]:

	return (
		record_manager.load_top_records(
			maze_registry.get_current_id(),
			current_game_mode
		)
	)


func get_message() -> String:
	return state_manager.message


func get_is_finished() -> bool:
	return state_manager.is_finished


func validate_custom_maze(
	file_name: String
) -> Dictionary:

	return (
		maze_creation_manager.validate_custom_maze(
			file_name
		)
	)


func generate_maze() -> Dictionary:
	return maze_creation_manager.generate_maze()


func get_custom_maze_folder() -> String:

	return (
		maze_creation_manager.get_custom_folder_path()
	)


func get_route_analysis() -> Dictionary:

	return (
		route_analysis_manager.analyze(
			self
		)
	)


func get_route_analysis_text(
	completed: bool
) -> String:

	return (
		route_analysis_manager.build_result_text(
			self,
			completed
		)
	)


func is_stage_mode() -> bool:

	return (
		ModeRules.has_feature(
			current_game_mode,
			"stage"
		)
	)


func get_stage_number() -> int:
	return stage_mode_manager.get_stage_number()


func get_total_stages() -> int:
	return stage_mode_manager.get_total_stages()


func get_stage_id() -> String:
	return stage_mode_manager.get_current_stage_id()


func get_stage_sequence_text() -> String:
	return stage_mode_manager.get_stage_sequence_text()


# =========================
# AI 대전 정보
# =========================

func is_race_mode() -> bool:
	return race_manager.is_mode_enabled()


func is_race_running() -> bool:
	return race_manager.is_running()


func get_ai_position() -> Vector2i:
	return race_manager.get_ai_position()


func get_ai_move_count() -> int:
	return race_manager.get_ai_move_count()


func get_ai_key_count() -> int:
	return race_manager.get_ai_key_count()


func get_player_race_trail() -> Array[Vector2i]:
	return race_manager.get_player_trail()


func get_ai_trail() -> Array[Vector2i]:
	return race_manager.get_ai_trail()


func get_race_result_title() -> String:
	return race_manager.get_result_title()


# =========================
# 일시정지 / 재개
# =========================

func pause_game() -> void:
	stress_manager.pause_session()
	auto_solver_manager.cancel_auto_solve()
	timer_manager.pause_timer()


func resume_game() -> bool:

	if (
		not stress_manager.active
		or state_manager.is_finished
	):
		return false


	if session_maze_id != "":
		maze_registry.select_maze(
			session_maze_id
		)


	timer_manager.timer.paused = false

	stress_manager.resume_session()

	state_changed.emit()

	return true


func get_player_race_distance() -> int:
	return race_manager.get_player_initial_distance()


func get_ai_race_distance() -> int:
	return race_manager.get_ai_initial_distance()
