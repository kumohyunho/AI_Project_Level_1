extends Node


signal race_start_requested


const RaceOverlayScript = preload(
	"res://scripts/race_overlay_renderer.gd"
)


const STATUS_MARKER: String = (
	"\n\n[ AI 대전 ]"
)


const CONTROL_HINT: String = (
	"\nAI 대전 : 상대 경로 최대 5개 차단 · Space: 턴 넘기기"
)


var overlay_renderer
var race_button: Button


# =========================================================
# 초기 설정
# =========================================================

func setup(
	ui_manager
) -> void:

	overlay_renderer = (
		RaceOverlayScript.new()
	)

	add_child(
		overlay_renderer
	)

	overlay_renderer.setup(
		ui_manager.maze_renderer
	)

	_create_race_button(
		ui_manager
	)


# =========================================================
# AI 대전 버튼 생성
# =========================================================

func _create_race_button(
	ui_manager
) -> void:

	race_button = Button.new()

	race_button.text = "AI 대전"

	race_button.tooltip_text = (
		"AI와 한 턴씩 이동하며 경쟁합니다."
		+ "\n상대 경로는 최대 5개 유지됩니다. S/E는 제외됩니다.\nSpace: 턴 넘기기"
	)


	var button_row: HBoxContainer = (
		ui_manager.select_button.get_parent()
		as HBoxContainer
	)


	if button_row == null:
		return


	button_row.add_child(
		race_button
	)


	race_button.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)


	ui_manager._style_menu_button(
		race_button,
		true
	)


	race_button.pressed.connect(
		_on_race_button_pressed
	)


func _on_race_button_pressed() -> void:

	race_start_requested.emit()


# =========================================================
# AI 대전 화면 갱신
# =========================================================

func refresh(
	game_manager,
	ui_manager
) -> void:

	# =========================
	# AI 대전이 아닌 경우
	# =========================

	if not game_manager.is_race_mode():

		overlay_renderer.clear()

		_remove_status(
			ui_manager
		)

		_remove_control_hint(
			ui_manager
		)

		return


	# =========================
	# AI 대전 종료
	#
	# 결과 화면에서는
	# 파란/빨간 경로 Overlay 제거
	# =========================

	if game_manager.get_is_finished():

		overlay_renderer.clear()

		_append_status(
			game_manager,
			ui_manager
		)

		_append_control_hint(
			ui_manager
		)

		return


	# =========================
	# AI 대전 진행 중
	# =========================

	overlay_renderer.render_race(
		true,
		game_manager.get_player_race_trail(),
		game_manager.get_ai_trail(),
		game_manager.get_player_position(),
		game_manager.get_ai_position()
	)


	_append_status(
		game_manager,
		ui_manager
	)


	_append_control_hint(
		ui_manager
	)


# =========================================================
# AI 대전 상태 정보
# =========================================================

func _append_status(
	game_manager,
	ui_manager
) -> void:

	if ui_manager.status_label == null:
		return


	var base_text: String = (
		ui_manager.status_label.text
	)


	# 기존 AI 대전 정보 제거
	var marker_index: int = (
		base_text.find(
			STATUS_MARKER
		)
	)


	if marker_index >= 0:
		base_text = base_text.substr(
			0,
			marker_index
		)


	# =========================
	# 초기 BFS 거리
	# =========================

	var player_distance: int = (
		game_manager.get_player_race_distance()
	)

	var ai_distance: int = (
		game_manager.get_ai_race_distance()
	)


	var distance_text: String = ""


	if (
		player_distance >= 0
		and ai_distance >= 0
	):

		if player_distance < ai_distance:

			distance_text = (
				"P가 "
				+ str(
					ai_distance - player_distance
				)
				+ "칸 짧음"
			)

		elif ai_distance < player_distance:

			distance_text = (
				"AI가 "
				+ str(
					player_distance - ai_distance
				)
				+ "칸 짧음"
			)

		else:
			distance_text = "동일"

	else:
		distance_text = "계산 불가"


	# =========================
	# 압축된 AI 대전 정보
	# =========================

	var status: String = (
		STATUS_MARKER
		+ "\n초기 최단거리 : P "
		+ str(player_distance)
		+ " / AI "
		+ str(ai_distance)
		+ " ("
		+ distance_text
		+ ")"
		+ "\nAI 이동 : "
		+ str(
			game_manager.get_ai_move_count()
		)
		+ "회 · 열쇠 : "
		+ str(
			game_manager.get_ai_key_count()
		)
		+ "개"
	)


	# =========================
	# 현재 이벤트 메시지
	# =========================

	var message: String = (
		game_manager.get_message()
	)


	if message != "":
		status += (
			"\n"
			+ message.replace(
				"\n",
				" · "
			)
		)


	ui_manager.set_status_text(
		base_text + status
	)


# =========================================================
# AI 대전 상태 제거
# =========================================================

func _remove_status(
	ui_manager
) -> void:

	if ui_manager.status_label == null:
		return


	var text: String = (
		ui_manager.status_label.text
	)


	var marker_index: int = (
		text.find(
			STATUS_MARKER
		)
	)


	if marker_index >= 0:

		ui_manager.set_status_text(
			text.substr(
				0,
				marker_index
			)
		)


# =========================================================
# 조작 안내 추가
# =========================================================

func _append_control_hint(
	ui_manager
) -> void:

	if ui_manager.controls_label == null:
		return


	if CONTROL_HINT in ui_manager.controls_label.text:
		return


	ui_manager.controls_label.text += (
		CONTROL_HINT
	)


# =========================================================
# 조작 안내 제거
# =========================================================

func _remove_control_hint(
	ui_manager
) -> void:

	if ui_manager.controls_label == null:
		return


	ui_manager.controls_label.text = (
		ui_manager.controls_label.text.replace(
			CONTROL_HINT,
			""
		)
	)
