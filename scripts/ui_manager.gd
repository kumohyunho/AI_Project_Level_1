extends Node

var maze_label: Label
var controls_label: Label
var menu_container: VBoxContainer
var menu_info_label: Label

var start_button: Button
var continue_button: Button
var select_button: Button
var record_button: Button
var exit_button: Button

var custom_file_input: LineEdit
var validate_maze_button: Button
var generate_maze_button: Button
var open_custom_folder_button: Button

var status_label: Label

func setup(parent: Node) -> void:
	create_game_ui(parent)
	create_main_menu(parent)


func create_game_ui(parent: Node) -> void:
	# 조작법
	controls_label = Label.new()
	parent.add_child(controls_label)

	controls_label.position = Vector2(30, 40)
	controls_label.add_theme_font_size_override(
		"font_size",
		22
	)

	controls_label.text = (
		"[ 조작 방법 ]\n\n"
		+ "W : 위 이동\n"
		+ "A : 왼쪽 이동\n"
		+ "S : 아래 이동\n"
		+ "D : 오른쪽 이동\n\n"
		+ "F5 : 게임 저장\n"
		+ "B : BFS 자동 탐색\n"
		+ "ESC : 메인 메뉴"
	)

	controls_label.visible = false


	# 미로 출력
	maze_label = Label.new()
	parent.add_child(maze_label)

	maze_label.position = Vector2(300, 20)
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

# =========================
# 게임 상태 정보
# =========================

	status_label = Label.new()
	parent.add_child(status_label)

	status_label.position = Vector2(650, 40)

	status_label.add_theme_font_size_override(
		"font_size",
		22
	)

	status_label.visible = false


func create_main_menu(parent: Node) -> void:
	menu_container = VBoxContainer.new()
	parent.add_child(menu_container)

	menu_container.position = Vector2(420, 170)

	var title := Label.new()

	title.text = "미로 탈출"
	title.add_theme_font_size_override(
		"font_size",
		36
	)

	menu_container.add_child(title)


	menu_info_label = Label.new()
	menu_container.add_child(menu_info_label)


	start_button = Button.new()
	start_button.text = "게임 시작"
	menu_container.add_child(start_button)


	continue_button = Button.new()
	continue_button.text = "이어하기"
	menu_container.add_child(continue_button)


	select_button = Button.new()
	select_button.text = "미로 선택"
	menu_container.add_child(select_button)


	record_button = Button.new()
	record_button.text = "최고 기록 확인"
	menu_container.add_child(record_button)

	custom_file_input = LineEdit.new()
	custom_file_input.placeholder_text = "예: custom_01.txt"

	menu_container.add_child(
		custom_file_input
	)


	validate_maze_button = Button.new()
	validate_maze_button.text = "사용자 미로 검사"

	menu_container.add_child(
		validate_maze_button
	)

	open_custom_folder_button = Button.new()
	open_custom_folder_button.text = "사용자 미로 폴더 열기"

	menu_container.add_child(
	open_custom_folder_button
)

	generate_maze_button = Button.new()
	generate_maze_button.text = "AI 미로 생성"

	menu_container.add_child(
		generate_maze_button
	)

	exit_button = Button.new()
	exit_button.text = "게임 종료"
	menu_container.add_child(exit_button)


func show_menu() -> void:
	menu_container.visible = true

	maze_label.visible = false
	controls_label.visible = false

	status_label.visible = false

func show_game() -> void:
	menu_container.visible = false

	maze_label.visible = true
	controls_label.visible = true

	status_label.visible = true

func set_menu_info(text: String) -> void:
	menu_info_label.text = text


func set_game_text(text: String) -> void:
	maze_label.text = text

func set_status_text(text: String) -> void:
	status_label.text = text

func set_generation_busy(busy: bool) -> void:
	for button in [
		start_button, continue_button, select_button, record_button,
		validate_maze_button, generate_maze_button, open_custom_folder_button
	]:
		button.disabled = busy
	custom_file_input.editable = not busy
	generate_maze_button.text = "AI 생성 중..." if busy else "AI 미로 생성"
