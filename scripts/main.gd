extends Node


var game_manager = preload(
	"res://scripts/game_manager.gd"
).new()

var ui_manager = preload(
	"res://scripts/ui_manager.gd"
).new()

var game_display = preload(
	"res://scripts/game_display.gd"
).new()

var menu_manager = preload(
	"res://scripts/menu_manager.gd"
).new()


var is_in_menu: bool = true

var _generation_in_progress: bool = false



func _ready() -> void:

	add_child(
		game_manager
	)

	add_child(
		ui_manager
	)

	add_child(
		game_display
	)

	add_child(
		menu_manager
	)


	# =====================================================
	# UI
	# =====================================================

	ui_manager.setup(
		self
	)


	# =====================================================
	# 게임 상태
	# =====================================================

	game_manager.state_changed.connect(
		update_game_display
	)


	# =====================================================
	# 게임 종료
	# =====================================================

	game_manager.game_finished.connect(
		_on_game_finished
	)


	# =====================================================
	# 메뉴 버튼
	# =====================================================

	ui_manager.start_button.pressed.connect(
		start_game
	)

	ui_manager.continue_button.pressed.connect(
		continue_game
	)

	ui_manager.select_button.pressed.connect(
		select_next_maze
	)

	ui_manager.record_button.pressed.connect(
		show_top_records
	)

	ui_manager.exit_button.pressed.connect(
		exit_game
	)

	ui_manager.validate_maze_button.pressed.connect(
		validate_custom_maze
	)

	ui_manager.generate_maze_button.pressed.connect(
		generate_maze
	)

	ui_manager.open_custom_folder_button.pressed.connect(
		open_custom_maze_folder
	)


	# =====================================================
	# 결과 팝업
	# =====================================================

	ui_manager.retry_button.pressed.connect(
		_on_retry_pressed
	)

	ui_manager.result_menu_button.pressed.connect(
		_on_result_menu_pressed
	)


	# =====================================================
	# 알고리즘 비교 팝업
	# =====================================================

	print(
		"기록 파일 위치: ",
		ProjectSettings.globalize_path(
			"user://best_records.json"
		)
	)


	print(
		"사용자 미로 폴더: ",
		game_manager.get_custom_maze_folder()
	)


	show_menu()


# =========================================================
# 메뉴
# =========================================================

func show_menu() -> void:

	is_in_menu = true

	game_manager.pause_game()


	ui_manager.show_menu()


	update_menu_info()


func update_menu_info() -> void:

	var text: String = (
		menu_manager.build_menu_info(
			game_manager
		)
	)


	ui_manager.set_menu_info(
		text
	)


func select_next_maze() -> void:

	game_manager.select_next_maze()


	update_menu_info()


func show_top_records() -> void:

	var text: String = (
		menu_manager.build_top_records(
			game_manager
		)
	)


	ui_manager.set_menu_info(
		text
	)


func exit_game() -> void:

	get_tree().quit()


# =========================================================
# 게임 시작
# =========================================================

func start_game() -> void:

	is_in_menu = false


	ui_manager.show_game()


	game_manager.start_game()


	update_game_display()


# =========================================================
# 이어하기
# =========================================================

func continue_game() -> void:

	var success: bool = (
		game_manager.continue_game()
	)


	if not success:

		ui_manager.set_menu_info(
			"저장된 게임이 없습니다."
		)

		return


	is_in_menu = false


	ui_manager.show_game()


	update_game_display()


func save_game() -> void:

	game_manager.save_current_game()


# =========================================================
# 입력
# =========================================================

func _input(
	event: InputEvent
) -> void:

	if is_in_menu:

		return


	# =====================================================
	# 알고리즘 비교 팝업이 떠 있을 때
	# 모든 게임 입력 차단
	# =====================================================


	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
	):

		# ===============================================
		# 메뉴
		# ===============================================

		if event.keycode == KEY_ESCAPE:

			show_menu()

			return


		# ===============================================
		# 저장
		# ===============================================

		if event.keycode == KEY_F5:

			save_game()

			return


		# ===============================================
		# BFS 자동 풀이
		# ===============================================

		if event.keycode == KEY_B:

			game_manager.start_auto_solve()

			return


		# ===============================================
		# 재시작
		# ===============================================

		if (
			game_manager.get_is_finished()
			and event.keycode == KEY_R
		):

			start_game()

			return


	# =====================================================
	# 이동
	# =====================================================

	var direction: Vector2i = (
		Vector2i.ZERO
	)


	if event.is_action_pressed(
		"move_up"
	):

		direction = (
			Vector2i.UP
		)


	elif event.is_action_pressed(
		"move_down"
	):

		direction = (
			Vector2i.DOWN
		)


	elif event.is_action_pressed(
		"move_left"
	):

		direction = (
			Vector2i.LEFT
		)


	elif event.is_action_pressed(
		"move_right"
	):

		direction = (
			Vector2i.RIGHT
		)


	if direction != Vector2i.ZERO:

		game_manager.move_player(
			direction
		)


# =========================================================
# 화면 갱신
# =========================================================

func update_game_display() -> void:

	var maze: Array = (
		game_manager.get_maze()
	)


	var player_position: Vector2i = (
		game_manager.get_player_position()
	)


	var visited_positions: Array[Vector2i] = (
		game_manager.get_visited_path()
	)


	ui_manager.render_maze(
		maze,
		player_position,
		visited_positions
	)


	var status_text: String = (
		game_display.build_status_text(
			game_manager
		)
	)


	ui_manager.set_status_text(
		status_text
	)


# =========================================================
# 사용자 미로 검사
# =========================================================

func validate_custom_maze() -> void:

	var file_name: String = (
		ui_manager.custom_file_input.text.strip_edges()
	)


	var result: Dictionary = (
		game_manager.validate_custom_maze(
			file_name
		)
	)


	var text: String = ""


	if result.get(
		"valid",
		false
	):

		text = (
			"미로 검사 성공!"
			+ "\n등록된 미로: "
			+ str(
				result["maze_id"]
			)
		)


	else:

		text = (
			"미로 검사 실패"
		)


		for error in result.get(
			"errors",
			[]
		):

			text += (
				"\n- "
				+ str(error)
			)


	ui_manager.set_menu_info(
		text
	)


# =========================================================
# 미로 생성
# =========================================================

func generate_maze() -> void:

	if _generation_in_progress:

		return


	_generation_in_progress = true


	ui_manager.set_generation_busy(
		true
	)


	ui_manager.set_menu_info(
		"미로를 생성하고 있습니다."
	)


	var result: Dictionary = (
		game_manager.generate_maze()
	)


	_generation_in_progress = false


	ui_manager.set_generation_busy(
		false
	)

	if result.get(
		"success",
		false
	):

		ui_manager.set_menu_info(
			"선택된 미로 : "
			+ str(
			result["maze_id"]
			)
		)


	else:

		var message: String = (
			"미로 생성 실패"
		)


		for error in result.get(
			"errors",
			[]
		):

			message += (
				"\n- "
				+ str(error)
			)


		ui_manager.set_menu_info(
			message
		)


# =========================================================
# 사용자 미로 폴더 열기
# =========================================================

func open_custom_maze_folder() -> void:

	var folder_path: String = (
		game_manager.get_custom_maze_folder()
	)


	var folder_uri: String = (
		"file:///"
		+ folder_path.replace(
			"\\",
			"/"
		)
	)


	var error: Error = (
		OS.shell_open(
			folder_uri
		)
	)


	if error != OK:

		ui_manager.set_menu_info(
			"사용자 미로 폴더를 열 수 없습니다."
		)


# =========================================================
# 게임 종료
# =========================================================

func _on_game_finished() -> void:

	var title: String = ""


	var completed: bool = (
		game_manager.get_remaining_time()
		> 0
	)


	var message: String = (
		game_manager.get_message()
	)


	if completed:

		title = (
			"미로 탈출 성공!"
		)

	else:

		title = (
			"시간 초과"
		)


	# =====================================================
	# 기존 1번 기능
	# 경로 분석
	# =====================================================

	var analysis_text: String = (
		game_manager.get_route_analysis_text(
			completed
		)
	)


	if analysis_text != "":

		message += (
			"\n\n"
			+ analysis_text
		)


	ui_manager.show_result_popup(
		title,
		message
	)


# =========================================================
# 결과창
# =========================================================

func _on_retry_pressed() -> void:

	ui_manager.hide_result_popup()

	start_game()


func _on_result_menu_pressed() -> void:

	ui_manager.hide_result_popup()


	show_menu()
