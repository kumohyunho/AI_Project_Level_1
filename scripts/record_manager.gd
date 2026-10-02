extends Node

# 예전 혼합 기록(best_records.json)은 보존한다.
const SAVE_PATH := "user://best_records_v2.json"
const RANKED_MODES: Array[String] = ["normal", "fog", "stress", "fog+stress"]

func load_records() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	return data if data is Dictionary else {}

func normalize_records(value: Variant) -> Array[int]:
	var result: Array[int] = []
	if value is Array:
		for score in value:
			if (score is int or score is float) and is_finite(float(score)) and float(score) >= 0:
				result.append(int(score))
	result.sort()
	if result.size() > 3:
		result.resize(3)
	return result

func load_top_records(maze_id: String, mode: String = "normal") -> Array[int]:
	if mode not in RANKED_MODES:
		return []
	var records: Dictionary = load_records()
	var maze_records = records.get(maze_id, {})
	if not (maze_records is Dictionary):
		return []
	return normalize_records(maze_records.get(mode, []))

func load_best_record(maze_id: String, mode: String = "normal") -> int:
	var scores: Array[int] = load_top_records(maze_id, mode)
	return -1 if scores.is_empty() else scores[0]

func save_best_record(maze_id: String, move_count: int, mode: String = "normal") -> bool:
	if mode not in RANKED_MODES or move_count < 0:
		return false
	var records: Dictionary = load_records()
	var maze_records = records.get(maze_id, {})
	if not (maze_records is Dictionary):
		maze_records = {}
	var scores: Array[int] = normalize_records(maze_records.get(mode, []))
	var old_best: int = -1 if scores.is_empty() else scores[0]
	scores.append(move_count)
	scores.sort()
	if scores.size() > 3:
		scores.resize(3)
	maze_records[mode] = scores
	records[maze_id] = maze_records
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(records, "\t"))
	file.close()
	return old_best == -1 or move_count < old_best
