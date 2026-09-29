extends Node

signal state_changed
signal game_finished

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

var current_maze_id := "maze_01"
var current_maze_path := "res://maps/maze_01.txt"

var maze_paths: Dictionary = {
	"maze_01": "res://maps/maze_01.txt",
	"maze_02": "res://maps/maze_02.txt",
	"maze_03": "res://maps/maze_03.txt"
}

var maze_order: Array[String] = [
	"maze_01",
	"maze_02",
	"maze_03"
]


var best_record := -1
var message := ""
var is_finished := false

var bfs_path: Array[Vector2i] = []


func _ready() -> void:
	add_child(maze_manager)
	add_child(player_controller)
	add_child(record_manager)
	add_child(bfs_solver)
	add_child(key_door_manager)
	add_child(trap_manager)
	add_child(timer_manager)
	add_child(save_manager)
	
	player_controller.setup(
	maze_manager,
	key_door_manager
)

	timer_manager.time_changed.connect(_on_time_changed)
	timer_manager.time_up.connect(_on_time_up)

# =========================
# 게임 시작
# =========================

func start_game() -> void:
	is_finished = false
	message = ""

	key_door_manager.reset()
	timer_manager.start_timer(60)
	
	current_maze_path = maze_paths[current_maze_id]

	var success: bool = maze_manager.load_maze(
		current_maze_path
	)

	if not success:
		message = "미로를 불러올 수 없습니다."
		state_changed.emit()
		return

	player_controller.reset(
		maze_manager.start_position
	)

	best_record = record_manager.load_best_record(
		current_maze_id
	)

	# BFS 경로 계산
	bfs_path = bfs_solver.find_path(maze_manager)

	print("BFS 경로: ", bfs_path)

	if not bfs_path.is_empty():
		print(
			"BFS 최소 이동 횟수: ",
			bfs_path.size() - 1
		)

	state_changed.emit()


# =========================
# 플레이어 이동
# =========================

func move_player(direction: Vector2i) -> void:
	if is_finished:
		return

	var moved: bool = player_controller.try_move(
		direction
	)

	if not moved:
		var next_position: Vector2i = (
			player_controller.player_position
			+ direction
		)

		if maze_manager.get_cell(next_position) == "D":
			message = "문이 잠겨 있습니다. 열쇠가 필요합니다."
			state_changed.emit()

		return

	var current_cell: String = maze_manager.get_cell(
		player_controller.player_position
	)

	# 열쇠 / 문 처리
	var event_message: String = (
		key_door_manager.process_cell(current_cell)
	)

	if event_message != "":
		message = event_message

	# 열쇠 획득 후 맵에서 제거
	if current_cell == "K":
		maze_manager.set_cell(
			player_controller.player_position,
			"."
		)

	# 이동 횟수 패널티 함정
	if trap_manager.is_penalty_trap(current_cell):
		message = trap_manager.apply_penalty_trap(
			player_controller
		)

	# 시작 위치 복귀 함정
	elif trap_manager.is_reset_trap(current_cell):
		message = trap_manager.apply_reset_trap(
			player_controller,
			maze_manager.start_position
		)

	check_exit()

	state_changed.emit()


func check_exit() -> void:
	if (
		player_controller.player_position
		!= maze_manager.exit_position
	):
		return

	is_finished = true
	timer_manager.stop_timer()
	
	var is_new_record: bool = (
		record_manager.save_best_record(
			current_maze_id,
			player_controller.move_count
		)
	)

	if is_new_record:
		best_record = player_controller.move_count

		message = (
			"출구에 도착했습니다!"
			+ "\n새로운 최고 기록입니다!"
		)

	else:
		best_record = record_manager.load_best_record(
			current_maze_id
		)

		message = "출구에 도착했습니다!"

	game_finished.emit()


# =========================
# 미로 선택
# =========================

func select_next_maze() -> void:
	var index: int = maze_order.find(
		current_maze_id
	)

	index += 1

	if index >= maze_order.size():
		index = 0

	current_maze_id = maze_order[index]
	current_maze_path = maze_paths[current_maze_id]


func change_maze(maze_id: String) -> void:
	if not maze_paths.has(maze_id):
		return

	current_maze_id = maze_id
	current_maze_path = maze_paths[maze_id]

	start_game()


# 향후 GUI 미로 / 자동 생성 미로 등록용
func register_maze(
	maze_id: String,
	maze_path: String
) -> void:

	maze_paths[maze_id] = maze_path

	if not maze_order.has(maze_id):
		maze_order.append(maze_id)


# =========================
# 정보 가져오기
# =========================

func get_best_record() -> int:
	return record_manager.load_best_record(
		current_maze_id
	)


func get_player_position() -> Vector2i:
	return player_controller.player_position


func get_move_count() -> int:
	return player_controller.move_count


func get_top_records() -> Array[int]:
	return record_manager.load_top_records(
		current_maze_id
	)


func _on_time_changed() -> void:
	state_changed.emit()


func _on_time_up() -> void:
	if is_finished:
		return

	is_finished = true
	message = "시간 초과! 게임에 실패했습니다."

	state_changed.emit()


func save_current_game() -> void:
	var success: bool = save_manager.save_game(self)

	if success:
		message = "게임을 저장했습니다."
	else:
		message = "게임 저장에 실패했습니다."

	state_changed.emit()
	
	
func continue_game() -> bool:
	var data: Dictionary = save_manager.load_game()

	if data.is_empty():
		return false

	current_maze_id = str(data["maze_id"])

	if not maze_paths.has(current_maze_id):
		return false

	current_maze_path = maze_paths[current_maze_id]

	if not maze_manager.load_maze(current_maze_path):
		return false

	is_finished = false
	message = "저장된 게임을 불러왔습니다."

	player_controller.player_position = Vector2i(
		int(data["player_x"]),
		int(data["player_y"])
	)

	player_controller.move_count = int(
		data["move_count"]
	)

	key_door_manager.has_key = bool(
		data["has_key"]
	)

	player_controller.visited_path.clear()

	for value in data["visited_path"]:
		player_controller.visited_path.append(
			Vector2i(
				int(value["x"]),
				int(value["y"])
			)
		)

	# 열쇠를 이미 먹은 상태라면 맵의 K 제거
	if key_door_manager.has_key:
		for y in range(maze_manager.maze.size()):
			for x in range(maze_manager.maze[y].size()):
				if maze_manager.maze[y][x] == "K":
					maze_manager.maze[y][x] = "."

	best_record = record_manager.load_best_record(
		current_maze_id
	)

	timer_manager.start_timer(
		int(data["remaining_time"])
	)

	state_changed.emit()

	return true
