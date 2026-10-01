extends Node


# =========================================================
# 연속 스테이지 모드
#
# - 현재 등록된 generated_* 미로 중 3개를 무작위 선택
# - 중복 없이 선택
# - 전체 런의 제한 시간은 60초이며 스테이지 전환 시 유지
# =========================================================

const STAGE_COUNT: int = 3

var active: bool = false
var current_index: int = 0
var stage_ids: Array[String] = []
var last_error: String = ""


# =========================================================
# 연속 스테이지 새로 시작
# =========================================================

func start_run(game_manager) -> bool:

	active = false
	current_index = 0
	stage_ids.clear()
	last_error = ""

	var candidates: Array[String] = (
		game_manager.maze_registry.get_generated_ids()
	)

	if candidates.size() < STAGE_COUNT:
		last_error = (
			"연속 스테이지 모드에는 생성된 미로가 최소 "
			+ str(STAGE_COUNT)
			+ "개 필요합니다.\n현재 생성된 미로: "
			+ str(candidates.size())
			+ "개"
		)
		return false

	# -----------------------------------------------------
	# Fisher-Yates Shuffle
	# -----------------------------------------------------
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()

	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var temp: String = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = temp

	# -----------------------------------------------------
	# 앞에서 3개를 중복 없이 선택
	# -----------------------------------------------------
	for i: int in range(STAGE_COUNT):
		stage_ids.append(candidates[i])

	if not game_manager.maze_registry.select_maze(stage_ids[0]):
		last_error = "첫 번째 연속 스테이지 미로를 선택할 수 없습니다."
		stage_ids.clear()
		return false

	active = true

	print(
		"연속 스테이지 무작위 선택: ",
		stage_ids
	)

	return true


# =========================================================
# 저장 데이터에서 연속 스테이지 복원
# =========================================================

func restore_run(
	game_manager,
	data: Dictionary,
	current_maze_id: String
) -> bool:

	active = false
	current_index = 0
	stage_ids.clear()
	last_error = ""

	if data.is_empty():
		last_error = "저장된 연속 스테이지 정보가 없습니다."
		return false

	var saved_ids = data.get("stage_ids", [])

	if not (saved_ids is Array):
		last_error = "저장된 스테이지 목록 형식이 올바르지 않습니다."
		return false

	for value in saved_ids:
		var maze_id: String = str(value)

		if maze_id == "":
			continue

		if not game_manager.maze_registry.has_maze(maze_id):
			last_error = (
				"저장된 스테이지를 찾을 수 없습니다: "
				+ maze_id
			)
			return false

		if stage_ids.has(maze_id):
			last_error = "저장된 연속 스테이지 목록에 중복 미로가 있습니다."
			return false

		stage_ids.append(maze_id)

	if stage_ids.size() != STAGE_COUNT:
		last_error = (
			"저장된 연속 스테이지 수가 올바르지 않습니다."
		)
		return false

	var saved_index: int = int(
		data.get(
			"current_index",
			stage_ids.find(current_maze_id)
		)
	)

	if saved_index < 0 or saved_index >= stage_ids.size():
		saved_index = stage_ids.find(current_maze_id)

	if saved_index < 0:
		last_error = "현재 미로가 저장된 연속 스테이지 목록에 없습니다."
		return false

	current_index = saved_index

	if stage_ids[current_index] != current_maze_id:
		var actual_index: int = stage_ids.find(current_maze_id)

		if actual_index < 0:
			last_error = "현재 미로와 저장된 스테이지 정보가 일치하지 않습니다."
			return false

		current_index = actual_index

	active = true

	return true


# =========================================================
# 저장용 직렬화
# =========================================================

func serialize() -> Dictionary:

	return {
		"active": active,
		"current_index": current_index,
		"stage_ids": stage_ids.duplicate()
	}


# =========================================================
# 다음 스테이지 존재 여부
# =========================================================

func has_next_stage() -> bool:

	if not active:
		return false

	return (
		current_index + 1
		< stage_ids.size()
	)


# =========================================================
# 다음 스테이지 선택
# =========================================================

func advance_stage(game_manager) -> bool:

	if not has_next_stage():
		return false

	current_index += 1

	return (
		game_manager.maze_registry.select_maze(
			stage_ids[current_index]
		)
	)


# =========================================================
# 연속 스테이지 완료 / 취소
# =========================================================

func finish_run() -> void:
	active = false


func stop_run() -> void:
	active = false
	current_index = 0
	stage_ids.clear()


# =========================================================
# 현재 진행 정보
# =========================================================

func get_stage_number() -> int:
	return current_index + 1


func get_total_stages() -> int:
	return stage_ids.size() if not stage_ids.is_empty() else STAGE_COUNT


func get_current_stage_id() -> String:

	if current_index < 0:
		return ""

	if current_index >= stage_ids.size():
		return ""

	return stage_ids[current_index]


func get_stage_ids() -> Array[String]:
	return stage_ids.duplicate()


func get_stage_sequence_text() -> String:

	if stage_ids.is_empty():
		return ""

	var text: String = ""

	for i: int in range(stage_ids.size()):
		if i > 0:
			text += " → "

		text += stage_ids[i]

	return text


func get_last_error() -> String:
	return last_error
