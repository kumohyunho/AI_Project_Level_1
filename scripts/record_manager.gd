extends Node

const SAVE_PATH := "user://best_records.json"


func load_records() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}

	var file: FileAccess = FileAccess.open(
		SAVE_PATH,
		FileAccess.READ
	)

	if file == null:
		return {}

	var text: String = file.get_as_text()
	file.close()

	var data: Variant = JSON.parse_string(text)

	if typeof(data) == TYPE_DICTIONARY:
		return data as Dictionary

	return {}


# 기존 기록 형식과 새 기록 형식을 모두 처리
func normalize_records(value: Variant) -> Array[int]:
	var result: Array[int] = []

	# 기존 형식
	# "maze_01": 18
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		result.append(int(value))

	# 새 형식
	# "maze_01": [18, 20, 25]
	elif typeof(value) == TYPE_ARRAY:
		for score in value:
			result.append(int(score))

	result.sort()

	if result.size() > 3:
		result.resize(3)

	return result


func load_top_records(maze_id: String) -> Array[int]:
	var records: Dictionary = load_records()

	if not records.has(maze_id):
		return []

	return normalize_records(records[maze_id])


func load_best_record(maze_id: String) -> int:
	var top_records: Array[int] = load_top_records(maze_id)

	if top_records.is_empty():
		return -1

	return top_records[0]


func save_best_record(
	maze_id: String,
	move_count: int
) -> bool:

	var records: Dictionary = load_records()

	var scores: Array[int] = []

	if records.has(maze_id):
		scores = normalize_records(records[maze_id])

	var old_best := -1

	if not scores.is_empty():
		old_best = scores[0]

	scores.append(move_count)
	scores.sort()

	if scores.size() > 3:
		scores.resize(3)

	records[maze_id] = scores

	var file: FileAccess = FileAccess.open(
		SAVE_PATH,
		FileAccess.WRITE
	)

	if file == null:
		return false

	file.store_string(
		JSON.stringify(records, "\t")
	)

	file.close()

	# 기존 최고 기록보다 좋으면 true
	return old_best == -1 or move_count < old_best
