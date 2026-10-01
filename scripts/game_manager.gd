extends Node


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

# =========================
# 현재 게임 데이터
# =========================

var best_record: int = -1
var stress_manager = preload("res://scripts/stress_manager.gd").new()
var session_maze_id: String = ""
var current_game_mode: String = "normal"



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
	add_child(stress_manager)
	stress_manager.setup(self)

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

func start_game(mode: String = "normal") -> bool:
	current_game_mode = mode if mode in ["normal", "fog", "stress"] else "normal"
	auto_solver_manager.cancel_auto_solve()
	timer_manager.stop_timer()

	stress_manager.stop_session()
	var success: bool = session_manager.start_new_game(self)
	if success:
		session_maze_id = maze_registry.get_current_id()
		stress_manager.start_session(current_game_mode == "stress")
	state_changed.emit()
	return success


# =========================
# 이어하기
# =========================

func continue_game() -> bool:
	auto_solver_manager.cancel_auto_solve()
	timer_manager.stop_timer()

	stress_manager.stop_session()
	var success: bool = session_manager.continue_game(self)

	if success:
		session_maze_id = maze_registry.get_current_id()
		state_changed.emit()

	return success


# =========================
# 저장
# =========================

func save_current_game() -> bool:
	var success: bool = session_manager.save_current_game(self)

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

	if stress_manager.paused or not stress_manager.active:
		return
	if stress_manager.is_seizing and not from_stress:
		return
	if from_stress and not stress_manager.is_seizing:
		return
	if absi(direction.x) + absi(direction.y) != 1:
		return
	var changed: bool = player_action_manager.move_player(
		self,
		direction,
		from_auto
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
	var finished: bool = (
		result_manager.check_exit(
			self
		)
	)

	if finished:
		stress_manager.stop_session()
		auto_solver_manager.cancel_auto_solve()
		game_finished.emit()
		state_changed.emit()

	return finished


# =========================
# 타이머
# =========================

func _on_time_changed() -> void:
	state_changed.emit()


func _on_time_up() -> void:
	var finished: bool = (
		result_manager.handle_time_up(
			self
		)
	)

	if finished:
		stress_manager.stop_session()
		auto_solver_manager.cancel_auto_solve()
		game_finished.emit()

	state_changed.emit()


# =========================
# BFS 자동 탐색
# =========================

func start_auto_solve() -> void:
	if stress_manager.is_seizing or stress_manager.paused or not stress_manager.active:
		return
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

	start_game()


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

	return (
		key_door_manager.key_count
	)

func get_current_best_record() -> int:
	return best_record


func get_best_record() -> int:
	return record_manager.load_best_record(
		maze_registry.get_current_id()
	)


func get_top_records() -> Array[int]:
	return record_manager.load_top_records(
		maze_registry.get_current_id()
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
	return route_analysis_manager.analyze(
		self
	)


func get_route_analysis_text(
	completed: bool
) -> String:

	return route_analysis_manager.build_result_text(
		self,
		completed
	)


func pause_game() -> void:
	stress_manager.pause_session()
	auto_solver_manager.cancel_auto_solve()
	timer_manager.pause_timer()


func resume_game() -> bool:
	if not stress_manager.active or state_manager.is_finished:
		return false
	if session_maze_id != "":
		maze_registry.select_maze(session_maze_id)
	timer_manager.timer.paused = false
	stress_manager.resume_session()
	state_changed.emit()
	return true
