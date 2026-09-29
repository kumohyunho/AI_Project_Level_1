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


func load_best_record(maze_id: String) -> int:
	var records: Dictionary = load_records()

	if not records.has(maze_id):
		return -1

	return int(records[maze_id])


func save_best_record(
	maze_id: String,
	move_count: int
) -> bool:

	var records: Dictionary = load_records()

	var current_best := -1

	if records.has(maze_id):
		current_best = int(records[maze_id])

	if current_best == -1 or move_count < current_best:
		records[maze_id] = move_count

		var file: FileAccess = FileAccess.open(
			SAVE_PATH,
			FileAccess.WRITE
		)

		if file == null:
			return false

		file.store_string(JSON.stringify(records))
		file.close()

		return true

	return false
