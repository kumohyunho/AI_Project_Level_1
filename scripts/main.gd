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

var race_ui_manager = preload(
	"res://scripts/race_ui_manager.gd"
).new()


var is_in_menu: bool = true
var _generation_in_progress: bool = false
var _race_setup_in_progress: bool = false
var _race_button_states: Dictionary = {}
var _race_input_was_editable: bool = true

var records_popup: PopupPanel
var maze_selection_popup: PopupPanel


func _ready() -> void:
	# 창 닫기도 exit_game()에서 처리
	get_tree().auto_accept_quit = false

	get_window().close_requested.connect(
		exit_game
	)


	add_child(game_manager)
	add_child(ui_manager)
	add_child(game_display)
	add_child(menu_manager)
	add_child(race_ui_manager)


	# =====================================================
	# UI 생성
	# =====================================================

	ui_manager.setup(
		self
	)


	race_ui_manager.setup(
		ui_manager
	)


	race_ui_manager.race_start_requested.connect(
		start_race_game
	)


	ui_manager.resume_button.pressed.connect(
		resume_game
	)


	# =====================================================
	# 게임 상태 변경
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
		show_maze_selection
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
	# 결과 팝업 버튼
	# =====================================================

	ui_manager.retry_button.pressed.connect(
		_on_retry_pressed
	)

	ui_manager.result_menu_button.pressed.connect(
		_on_result_menu_pressed
	)


	# =====================================================
	# 디버그 정보
	# =====================================================

	print(
		"기록 파일 위치: ",
		ProjectSettings.globalize_path(
			game_manager.record_manager.SAVE_PATH
		)
	)

	print(
		"사용자 미로 폴더: ",
		game_manager.get_custom_maze_folder()
	)


	# =====================================================
	# 초기 메뉴
	# =====================================================

	show_menu()


# =========================
# 메인 메뉴
# =========================

func show_menu() -> void:

	if _race_setup_in_progress:
		return

	ui_manager.resume_button.disabled = (
		not game_manager.stress_manager.active
	)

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

	if _race_setup_in_progress:
		return

	game_manager.select_next_maze()

	update_menu_info()


func show_top_records() -> void:

	update_menu_info()


	# 열 때마다 최신 기록으로 팝업을 구성한다.
	if is_instance_valid(
		records_popup
	):

		records_popup.queue_free()


	records_popup = PopupPanel.new()
	records_popup.exclusive = true

	add_child(
		records_popup
	)


	records_popup.add_theme_stylebox_override(
		"panel",
		_record_panel_style(
			Color("#191e2b"),
			Color("#465675"),
			24
		)
	)


	var box := VBoxContainer.new()

	box.add_theme_constant_override(
		"separation",
		14
	)

	records_popup.add_child(
		box
	)


	var heading := Label.new()

	heading.text = "최고 기록"

	heading.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	heading.add_theme_font_size_override(
		"font_size",
		28
	)

	heading.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	box.add_child(
		heading
	)


	var subtitle := Label.new()

	subtitle.text = (
		game_manager.get_current_maze_id()
		+ "  ·  TOP 3"
	)

	subtitle.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	subtitle.add_theme_font_size_override(
		"font_size",
		16
	)

	subtitle.add_theme_color_override(
		"font_color",
		Color("#91baff")
	)

	box.add_child(
		subtitle
	)


	var hint := Label.new()

	hint.text = (
		"이동 횟수 기준 · BFS / AI 대전 기록 제외"
	)

	hint.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	hint.add_theme_font_size_override(
		"font_size",
		13
	)

	hint.add_theme_color_override(
		"font_color",
		Color("#a5adbf")
	)

	box.add_child(
		hint
	)


	var mode_ids: Array[String] = [
		"normal",
		"fog",
		"stress",
		"fog+stress"
	]


	var mode_selector := OptionButton.new()

	mode_selector.add_item(
		"일반 모드"
	)

	mode_selector.add_item(
		"시야 제한 모드"
	)

	mode_selector.add_item(
		"스트레스 모드"
	)

	mode_selector.add_item(
		"시야 제한 + 스트레스"
	)

	mode_selector.custom_minimum_size.y = 40

	mode_selector.select(
		maxi(
			0,
			mode_ids.find(
				ui_manager.selected_game_mode
			)
		)
	)

	box.add_child(
		mode_selector
	)


	var maze_id: String = (
		game_manager.get_current_maze_id()
	)


	var records: Array[int] = (
		game_manager.record_manager.load_top_records(
			maze_id,
			mode_ids[
				mode_selector.selected
			]
		)
	)


	var score_labels: Array[Label] = []


	var rank_colors: Array[Color] = [
		Color("#f4cc72"),
		Color("#c2cee2"),
		Color("#d5a17d")
	]


	for i in range(
		3
	):

		var accent: Color = (
			rank_colors[i]
		)


		var card := PanelContainer.new()

		card.custom_minimum_size = Vector2(
			0,
			62
		)


		card.add_theme_stylebox_override(
			"panel",
			_record_panel_style(
				Color("#302b22")
				if i == 0
				else Color("#232b3b"),
				accent.darkened(
					0.45
				),
				14
			)
		)

		box.add_child(
			card
		)


		var row := HBoxContainer.new()

		row.add_theme_constant_override(
			"separation",
			20
		)

		card.add_child(
			row
		)


		var rank_label := Label.new()

		rank_label.text = (
			str(
				i + 1
			)
			+ "위"
		)

		rank_label.custom_minimum_size.x = 54

		rank_label.add_theme_font_size_override(
			"font_size",
			22
		)

		rank_label.add_theme_color_override(
			"font_color",
			accent
		)

		row.add_child(
			rank_label
		)


		var score_label := Label.new()

		score_label.size_flags_horizontal = (
			Control.SIZE_EXPAND_FILL
		)

		score_label.horizontal_alignment = (
			HORIZONTAL_ALIGNMENT_RIGHT
		)

		score_label.add_theme_font_size_override(
			"font_size",
			22
		)


		if i < records.size():

			score_label.text = (
				str(
					records[i]
				)
				+ " 회"
			)

			score_label.add_theme_color_override(
				"font_color",
				Color.WHITE
			)

		else:

			score_label.text = "기록 없음"

			score_label.add_theme_color_override(
				"font_color",
				Color("#818ca2")
			)


		row.add_child(
			score_label
		)

		score_labels.append(
			score_label
		)


	mode_selector.item_selected.connect(
		func(index: int) -> void:

			var scores: Array[int] = (
				game_manager.record_manager.load_top_records(
					maze_id,
					mode_ids[index]
				)
			)


			for i in range(
				score_labels.size()
			):

				score_labels[i].text = (
					str(
						scores[i]
					)
					+ " 회"
					if i < scores.size()
					else "기록 없음"
				)


				score_labels[i].add_theme_color_override(
					"font_color",
					Color.WHITE
						if i < scores.size()
						else Color("#818ca2")
				)
	)


	var close_button := Button.new()

	close_button.text = "닫기"
	close_button.custom_minimum_size.y = 46

	close_button.add_theme_font_size_override(
		"font_size",
		17
	)

	close_button.add_theme_color_override(
		"font_color",
		Color.WHITE
	)


	close_button.add_theme_stylebox_override(
		"normal",
		_record_panel_style(
			Color("#2c5795"),
			Color("#5287d0"),
			10
		)
	)

	close_button.add_theme_stylebox_override(
		"hover",
		_record_panel_style(
			Color("#386db5"),
			Color("#83b4ff"),
			10
		)
	)

	close_button.add_theme_stylebox_override(
		"pressed",
		_record_panel_style(
			Color("#234777"),
			Color("#5287d0"),
			10
		)
	)

	close_button.add_theme_stylebox_override(
		"focus",
		_record_panel_style(
			Color.TRANSPARENT,
			Color("#a9ceff"),
			10
		)
	)


	close_button.pressed.connect(
		records_popup.hide
	)

	box.add_child(
		close_button
	)


	records_popup.popup_centered(
		Vector2i(
			460,
			490
		)
	)


	close_button.grab_focus()


func exit_game() -> void:

	game_manager.pause_game()

	get_tree().quit()


# =========================
# 일반 게임 시작
# =========================

func start_game() -> void:

	if _race_setup_in_progress:
		return

	if not game_manager.start_game(
		ui_manager.selected_game_mode
	):

		ui_manager.set_menu_info(
			game_manager.get_message()
		)

		return


	is_in_menu = false

	ui_manager.show_game()

	update_game_display()


# =========================
# AI 대전 시작
# =========================

func start_race_game() -> void:
	if _race_setup_in_progress or _generation_in_progress:
		return
	_set_race_setup_busy(true)
	ui_manager.set_menu_info("AI 대전을 준비하고 있습니다.")
	# 결과 화면의 재시작에서도 준비 안내를 볼 수 있도록 메뉴를 표시한다.
	ui_manager.show_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	var success: bool = await game_manager.start_race_game()
	_set_race_setup_busy(false)
	if not success:
		is_in_menu = true
		ui_manager.set_menu_info(game_manager.get_message())
		return
	ui_manager.set_selected_game_mode("normal")
	is_in_menu = false
	ui_manager.show_game()
	update_game_display()


func _set_race_setup_busy(busy: bool) -> void:
	_race_setup_in_progress = busy
	if busy:
		_race_button_states.clear()
		for node in find_children("*", "BaseButton", true, false):
			var button := node as BaseButton
			_race_button_states[button] = button.disabled
			button.disabled = true
		_race_input_was_editable = ui_manager.custom_file_input.editable
		ui_manager.custom_file_input.editable = false
	else:
		for button in _race_button_states:
			if is_instance_valid(button):
				button.disabled = bool(_race_button_states[button])
		_race_button_states.clear()
		ui_manager.custom_file_input.editable = _race_input_was_editable


# =========================
# 일시정지 게임 재개
# =========================

func resume_game() -> void:

	if _race_setup_in_progress:
		return

	if not game_manager.resume_game():
		return


	ui_manager.set_selected_game_mode(
		game_manager.current_game_mode
	)

	is_in_menu = false

	ui_manager.show_game()

	update_game_display()


# =========================
# 저장 게임 이어하기
# =========================

func continue_game() -> void:

	if _race_setup_in_progress:
		return

	var success: bool = (
		game_manager.continue_game()
	)


	if not success:

		ui_manager.set_menu_info(
			game_manager.get_message()
		)

		return


	ui_manager.set_selected_game_mode(
		game_manager.current_game_mode
	)


	is_in_menu = false

	ui_manager.show_game()

	update_game_display()


# =========================
# 저장
# =========================

func save_game() -> void:

	if _race_setup_in_progress:
		return

	if game_manager.save_current_game():

		show_menu()

		ui_manager.set_menu_info(
			"게임을 저장하고 메인 메뉴로 돌아왔습니다."
			+ "\n이어하기를 누르면 저장한 게임을 불러옵니다."
		)


# =========================
# 키 입력
# =========================

func _input(
	event: InputEvent
) -> void:

	if is_in_menu or _race_setup_in_progress:
		return


	if (
		event is InputEventKey
		and event.pressed
		and not event.echo
	):

		# 메인 메뉴
		if event.keycode == KEY_ESCAPE:

			show_menu()

			return


		# 저장
		if event.keycode == KEY_F5:

			save_game()

			return


		# AI 대전 대기: 이동 횟수와 경로를 늘리지 않고 AI에게 턴을 넘긴다.
		if event.keycode == KEY_SPACE and game_manager.is_race_mode():
			game_manager.race_manager.pass_player_turn(game_manager)
			return

		# BFS 자동 탐색
		if event.keycode == KEY_B:

			game_manager.start_auto_solve()

			return


		# 게임 종료 후 다시 시작
		if (
			game_manager.get_is_finished()
			and event.keycode == KEY_R
		):

			if game_manager.is_race_mode():

				start_race_game()

			else:

				start_game()

			return


	# =====================================================
	# 플레이어 이동
	# =====================================================

	var direction := Vector2i.ZERO


	if event.is_action_pressed(
		"move_up"
	):

		direction = Vector2i.UP


	elif event.is_action_pressed(
		"move_down"
	):

		direction = Vector2i.DOWN


	elif event.is_action_pressed(
		"move_left"
	):

		direction = Vector2i.LEFT


	elif event.is_action_pressed(
		"move_right"
	):

		direction = Vector2i.RIGHT


	if direction != Vector2i.ZERO:

		game_manager.move_player(
			direction
		)


# =========================
# 화면 갱신
# =========================

func update_game_display() -> void:

	if _race_setup_in_progress:
		# 준비 안내는 첫 줄만 표시하여 상세 팝업을 띄우지 않는다.
		var message: String = game_manager.get_message()
		ui_manager.set_menu_info(message.get_slice("\n", 0))
		return

	ui_manager.maze_renderer.set_stress_visuals(
		game_manager.stress_manager.torches.positions
	)


	var maze: Array = (
		game_manager.get_maze()
	)


	var player_position: Vector2i = (
		game_manager.get_player_position()
	)


	var visited_positions: Array[Vector2i] = (
		game_manager.get_visited_path()
	)


	# =========================
	# AI 대전 종료 시 경로 표시 제거
	# =========================

	if (
		game_manager.is_race_mode()
		and game_manager.get_is_finished()
	):
		visited_positions = []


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


	race_ui_manager.refresh(
		game_manager,
		ui_manager
	)


# =========================
# 사용자 미로 검사
# =========================

func validate_custom_maze() -> void:

	if _race_setup_in_progress:
		return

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

		text = "미로 검사 실패"


		for error in result.get(
			"errors",
			[]
		):

			text += (
				"\n- "
				+ str(
					error
				)
			)


	ui_manager.set_menu_info(
		text
	)


# =========================
# 자동 미로 생성
# =========================

func generate_maze() -> void:

	if _race_setup_in_progress:
		return

	if _generation_in_progress:
		return


	_generation_in_progress = true

	ui_manager.set_generation_busy(
		true
	)

	ui_manager.set_menu_info(
		"미로를 생성하고 있습니다."
	)


	await get_tree().process_frame
	await get_tree().process_frame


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
				+ str(
					error
				)
			)


		ui_manager.set_menu_info(
			message
		)


# =========================
# 사용자 미로 폴더
# =========================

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


# =========================
# 게임 종료 결과
# =========================

func _on_game_finished() -> void:

	# =====================================================
	# AI 대전 결과
	#
	# 일반 경로 분석 및 최고 기록 로직과 분리한다.
	# =====================================================

	if game_manager.is_race_mode():

		ui_manager.show_result_popup(
			game_manager.get_race_result_title(),
			game_manager.get_message()
		)

		return


	var title: String = ""


	var completed: bool = (
		game_manager.state_manager.finish_reason
		== "cleared"
	)


	var message: String = (
		game_manager.get_message()
	)


	# =====================================================
	# 성공 / 실패 판별
	# =====================================================

	if completed:

		if game_manager.is_stage_mode():

			title = (
				"연속 스테이지 완료!"
			)

		else:

			title = (
				"미로 탈출 성공!"
			)

	else:

		title = (
			"불러오기 실패"
			if (
				game_manager.state_manager.finish_reason
				== "load_error"
			)
			else "시간 초과"
		)


	# =====================================================
	# 게임 종료 경로 분석
	# =====================================================

	var analysis_text: String = ""


	if (
		game_manager.state_manager.finish_reason
		!= "load_error"
	):

		analysis_text = (
			game_manager.get_route_analysis_text(
				completed
			)
		)


	if analysis_text != "":

		message += (
			"\n\n"
			+ analysis_text
		)


	# =====================================================
	# 결과 팝업 표시
	# =====================================================

	ui_manager.show_result_popup(
		title,
		message
	)


func _on_retry_pressed() -> void:

	ui_manager.set_selected_game_mode(
		game_manager.current_game_mode
	)


	ui_manager.hide_result_popup()


	if game_manager.is_race_mode():

		start_race_game()

	else:

		start_game()


func _on_result_menu_pressed() -> void:

	ui_manager.hide_result_popup()

	show_menu()


func _record_panel_style(
	background: Color,
	border: Color,
	padding: int
) -> StyleBoxFlat:

	var style := StyleBoxFlat.new()


	style.bg_color = background

	style.set_border_width_all(
		1
	)

	style.border_color = border

	style.set_corner_radius_all(
		12
	)


	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding


	return style


# =========================
# 미로 선택 팝업
# =========================

func show_maze_selection() -> void:

	if _race_setup_in_progress:
		return

	if not is_instance_valid(
		maze_selection_popup
	):

		maze_selection_popup = preload(
			"res://scripts/maze_selection_popup.gd"
		).new()


		add_child(
			maze_selection_popup
		)


		maze_selection_popup.setup(
			game_manager
		)


		maze_selection_popup.maze_selected.connect(
			update_menu_info
		)


	maze_selection_popup.open_picker(
		ui_manager.selected_game_mode
	)
