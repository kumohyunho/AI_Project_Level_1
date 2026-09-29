extends Node

var game_manager = preload(
	"res://scripts/game_manager.gd"
).new()

var maze_label: Label
var menu_container: VBoxContainer
var menu_info_label: Label

var is_in_menu := true


func _ready() -> void:
	add_child(game_manager)

	game_manager.state_changed.connect(
		update_game_display
	)

	create_game_ui()
	create_main_menu()

	print(
		"기록 파일 위치: ",
		ProjectSettings.globalize_path(
			"user://best_records.json"
		)
	)

	show_menu()


# =========================
# 게임 UI
# =========================

func create_game_ui() -> void:
	maze_label = Label.new()
	add_child(maze_label)

	maze_label.position = Vector2(70, 20)

	maze_label.add_theme_font_size_override(
		"font_size",
		26
	)

	var font := SystemFont.new()

	font.font_names = [
		"Consolas",
		"Courier New"
	]

	maze_label.add_theme_font_override(
		"font",
		font
	)

	maze_label.visible = false


# =========================
# 메인 메뉴
# =========================

func create_main_menu() -> void:
	menu_container = VBoxContainer.new()

	add_child(menu_container)

	menu_container.position = Vector2(
		420,
		170
	)

	var title := Label.new()

	title.text = "미로 탈출"

	title.add_theme_font_size_override(
		"font_size",
		36
	)

	menu_container.add_child(title)

	menu_info_label = Label.new()

	menu_container.add_child(
		menu_info_label
	)

	var start_button := Button.new()

	start_button.text = "게임 시작"

	start_button.pressed.connect(
		start_game
	)

	var continue_button := Button.new()

	continue_button.text = "이어하기"

	continue_button.pressed.connect(
		continue_game
	)

	menu_container.add_child(
		continue_button
	)



	menu_container.add_child(
		start_button
	)

	var select_button := Button.new()

	select_button.text = "미로 선택"

	select_button.pressed.connect(
		select_next_maze
	)

	menu_container.add_child(
		select_button
	)

	var record_button := Button.new()

	record_button.text = "최고 기록 확인"

	record_button.pressed.connect(
	show_top_records
	)

	menu_container.add_child(
		record_button
	)

	var exit_button := Button.new()

	exit_button.text = "게임 종료"

	exit_button.pressed.connect(
		exit_game
	)

	menu_container.add_child(
		exit_button
	)

	update_menu_info()


func show_menu() -> void:
	is_in_menu = true

	maze_label.visible = false
	menu_container.visible = true

	update_menu_info()


func update_menu_info() -> void:
	var text: String = (
		"선택된 미로: "
		+ str(game_manager.current_maze_id)
	)

	menu_info_label.text = text


func select_next_maze() -> void:
	game_manager.select_next_maze()

	update_menu_info()


func exit_game() -> void:
	get_tree().quit()


# =========================
# 게임 시작
# =========================

func start_game() -> void:
	is_in_menu = false

	menu_container.visible = false
	maze_label.visible = true

	game_manager.start_game()

	update_game_display()


# =========================
# 키 입력
# =========================

func _input(event: InputEvent) -> void:
	if is_in_menu:
		return

	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
	):
		if event.keycode == KEY_ESCAPE:
			show_menu()
			return
			
		if event.keycode == KEY_F5:
			game_manager.save_current_game()
			return
	
		if (
			game_manager.is_finished
			and event.keycode == KEY_R
		):
			start_game()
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
		game_manager.move_player(direction)


# =========================
# 게임 화면 출력
# =========================

func update_game_display() -> void:
	var result := ""

	var maze = game_manager.maze_manager.maze

	var player_position: Vector2i = (
		game_manager.get_player_position()
	)

	for y in range(maze.size()):
		for x in range(maze[y].size()):
			var position := Vector2i(x, y)

			if position == player_position:
				result += "P"

			elif (
				position in game_manager.player_controller.visited_path
				and maze[y][x] == "."):
				result += "*"

			else:
				result += maze[y][x]

		result += "\n"

	result += (
		"\n현재 미로: "
		+ game_manager.current_maze_id
	)

	result += (
		"\n이동 횟수: "
		+ str(game_manager.get_move_count())
	)
	
	result += (
	"\n남은 시간: "
	+ str(game_manager.timer_manager.remaining_time)
	+ "초"
	)

	if game_manager.best_record == -1:
		result += "\n최고 기록: 없음"

	else:
		result += (
			"\n최고 기록: "
			+ str(game_manager.best_record)
		)

	if game_manager.message != "":
		result += (
			"\n"
			+ game_manager.message
		)

	if game_manager.is_finished:
		result += "\nR : 다시 시작"
		result += "\nESC : 메인 메뉴"

	maze_label.text = result
	
	
	if game_manager.key_door_manager.has_key:
		result += "\n열쇠: 보유"
	else:
		result += "\n열쇠: 없음"
	
	if not game_manager.is_finished:
		result += "\nF5 : 게임 저장"

func show_top_records() -> void:
	var records: Array[int] = (
		game_manager.get_top_records()
	)

	var text: String = (
		game_manager.current_maze_id
		+ " TOP 3\n"
	)

	if records.is_empty():
		text += "\n기록이 없습니다."

	else:
		for i in range(records.size()):
			text += (
				"\n"
				+ str(i + 1)
				+ "위 : "
				+ str(records[i])
				+ "회"
			)

	menu_info_label.text = text
	
	
func continue_game() -> void:
	var success: bool = game_manager.continue_game()

	if not success:
		menu_info_label.text = "저장된 게임이 없습니다."
		return

	is_in_menu = false

	menu_container.visible = false
	maze_label.visible = true

	update_game_display()
