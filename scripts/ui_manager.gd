extends Node

const ModeRules = preload("res://scripts/mode_rules.gd")


# =========================================================
# 메인 메뉴 UI
# =========================================================

var menu_container: VBoxContainer
var menu_info_label: Label
var info_popup: PopupPanel
var info_popup_text: RichTextLabel

var start_button: Button
var continue_button: Button
var resume_button: Button
var select_button: Button
var record_button: Button
var exit_button: Button

var custom_file_input: LineEdit
var validate_maze_button: Button
var generate_maze_button: Button
var open_custom_folder_button: Button


# =========================================================
# 게임 플레이 UI
# =========================================================

# 게임 화면 전체
var game_root: Control

# 미로가 들어가는 영역
var maze_area: Control

# maze_renderer.gd 인스턴스
var maze_renderer

# 하단 정보 패널
var info_panel: PanelContainer

# 조작법 / 특수 요소
var controls_label: Label
var controls_column: VBoxContainer
var legend_grid: GridContainer

# 게임 상태
var status_label: Label

var last_maze: Array = []
var last_player_position: Vector2i = Vector2i(-1, -1)
var last_visited_positions: Array = []

# =========================================================
# UI 초기 생성
# =========================================================

func setup(parent: Node) -> void:

	create_game_ui(parent)

	create_main_menu(parent)


# =========================================================
# 게임 결과 팝업
# =========================================================

var result_overlay: ColorRect
var result_panel: PanelContainer

var result_title_label: Label
var result_message_label: Label

var retry_button: Button
var result_menu_button: Button

var menu_root: Control
var menu_panel: PanelContainer


# =========================================================
# 게임 모드
# =========================================================

const GAME_MODE_NORMAL: String = "normal"
const GAME_MODE_FOG: String = "fog"
const GAME_MODE_STRESS: String = "stress"
const GAME_MODE_STAGE: String = "stage"

var selected_game_mode: String = GAME_MODE_NORMAL

var mode_select_button: Button
var mode_overlay: ColorRect
var normal_mode_button: Button
var fog_mode_button: Button
var stress_mode_button: Button
var stage_mode_button: Button
var mode_close_button: Button
var mode_summary_label: Label



func create_game_ui(parent: Node) -> void:

	# =====================================================
	# 게임 화면 전체 Root
	# =====================================================

	game_root = Control.new()

	parent.add_child(
		game_root
	)

	game_root.position = Vector2.ZERO

	game_root.size = (
		parent.get_viewport().get_visible_rect().size
	)

	game_root.visible = false


	# =====================================================
	# 미로 표시 영역
	# =====================================================

	maze_area = Control.new()

	game_root.add_child(
		maze_area
	)

	maze_area.clip_contents = true


	# =====================================================
	# MazeRenderer 생성
	# =====================================================

	var maze_renderer_script = preload(
		"res://scripts/maze_renderer.gd"
	)

	maze_renderer = maze_renderer_script.new()

	maze_area.add_child(
		maze_renderer
	)


	# =====================================================
	# 하단 정보 패널
	# =====================================================

	info_panel = PanelContainer.new()

	game_root.add_child(
		info_panel
	)


	# =====================================================
	# 정보 패널 디자인
	# =====================================================

	var panel_style: StyleBoxFlat = StyleBoxFlat.new()

	panel_style.bg_color = Color(
		0.10,
		0.10,
		0.12,
		0.95
	)

	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12

	panel_style.content_margin_left = 20
	panel_style.content_margin_right = 20
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12

	info_panel.add_theme_stylebox_override(
		"panel",
		panel_style
	)


	# =====================================================
	# 하단 가로 레이아웃
	# =====================================================

	var info_box: HBoxContainer = HBoxContainer.new()

	info_panel.add_child(
		info_box
	)

	info_box.add_theme_constant_override(
		"separation",
		35
	)

	info_box.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	info_box.size_flags_vertical = (
		Control.SIZE_EXPAND_FILL
	)


	# =====================================================
	# 조작 방법 / 특수 요소
	# =====================================================

	controls_column = VBoxContainer.new()
	controls_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls_column.size_flags_stretch_ratio = 1.2
	controls_column.add_theme_constant_override("separation", 8)
	info_box.add_child(controls_column)

	controls_label = Label.new()
	controls_label.custom_minimum_size.x = 360
	controls_column.add_child(controls_label)
	controls_label.text = (
		"[ 조작 방법 ]\n"
		+ "W/A/S/D : 이동  ·  F5 : 저장하고 나가기\n"
		+ "B : BFS 자동 탐색  ·  ESC : 메뉴"
	)
	controls_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	legend_grid = GridContainer.new()
	legend_grid.columns = 2
	legend_grid.add_theme_constant_override("h_separation", 12)
	legend_grid.add_theme_constant_override("v_separation", 6)
	controls_column.add_child(legend_grid)
	_add_legend_item(maze_renderer.key_texture, "열쇠")
	_add_legend_item(maze_renderer.door_texture, "잠긴 문")
	_add_legend_item(maze_renderer.trap_texture, "이동 횟수 +5")
	_add_legend_item(maze_renderer.return_texture, "시작 위치 복귀")

	# =====================================================
	# 게임 상태
	# =====================================================

	status_label = Label.new()
	status_label.custom_minimum_size.x = 280

	info_box.add_child(
		status_label
	)

	status_label.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	status_label.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)

	status_label.autowrap_mode = (
	TextServer.AUTOWRAP_WORD_SMART
	)



	# =====================================================
	# 창 크기 변경 감지
	# =====================================================

	var viewport: Viewport = parent.get_viewport()

	if not viewport.size_changed.is_connected(
		_on_viewport_size_changed
	):
		viewport.size_changed.connect(
			_on_viewport_size_changed
		)


	# 최초 레이아웃 계산
	call_deferred(
		"_on_viewport_size_changed"
	)

	create_result_popup(
		game_root
	)

# =========================================================
# 메인 메뉴 생성
# =========================================================

func create_main_menu(parent: Node) -> void:

	# =====================================================
	# 메뉴 화면 전체 Root
	# =====================================================

	menu_root = Control.new()

	parent.add_child(
		menu_root
	)

	menu_root.position = Vector2.ZERO

	menu_root.size = (
		parent.get_viewport().get_visible_rect().size
	)


	# =====================================================
	# 배경
	# =====================================================

	var background: ColorRect = ColorRect.new()

	menu_root.add_child(
		background
	)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	background.color = Color(
		0.075,
		0.08,
		0.10,
		1.0
	)

	background.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)


	# =====================================================
	# 중앙 정렬 영역
	# =====================================================

	var center: CenterContainer = CenterContainer.new()

	menu_root.add_child(
		center
	)

	center.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


	# =====================================================
	# 메인 패널
	# =====================================================

	menu_panel = PanelContainer.new()

	center.add_child(
		menu_panel
	)

	menu_panel.custom_minimum_size = Vector2(
		560,
		710
	)


	var panel_style: StyleBoxFlat = StyleBoxFlat.new()

	panel_style.bg_color = Color(
		0.12,
		0.125,
		0.15,
		0.98
	)

	panel_style.border_width_left = 1
	panel_style.border_width_top = 1
	panel_style.border_width_right = 1
	panel_style.border_width_bottom = 1

	panel_style.border_color = Color(
		0.30,
		0.32,
		0.38,
		1.0
	)

	panel_style.corner_radius_top_left = 22
	panel_style.corner_radius_top_right = 22
	panel_style.corner_radius_bottom_left = 22
	panel_style.corner_radius_bottom_right = 22

	panel_style.content_margin_left = 38
	panel_style.content_margin_right = 38
	panel_style.content_margin_top = 30
	panel_style.content_margin_bottom = 30

	menu_panel.add_theme_stylebox_override(
		"panel",
		panel_style
	)


	# =====================================================
	# 메뉴 VBox
	# =====================================================

	menu_container = VBoxContainer.new()

	menu_panel.add_child(
		menu_container
	)

	menu_container.add_theme_constant_override(
		"separation",
		12
	)


	# =====================================================
	# 영문 제목
	# =====================================================

	var small_title: Label = Label.new()

	menu_container.add_child(
		small_title
	)

	small_title.text = "MAZE ESCAPE"

	small_title.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	small_title.add_theme_font_size_override(
		"font_size",
		14
	)

	small_title.add_theme_color_override(
		"font_color",
		Color(
			0.55,
			0.72,
			1.0,
			1.0
		)
	)


	# =====================================================
	# 메인 제목
	# =====================================================

	var title: Label = Label.new()

	menu_container.add_child(
		title
	)

	title.text = "미로 탈출"

	title.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	title.add_theme_font_size_override(
		"font_size",
		40
	)

	title.add_theme_color_override(
		"font_color",
		Color.WHITE
	)


	# =====================================================
	# 설명
	# =====================================================

	var subtitle: Label = Label.new()

	menu_container.add_child(
		subtitle
	)

	subtitle.text = (
		"열쇠를 찾고 잠긴 문을 지나 출구에 도달하세요"
	)

	subtitle.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	subtitle.add_theme_font_size_override(
		"font_size",
		14
	)

	subtitle.add_theme_color_override(
		"font_color",
		Color(
			0.68,
			0.70,
			0.76,
			1.0
		)
	)


	var spacer_top: Control = Control.new()

	menu_container.add_child(
		spacer_top
	)

	spacer_top.custom_minimum_size = Vector2(
		0,
		6
	)


	# =====================================================
	# 현재 선택 미로
	# =====================================================

	menu_info_label = Label.new()

	menu_container.add_child(
		menu_info_label
	)

	menu_info_label.text = (
		"선택된 미로 : maze_01"
	)

	menu_info_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	menu_info_label.add_theme_font_size_override(
		"font_size",
		16
	)


	# =====================================================
	# 모드 선택
	# =====================================================

	mode_select_button = Button.new()

	menu_container.add_child(
		mode_select_button
	)

	mode_select_button.text = (
		"모드 선택 : 일반 모드"
	)

	mode_select_button.custom_minimum_size = Vector2(
		0,
		44
	)

	_style_menu_button(
		mode_select_button
	)

	mode_select_button.pressed.connect(
		show_mode_popup
	)


	# =====================================================
	# 첫 번째 버튼 행
	# =====================================================

	var first_row: HBoxContainer = HBoxContainer.new()

	menu_container.add_child(
		first_row
	)

	first_row.add_theme_constant_override(
		"separation",
		10
	)


	start_button = Button.new()

	first_row.add_child(
		start_button
	)

	start_button.text = "게임 시작"

	start_button.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	_style_menu_button(
		start_button,
		true
	)


	continue_button = Button.new()

	first_row.add_child(
		continue_button
	)

	continue_button.text = "이어하기"

	continue_button.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	_style_menu_button(
		continue_button
	)

	resume_button = Button.new()
	first_row.add_child(resume_button)
	resume_button.text = "일시정지한 게임 재개"
	resume_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume_button.disabled = true
	_style_menu_button(resume_button)



	# =====================================================
	# 두 번째 버튼 행
	# =====================================================

	var second_row: HBoxContainer = HBoxContainer.new()

	menu_container.add_child(
		second_row
	)

	second_row.add_theme_constant_override(
		"separation",
		10
	)


	select_button = Button.new()

	second_row.add_child(
		select_button
	)

	select_button.text = "미로 선택"

	select_button.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	_style_menu_button(
		select_button
	)


	record_button = Button.new()

	second_row.add_child(
		record_button
	)

	record_button.text = "최고 기록"

	record_button.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	_style_menu_button(
		record_button
	)


	# =====================================================
	# 사용자 미로
	# =====================================================

	_add_menu_section_title(
		menu_container,
		"사용자 미로"
	)


	custom_file_input = LineEdit.new()

	menu_container.add_child(
		custom_file_input
	)

	custom_file_input.placeholder_text = (
		"예: custom_01.txt"
	)

	custom_file_input.custom_minimum_size = Vector2(
		0,
		44
	)

	custom_file_input.add_theme_font_size_override(
		"font_size",
		16
	)

	_style_menu_input(
		custom_file_input
	)


	var custom_row: HBoxContainer = HBoxContainer.new()

	menu_container.add_child(
		custom_row
	)

	custom_row.add_theme_constant_override(
		"separation",
		10
	)


	validate_maze_button = Button.new()

	custom_row.add_child(
		validate_maze_button
	)

	validate_maze_button.text = "미로 검사"

	validate_maze_button.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	_style_menu_button(
		validate_maze_button
	)


	open_custom_folder_button = Button.new()

	custom_row.add_child(
		open_custom_folder_button
	)

	open_custom_folder_button.text = "폴더 열기"

	open_custom_folder_button.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	_style_menu_button(
		open_custom_folder_button
	)


	# =====================================================
	# 자동 미로 생성
	# =====================================================

	_add_menu_section_title(
		menu_container,
		"자동 미로"
	)


	generate_maze_button = Button.new()

	menu_container.add_child(
		generate_maze_button
	)

	generate_maze_button.text = (
		"✦ 미로 생성"
	)

	_style_menu_button(
		generate_maze_button,
		true
	)


	# =====================================================
	# 여백
	# =====================================================

	var spacer_bottom: Control = Control.new()

	menu_container.add_child(
		spacer_bottom
	)

	spacer_bottom.size_flags_vertical = (
		Control.SIZE_EXPAND_FILL
	)


	# =====================================================
	# 게임 종료
	# =====================================================

	exit_button = Button.new()

	menu_container.add_child(
		exit_button
	)

	exit_button.text = "게임 종료"

	_style_menu_button(
		exit_button,
		false,
		true
	)


	create_mode_popup(
		menu_root
	)


# =========================================================
# 메인 메뉴 표시
# =========================================================

func show_menu() -> void:

	hide_result_popup()
	hide_mode_popup()

	if game_root != null:
		game_root.visible = false

	if menu_root != null:
		menu_root.visible = true


# =========================================================
# 게임 화면 표시
# =========================================================

func show_game() -> void:

	hide_result_popup()
	hide_mode_popup()

	apply_selected_game_mode()

	if menu_root != null:
		menu_root.visible = false

	if game_root != null:
		game_root.visible = true


# =========================================================
# 메뉴 정보 변경
# =========================================================

func set_menu_info(text: String) -> void:

	if menu_info_label == null:
		return

	var lines: PackedStringArray = text.split("\n")
	var needs_details: bool = lines.size() > 1 or text.length() > 70
	menu_info_label.text = lines[0].left(70) + (" · 상세 내용" if needs_details else "")
	menu_info_label.clip_text = true
	menu_info_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	menu_info_label.tooltip_text = text
	if needs_details:
		show_info_popup(text)


# =========================================================
# 미로 그래픽 렌더링
# =========================================================

func render_maze(
	maze: Array,
	player_position: Vector2i,
	visited_positions: Array
) -> void:

	if maze_renderer == null:
		return

	if maze_area == null:
		return


	# =====================================================
	# 현재 상태 저장
	#
	# 창 크기가 바뀌었을 때 다시 렌더링하기 위해 필요
	# =====================================================

	last_maze = maze.duplicate(
		true
	)

	last_player_position = (
		player_position
	)

	last_visited_positions = (
		visited_positions.duplicate()
	)


	# =====================================================
	# 현재 미로 영역 크기를 Renderer에 전달
	# =====================================================

	maze_renderer.set_available_size(
		maze_area.size
	)


	# =====================================================
	# 미로 렌더링
	# =====================================================

	maze_renderer.render_maze(
		maze,
		player_position,
		visited_positions
	)


	# =====================================================
	# 중앙 정렬
	# =====================================================

	_center_maze_renderer()


# =========================================================
# 게임 상태 텍스트 변경
# =========================================================

func set_status_text(text: String) -> void:

	if status_label == null:
		return

	status_label.text = text


	# =====================================================
	# 상태 텍스트 길이가 바뀌면
	# HUD 높이도 다시 계산
	# =====================================================

	call_deferred(
		"_on_viewport_size_changed"
	)


# =========================================================
# 미로 생성 중 UI 잠금
# =========================================================

func set_generation_busy(busy: bool) -> void:

	var buttons: Array = [
		start_button,
		continue_button,
		select_button,
		record_button,
		validate_maze_button,
		generate_maze_button,
		open_custom_folder_button
	]


	for button in buttons:

		if button != null:
			button.disabled = busy


	if custom_file_input != null:

		custom_file_input.editable = (
			not busy
		)


	if generate_maze_button != null:

		if busy:

			generate_maze_button.text = (
				"미로 생성 중..."
			)

		else:

			generate_maze_button.text = (
				"미로 생성"
			)
	


func _on_viewport_size_changed() -> void:

	# =====================================================
	# 현재 화면 크기
	# =====================================================

	var viewport_size: Vector2 = (
		get_viewport().get_visible_rect().size
	)


	# =====================================================
	# 메인 메뉴도 현재 화면 크기에 맞춤
	# =====================================================

	if menu_root != null:

		menu_root.position = Vector2.ZERO

		menu_root.size = viewport_size


	# =====================================================
	# 게임 UI가 아직 생성되지 않았다면 종료
	# =====================================================

	if game_root == null:
		return

	if maze_area == null:
		return

	if info_panel == null:
		return

	if controls_label == null:
		return

	if status_label == null:
		return


	# =====================================================
	# 게임 화면 크기
	# =====================================================

	game_root.position = Vector2.ZERO
	game_root.size = viewport_size


	# =====================================================
	# 화면 여백
	# =====================================================

	var shortest_side: float = min(
		viewport_size.x,
		viewport_size.y
	)

	var margin: float = clamp(
		shortest_side * 0.02,
		12.0,
		30.0
	)


	# =====================================================
	# 글자 크기
	# =====================================================

	var font_size: int = clamp(
		int(viewport_size.y * 0.020),
		14,
		20
	)

	controls_label.add_theme_font_size_override(
		"font_size",
		font_size
	)

	status_label.add_theme_font_size_override(
		"font_size",
		font_size
	)


	# =====================================================
	# HUD 높이 계산
	# =====================================================

	var controls_line_count: int = (
		controls_label.text.count("\n") + 1
	)

	var status_line_count: int = (
		status_label.text.count("\n") + 1
	)

	var required_lines: int = max(
		controls_line_count,
		status_line_count
	)

	var estimated_text_height: float = (
		required_lines
		* font_size
		* 1.35
	)

	var required_hud_height: float = maxf(
		estimated_text_height + 40.0,
		maxf(controls_column.get_combined_minimum_size().y, status_label.get_minimum_size().y) + 32.0
	)

	var hud_height: float = clamp(
		required_hud_height,
		140.0,
		viewport_size.y * 0.32
	)


	# =====================================================
	# HUD 배치
	# =====================================================

	info_panel.position = Vector2(
		margin,
		viewport_size.y
		- hud_height
		- margin
	)

	info_panel.size = Vector2(
		viewport_size.x
		- margin * 2.0,
		hud_height
	)


	# =====================================================
	# 미로 영역
	# =====================================================

	maze_area.position = Vector2(
		margin,
		margin
	)

	maze_area.size = Vector2(
		viewport_size.x
		- margin * 2.0,
		info_panel.position.y
		- margin * 2.0
	)


	# =====================================================
	# 미로 재렌더링
	# =====================================================

	if not last_maze.is_empty():

		maze_renderer.set_available_size(
			maze_area.size
		)

		maze_renderer.render_maze(
			last_maze,
			last_player_position,
			last_visited_positions
		)

		_center_maze_renderer()
		

func _center_maze_renderer() -> void:

	if maze_renderer == null:
		return

	if maze_area == null:
		return


	var center_x: float = (
		maze_area.size.x
		- maze_renderer.size.x
	) / 2.0

	var center_y: float = (
		maze_area.size.y
		- maze_renderer.size.y
	) / 2.0


	center_x = max(
		center_x,
		0.0
	)

	center_y = max(
		center_y,
		0.0
	)


	maze_renderer.position = Vector2(
		round(center_x),
		round(center_y)
	)


func create_result_popup(parent: Control) -> void:

	# =====================================================
	# 화면 전체를 덮는 반투명 배경
	# =====================================================

	result_overlay = ColorRect.new()

	parent.add_child(
		result_overlay
	)

	result_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	result_overlay.color = Color(
		0.0,
		0.0,
		0.0,
		0.55
	)

	result_overlay.mouse_filter = (
		Control.MOUSE_FILTER_STOP
	)

	result_overlay.visible = false


	# =====================================================
	# 중앙 정렬 컨테이너
	# =====================================================

	var center_container: CenterContainer = (
		CenterContainer.new()
	)

	result_overlay.add_child(
		center_container
	)

	center_container.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)


	# =====================================================
	# 결과 패널
	# =====================================================

	result_panel = PanelContainer.new()

	center_container.add_child(
		result_panel
	)

	result_panel.custom_minimum_size = Vector2(
		460,
		300
	)


	# =====================================================
	# 패널 디자인
	# =====================================================

	var panel_style: StyleBoxFlat = (
		StyleBoxFlat.new()
	)

	panel_style.bg_color = Color(
		0.08,
		0.08,
		0.10,
		0.98
	)

	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2

	panel_style.border_color = Color(
		0.55,
		0.55,
		0.65,
		1.0
	)

	panel_style.corner_radius_top_left = 18
	panel_style.corner_radius_top_right = 18
	panel_style.corner_radius_bottom_left = 18
	panel_style.corner_radius_bottom_right = 18

	panel_style.content_margin_left = 35
	panel_style.content_margin_right = 35
	panel_style.content_margin_top = 30
	panel_style.content_margin_bottom = 30

	result_panel.add_theme_stylebox_override(
		"panel",
		panel_style
	)


	# =====================================================
	# 세로 레이아웃
	# =====================================================

	var popup_box: VBoxContainer = (
		VBoxContainer.new()
	)

	result_panel.add_child(
		popup_box
	)

	popup_box.add_theme_constant_override(
		"separation",
		18
	)


	# =====================================================
	# 제목
	# =====================================================

	result_title_label = Label.new()

	popup_box.add_child(
		result_title_label
	)

	result_title_label.text = (
		"게임 결과"
	)

	result_title_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	result_title_label.add_theme_font_size_override(
		"font_size",
		28
	)


	# =====================================================
	# 결과 메시지
	# =====================================================

	result_message_label = Label.new()

	popup_box.add_child(
		result_message_label
	)

	result_message_label.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	result_message_label.vertical_alignment = (
		VERTICAL_ALIGNMENT_CENTER
	)

	result_message_label.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)

	result_message_label.custom_minimum_size = Vector2(
		380,
		90
	)

	result_message_label.add_theme_font_size_override(
		"font_size",
		18
	)


	# =====================================================
	# 버튼 영역
	# =====================================================

	var button_box: HBoxContainer = (
		HBoxContainer.new()
	)

	popup_box.add_child(
		button_box
	)

	button_box.alignment = (
		BoxContainer.ALIGNMENT_CENTER
	)

	button_box.add_theme_constant_override(
		"separation",
		20
	)


	# =====================================================
	# 다시 시작 버튼
	# =====================================================

	retry_button = Button.new()

	button_box.add_child(
		retry_button
	)

	retry_button.text = (
		"다시 시작"
	)

	retry_button.custom_minimum_size = Vector2(
		150,
		45
	)


	# =====================================================
	# 메인 메뉴 버튼
	# =====================================================

	result_menu_button = Button.new()

	button_box.add_child(
		result_menu_button
	)

	result_menu_button.text = (
		"메인 메뉴"
	)

	result_menu_button.custom_minimum_size = Vector2(
		150,
		45
	)
	
	
func show_result_popup(
	title: String,
	message: String
) -> void:

	if result_overlay == null:
		return

	if result_title_label == null:
		return

	if result_message_label == null:
		return


	result_title_label.text = (
		title
	)

	result_message_label.text = (
		message
	)

	result_overlay.visible = true
	
	
func hide_result_popup() -> void:

	if result_overlay == null:
		return

	result_overlay.visible = false




func create_mode_popup(parent: Control) -> void:
	mode_overlay = ColorRect.new()
	parent.add_child(mode_overlay)
	mode_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mode_overlay.color = Color(0.015, 0.02, 0.035, 0.80)
	mode_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	mode_overlay.visible = false
	var center := CenterContainer.new()
	mode_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	panel.custom_minimum_size = Vector2(520, 0)
	var style := _mode_card_style(Color("#171e2c"), Color("#465675"))
	style.set_corner_radius_all(22)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 12
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	panel.add_child(box)
	box.add_theme_constant_override("separation", 12)
	var eyebrow := Label.new()
	eyebrow.text = "PLAY YOUR WAY"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 12)
	eyebrow.add_theme_color_override("font_color", Color("#91baff"))
	box.add_child(eyebrow)
	var title := Label.new()
	title.text = "게임 모드 선택"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)
	var hint := Label.new()
	hint.text = "원하는 규칙을 조합해 나만의 미로에 도전하세요."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color("#a6b1c5"))
	box.add_child(hint)
	fog_mode_button = _make_mode_checkbox(box, "시야 제한", "가까운 곳만 보이는 미로를 탐색합니다.", Color("#75b7ff"))
	stress_mode_button = _make_mode_checkbox(box, "스트레스", "횃불로 스트레스를 낮추고 발작에 대비하세요.", Color("#efb76d"))
	stage_mode_button = _make_mode_checkbox(box, "연속 스테이지", "생성된 미로 3개를 총 60초 안에 탈출합니다.", Color("#b49aff"))
	mode_summary_label = Label.new()
	mode_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mode_summary_label.add_theme_font_size_override("font_size", 14)
	mode_summary_label.add_theme_color_override("font_color", Color("#a8cdff"))
	box.add_child(mode_summary_label)
	var note := Label.new()
	note.text = "스트레스 병용 시 각 스테이지에서 스트레스가 0으로 시작합니다."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 12)
	note.add_theme_color_override("font_color", Color("#8a97af"))
	box.add_child(note)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	normal_mode_button = Button.new()
	normal_mode_button.text = "모두 해제"
	normal_mode_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_menu_button(normal_mode_button)
	actions.add_child(normal_mode_button)
	normal_mode_button.pressed.connect(func() -> void: set_selected_game_mode("normal"))
	mode_close_button = Button.new()
	mode_close_button.text = "선택 완료"
	mode_close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_menu_button(mode_close_button, true)
	actions.add_child(mode_close_button)
	mode_close_button.pressed.connect(hide_mode_popup)
	set_selected_game_mode(selected_game_mode)


func _mode_card_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style


func _make_mode_checkbox(parent: VBoxContainer, title: String, description: String, accent: Color) -> CheckBox:
	var checkbox := CheckBox.new()
	checkbox.custom_minimum_size.y = 82
	checkbox.tooltip_text = title + " : " + description
	checkbox.add_theme_stylebox_override("normal", _mode_card_style(Color("#202939"), Color("#354359")))
	checkbox.add_theme_stylebox_override("hover", _mode_card_style(Color("#29364b"), accent.darkened(0.25)))
	checkbox.add_theme_stylebox_override("pressed", _mode_card_style(Color("#202939").lerp(accent, 0.16), accent))
	checkbox.add_theme_stylebox_override("hover_pressed", _mode_card_style(Color("#202939").lerp(accent, 0.24), accent.lightened(0.15)))
	checkbox.add_theme_stylebox_override("focus", _mode_card_style(Color.TRANSPARENT, accent.lightened(0.2)))
	parent.add_child(checkbox)
	var content := VBoxContainer.new()
	checkbox.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 46
	content.offset_right = -12
	content.offset_top = 13
	content.offset_bottom = -10
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 5)
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", accent)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(heading)
	var detail := Label.new()
	detail.text = description
	detail.add_theme_font_size_override("font_size", 13)
	detail.add_theme_color_override("font_color", Color("#b4bfd1"))
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(detail)
	checkbox.toggled.connect(_on_mode_toggled)
	return checkbox


func _on_mode_toggled(_pressed: bool) -> void:
	var modes: PackedStringArray = []
	if fog_mode_button.button_pressed:
		modes.append("fog")
	if stress_mode_button.button_pressed:
		modes.append("stress")
	if stage_mode_button.button_pressed:
		modes.append("stage")
	set_selected_game_mode("+".join(modes))


func show_mode_popup() -> void:
	if mode_overlay != null:
		mode_overlay.visible = true


func hide_mode_popup() -> void:
	if mode_overlay != null:
		mode_overlay.visible = false


func set_selected_game_mode(mode: String) -> void:
	selected_game_mode = ModeRules.normalize(mode)
	if mode_summary_label != null:
		var count: int = 0 if selected_game_mode == "normal" else selected_game_mode.split("+").size()
		mode_summary_label.text = "선택 없음 · 일반 모드로 플레이" if count == 0 else "선택한 모드 %d개 · 함께 적용" % count
	mode_select_button.text = "모드 선택 : " + ModeRules.display_name(selected_game_mode)
	mode_select_button.clip_text = true
	mode_select_button.tooltip_text = mode_select_button.text
	if fog_mode_button != null:
		fog_mode_button.set_pressed_no_signal(ModeRules.has_feature(selected_game_mode, "fog"))
	if stress_mode_button != null:
		stress_mode_button.set_pressed_no_signal(ModeRules.has_feature(selected_game_mode, "stress"))
	if stage_mode_button != null:
		stage_mode_button.set_pressed_no_signal(ModeRules.has_feature(selected_game_mode, "stage"))


func apply_selected_game_mode() -> void:
	if maze_renderer == null:
		return

	var stress_hint: String = (
		"\n횃불 주변 3×3 : 스트레스 -2/초 · 발작 중 3초 조작 불가"
	)

	var stage_hint: String = (
		"\n연속 스테이지 : 생성 미로 중 무작위 3개 · 남은 시간 유지"
	)

	controls_label.text = (
		controls_label.text
		.replace(
			stress_hint,
			""
		)
		.replace(
			stage_hint,
			""
		)
	)

	if ModeRules.has_feature(selected_game_mode, "stress"):
		controls_label.text += stress_hint

	if ModeRules.has_feature(selected_game_mode, "stage"):
		controls_label.text += stage_hint

	if ModeRules.has_feature(selected_game_mode, "fog"):
		maze_renderer.set_fog_enabled(
			true
		)
	else:
		maze_renderer.set_fog_enabled(
			false
		)



func _style_menu_button(
	button: Button,
	accent: bool = false,
	danger: bool = false
) -> void:

	button.custom_minimum_size = Vector2(
		0,
		46
	)

	button.add_theme_font_size_override(
		"font_size",
		17
	)


	var normal_color: Color
	var hover_color: Color
	var pressed_color: Color
	var border_color: Color


	if danger:

		normal_color = Color(
			0.24,
			0.12,
			0.14,
			1.0
		)

		hover_color = Color(
			0.36,
			0.15,
			0.18,
			1.0
		)

		pressed_color = Color(
			0.18,
			0.08,
			0.10,
			1.0
		)

		border_color = Color(
			0.65,
			0.25,
			0.30,
			1.0
		)

	elif accent:

		normal_color = Color(
			0.16,
			0.34,
			0.62,
			1.0
		)

		hover_color = Color(
			0.20,
			0.43,
			0.78,
			1.0
		)

		pressed_color = Color(
			0.11,
			0.26,
			0.50,
			1.0
		)

		border_color = Color(
			0.35,
			0.60,
			1.0,
			1.0
		)

	else:

		normal_color = Color(
			0.18,
			0.19,
			0.22,
			1.0
		)

		hover_color = Color(
			0.25,
			0.27,
			0.32,
			1.0
		)

		pressed_color = Color(
			0.13,
			0.14,
			0.17,
			1.0
		)

		border_color = Color(
			0.32,
			0.34,
			0.40,
			1.0
		)


	var normal_style: StyleBoxFlat = (
		_create_button_style(
			normal_color,
			border_color
		)
	)

	var hover_style: StyleBoxFlat = (
		_create_button_style(
			hover_color,
			border_color
		)
	)

	var pressed_style: StyleBoxFlat = (
		_create_button_style(
			pressed_color,
			border_color
		)
	)


	button.add_theme_stylebox_override(
		"normal",
		normal_style
	)

	button.add_theme_stylebox_override(
		"hover",
		hover_style
	)

	button.add_theme_stylebox_override(
		"pressed",
		pressed_style
	)

	button.add_theme_stylebox_override(
		"focus",
		hover_style
	)


	button.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	button.add_theme_color_override(
		"font_hover_color",
		Color.WHITE
	)

	button.add_theme_color_override(
		"font_pressed_color",
		Color.WHITE
	)
	
	
func _create_button_style(
	background_color: Color,
	border_color: Color
) -> StyleBoxFlat:

	var style: StyleBoxFlat = (
		StyleBoxFlat.new()
	)

	style.bg_color = background_color

	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1

	style.border_color = border_color

	style.corner_radius_top_left = 9
	style.corner_radius_top_right = 9
	style.corner_radius_bottom_left = 9
	style.corner_radius_bottom_right = 9

	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9

	return style
	
	
func _style_menu_input(
	input: LineEdit
) -> void:

	var normal_style: StyleBoxFlat = (
		StyleBoxFlat.new()
	)

	normal_style.bg_color = Color(
		0.09,
		0.095,
		0.12,
		1.0
	)

	normal_style.border_width_left = 1
	normal_style.border_width_top = 1
	normal_style.border_width_right = 1
	normal_style.border_width_bottom = 1

	normal_style.border_color = Color(
		0.30,
		0.32,
		0.38,
		1.0
	)

	normal_style.corner_radius_top_left = 8
	normal_style.corner_radius_top_right = 8
	normal_style.corner_radius_bottom_left = 8
	normal_style.corner_radius_bottom_right = 8

	normal_style.content_margin_left = 14
	normal_style.content_margin_right = 14


	var focus_style: StyleBoxFlat = (
		normal_style.duplicate()
	)

	focus_style.border_color = Color(
		0.35,
		0.60,
		1.0,
		1.0
	)


	input.add_theme_stylebox_override(
		"normal",
		normal_style
	)

	input.add_theme_stylebox_override(
		"focus",
		focus_style
	)

	input.add_theme_color_override(
		"font_color",
		Color.WHITE
	)

	input.add_theme_color_override(
		"font_placeholder_color",
		Color(
			0.48,
			0.50,
			0.56,
			1.0
		)
	)
	
	
func _add_menu_section_title(
	parent: VBoxContainer,
	text: String
) -> void:

	var row: HBoxContainer = HBoxContainer.new()

	parent.add_child(
		row
	)

	row.add_theme_constant_override(
		"separation",
		12
	)


	var left_line: HSeparator = HSeparator.new()

	row.add_child(
		left_line
	)

	left_line.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)


	var label: Label = Label.new()

	row.add_child(
		label
	)

	label.text = text

	label.add_theme_font_size_override(
		"font_size",
		13
	)

	label.add_theme_color_override(
		"font_color",
		Color(
			0.56,
			0.59,
			0.68,
			1.0
		)
	)


	var right_line: HSeparator = HSeparator.new()

	row.add_child(
		right_line
	)

	right_line.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)



# 긴 안내는 메뉴 크기에 영향을 주지 않는 스크롤 팝업에 표시한다.
func show_info_popup(text: String) -> void:
	if not is_instance_valid(info_popup):
		info_popup = PopupPanel.new()
		info_popup.exclusive = true
		add_child(info_popup)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#191e2b")
		style.border_color = Color("#465675")
		style.set_border_width_all(1)
		style.set_corner_radius_all(12)
		style.content_margin_left = 20
		style.content_margin_right = 20
		style.content_margin_top = 20
		style.content_margin_bottom = 20
		info_popup.add_theme_stylebox_override("panel", style)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 14)
		info_popup.add_child(box)
		var title := Label.new()
		title.text = "안내"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 24)
		box.add_child(title)
		info_popup_text = RichTextLabel.new()
		info_popup_text.bbcode_enabled = false
		info_popup_text.fit_content = false
		info_popup_text.scroll_active = true
		info_popup_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
		info_popup_text.add_theme_font_size_override("normal_font_size", 16)
		box.add_child(info_popup_text)
		var close_button := Button.new()
		close_button.text = "닫기"
		_style_menu_button(close_button, true)
		close_button.pressed.connect(info_popup.hide)
		box.add_child(close_button)
	info_popup_text.text = text
	info_popup_text.scroll_to_line(0)
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	info_popup.popup_centered(Vector2i(
		int(minf(520, viewport_size.x - 40)),
		int(minf(380, viewport_size.y - 40))
	))


func _add_legend_item(texture: Texture2D, text: String) -> void:
	var item := HBoxContainer.new()
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_constant_override("separation", 6)
	legend_grid.add_child(item)
	var icon := TextureRect.new()
	icon.texture = texture
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(28, 28)
	item.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	item.add_child(label)
