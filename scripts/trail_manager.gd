extends RefCounted


# =========================================================
# 한 참가자가 유지할 수 있는 최대 경로 벽 개수
# =========================================================

const MAX_TRAIL_WALLS: int = 5


var player_trail: Array[Vector2i] = []
var ai_trail: Array[Vector2i] = []

var _player_lookup: Dictionary = {}
var _ai_lookup: Dictionary = {}


# =========================================================
# 초기화
# =========================================================

func reset() -> void:

	player_trail.clear()
	ai_trail.clear()

	_player_lookup.clear()
	_ai_lookup.clear()


# =========================================================
# 플레이어 이동 기록
# =========================================================

func record_player_move(
	origin: Vector2i,
	entered_position: Vector2i,
	final_position: Vector2i,
	start_position: Vector2i,
	exit_position: Vector2i
) -> void:

	_add_player(
		origin,
		start_position,
		exit_position
	)


	# R 함정처럼
	# 밟은 위치와 최종 위치가 다를 경우
	if final_position != entered_position:

		_add_player(
			entered_position,
			start_position,
			exit_position
		)


# =========================================================
# AI 이동 기록
# =========================================================

func record_ai_move(
	origin: Vector2i,
	entered_position: Vector2i,
	final_position: Vector2i,
	start_position: Vector2i,
	exit_position: Vector2i
) -> void:

	_add_ai(
		origin,
		start_position,
		exit_position
	)


	if final_position != entered_position:

		_add_ai(
			entered_position,
			start_position,
			exit_position
		)


# =========================================================
# 플레이어 이동 가능 여부
#
# AI의 최근 5개 경로 벽만 차단
# =========================================================

func is_blocked_for_player(
	position: Vector2i,
	start_position: Vector2i,
	exit_position: Vector2i
) -> bool:

	if position == start_position:
		return false

	if position == exit_position:
		return false

	return _ai_lookup.has(
		position
	)


# =========================================================
# AI 이동 가능 여부
#
# 플레이어의 최근 5개 경로 벽만 차단
# =========================================================

func is_blocked_for_ai(
	position: Vector2i,
	start_position: Vector2i,
	exit_position: Vector2i
) -> bool:

	if position == start_position:
		return false

	if position == exit_position:
		return false

	return _player_lookup.has(
		position
	)


# =========================================================
# 플레이어 경로 반환
# =========================================================

func get_player_trail() -> Array[Vector2i]:

	return player_trail.duplicate()


# =========================================================
# AI 경로 반환
# =========================================================

func get_ai_trail() -> Array[Vector2i]:

	return ai_trail.duplicate()


# =========================================================
# 플레이어 경로 벽 추가
# =========================================================

func _add_player(
	position: Vector2i,
	start_position: Vector2i,
	exit_position: Vector2i
) -> void:

	# 시작점은 벽으로 만들지 않음
	if position == start_position:
		return

	# 출구도 벽으로 만들지 않음
	if position == exit_position:
		return

	# 이미 존재하는 벽이면 중복 추가하지 않음
	if _player_lookup.has(
		position
	):
		return


	_player_lookup[position] = true

	player_trail.append(
		position
	)


	# =====================================================
	# 최대 5개 초과
	#
	# 가장 오래된 경로 벽 제거
	# =====================================================

	if player_trail.size() > MAX_TRAIL_WALLS:

		var removed_position: Vector2i = (
			player_trail[0]
		)

		player_trail.remove_at(
			0
		)

		_player_lookup.erase(
			removed_position
		)


# =========================================================
# AI 경로 벽 추가
# =========================================================

func _add_ai(
	position: Vector2i,
	start_position: Vector2i,
	exit_position: Vector2i
) -> void:

	if position == start_position:
		return

	if position == exit_position:
		return

	if _ai_lookup.has(
		position
	):
		return


	_ai_lookup[position] = true

	ai_trail.append(
		position
	)


	# =====================================================
	# 최대 5개 초과
	#
	# 가장 오래된 AI 경로 벽 제거
	# =====================================================

	if ai_trail.size() > MAX_TRAIL_WALLS:

		var removed_position: Vector2i = (
			ai_trail[0]
		)

		ai_trail.remove_at(
			0
		)

		_ai_lookup.erase(
			removed_position
		)
