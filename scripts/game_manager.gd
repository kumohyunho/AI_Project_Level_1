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

	player_controller.setup(maze_manager)


# =========================
# 게임 시작
# =========================

func start_game() -> void:
	is_finished = false
	message = ""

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
		return

	check_exit()

	state_changed.emit()


func check_exit() -> void:
	if (
		player_controller.player_position
		!= maze_manager.exit_position
	):
		return

	is_finished = true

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
