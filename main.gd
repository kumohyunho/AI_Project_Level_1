extends Node

var maze_manager := preload("res://scripts/maze_manager.gd").new()
var record_manager := preload("res://scripts/record_manager.gd").new()

var maze_label: Label
var menu_container: VBoxContainer
var menu_info_label: Label

var player_position := Vector2i.ZERO
var move_count := 0

var game_finished := false
var is_in_menu := true
var message := ""

var best_record := -1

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


func _ready() -> void:
	add_child(maze_manager)
	add_child(record_manager)

	print(
		"기록 파일 위치: ",
		ProjectSettings.globalize_path("user://best_records.json")
	)

	create_game_ui()
	create_main_menu()

	show_menu()


# =========================
# UI 생성
# =========================

func create_game_ui() -> void:
	maze_label = Label.new()
	add_child(maze_label)

	maze_label.position = Vector2(70, 20)
	maze_label.add_theme_font_size_override("font_size", 26)

	var font := SystemFont.new()
	font.font_names = ["Consolas", "Courier New"]

	maze_label.add_theme_font_override("font", font)
	maze_label.visible = false


func create_main_menu() -> void:
	menu_container = VBoxContainer.new()
	add_child(menu_container)

	menu_container.position = Vector2(420, 170)

	var title := Label.new()
	title.text = "미로 탈출"
	title.add_theme_font_size_override("font_size", 36)
	menu_container.add_child(title)

	menu_info_label = Label.new()
	menu_container.add_child(menu_info_label)

	var start_button := Button.new()
	start_button.text = "게임 시작"
	start_button.pressed.connect(start_game)
	menu_container.add_child(start_button)

	var select_button := Button.new()
	select_button.text = "미로 선택"
	select_button.pressed.connect(select_next_maze)
	menu_container.add_child(select_button)

	var record_button := Button.new()
	record_button.text = "최고 기록 확인"
	record_button.pressed.connect(show_best_record)
	menu_container.add_child(record_button)

	var exit_button := Button.new()
	exit_button.text = "게임 종료"
	exit_button.pressed.connect(exit_game)
	menu_container.add_child(exit_button)

	update_menu_info()


# =========================
# 메뉴
# =========================

func show_menu() -> void:
	is_in_menu = true

	maze_label.visible = false
	menu_container.visible = true

	update_menu_info()


func update_menu_info() -> void:
	best_record = record_manager.load_best_record(current_maze_id)

	var text := "선택된 미로: " + current_maze_id

	if best_record == -1:
		text += "\n최고 기록: 없음"
	else:
		text += "\n최고 기록: " + str(best_record)

	menu_info_label.text = text


func select_next_maze() -> void:
	var index: int = maze_order.find(current_maze_id)

	index += 1

	if index >= maze_order.size():
		index = 0

	current_maze_id = maze_order[index]
	current_maze_path = maze_paths[current_maze_id]

	update_menu_info()


func show_best_record() -> void:
	best_record = record_manager.load_best_record(current_maze_id)

	if best_record == -1:
		menu_info_label.text = (
			"선택된 미로: "
			+ current_maze_id
			+ "\n최고 기록: 없음"
		)
	else:
		menu_info_label.text = (
			"선택된 미로: "
			+ current_maze_id
			+ "\n최고 기록: "
			+ str(best_record)
		)


func exit_game() -> void:
	get_tree().quit()


# =========================
# 게임 시작
# =========================

func start_game() -> void:
	is_in_menu = false
	game_finished = false

	move_count = 0
	message = ""

	current_maze_path = maze_paths[current_maze_id]

	maze_manager.load_maze(current_maze_path)
	var bfs_path: Array[Vector2i] = maze_manager.find_path_bfs()

	print("BFS 경로: ", bfs_path)
	print("BFS 최소 이동 횟수: ", bfs_path.size() - 1)
	
	player_position = maze_manager.start_position

	best_record = record_manager.load_best_record(current_maze_id)

	menu_container.visible = false
	maze_label.visible = true

	update_maze_display()


# =========================
# 입력
# =========================

func _input(event: InputEvent) -> void:
	if is_in_menu:
		return

	if event is InputEventKey and event.pressed and not event.echo:

		# ESC → 메뉴
		if event.keycode == KEY_ESCAPE:
			show_menu()
			return

		# 게임 클리어 후 R → 다시 시작
		if game_finished and event.keycode == KEY_R:
			start_game()
			return

		# 테스트용 미로 변경
		if event.keycode == KEY_1:
			change_maze("maze_01")
			return

		elif event.keycode == KEY_2:
			change_maze("maze_02")
			return

		elif event.keycode == KEY_3:
			change_maze("maze_03")
			return

	if game_finished:
		return

	var direction := Vector2i.ZERO

	if event.is_action_pressed("move_up"):
		direction = Vector2i.UP

	elif event.is_action_pressed("move_down"):
		direction = Vector2i.DOWN

	elif event.is_action_pressed("move_left"):
		direction = Vector2i.LEFT

	elif event.is_action_pressed("move_right"):
		direction = Vector2i.RIGHT

	if direction != Vector2i.ZERO:
		move_player(direction)


# =========================
# 플레이어 이동
# =========================

func move_player(direction: Vector2i) -> void:
	var next_position := player_position + direction

	if maze_manager.is_walkable(next_position):
		player_position = next_position
		move_count += 1

		if player_position == maze_manager.exit_position:
			game_finished = true

			var is_new_record: bool = record_manager.save_best_record(
				current_maze_id,
				move_count
			)

			if is_new_record:
				best_record = move_count
				message = (
					"출구에 도착했습니다!"
					+ "\n새로운 최고 기록입니다!"
				)
			else:
				best_record = record_manager.load_best_record(
					current_maze_id
				)

				message = "출구에 도착했습니다!"

	update_maze_display()


# =========================
# 미로 변경
# =========================

func change_maze(maze_id: String) -> void:
	if not maze_paths.has(maze_id):
		return

	current_maze_id = maze_id
	current_maze_path = maze_paths[maze_id]

	start_game()


# =========================
# 화면 출력
# =========================

func update_maze_display() -> void:
	var result := ""

	for y in range(maze_manager.maze.size()):
		for x in range(maze_manager.maze[y].size()):

			var position := Vector2i(x, y)

			if position == player_position:
				result += "P"
			else:
				result += maze_manager.maze[y][x]

		result += "\n"

	result += "\n현재 미로: " + current_maze_id
	result += "\n이동 횟수: " + str(move_count)

	if best_record == -1:
		result += "\n최고 기록: 없음"
	else:
		result += "\n최고 기록: " + str(best_record)

	if message != "":
		result += "\n" + message

	if game_finished:
		result += "\nR : 다시 시작"
		result += "\nESC : 메인 메뉴"

	maze_label.text = result
