extends Node


const CUSTOM_DIR := "user://custom_maps"
const GENERATED_DIR := "user://generated_maps"


func ensure_folders() -> void:
	var root: DirAccess = DirAccess.open(
		"user://"
	)

	if root == null:
		return

	if not root.dir_exists("custom_maps"):
		root.make_dir("custom_maps")

	if not root.dir_exists("generated_maps"):
		root.make_dir("generated_maps")


func get_custom_path(
	file_name: String
) -> String:

	var clean_name: String = (
		file_name.strip_edges().get_file()
	)

	if clean_name == "":
		return ""

	if not clean_name.to_lower().ends_with(
		".txt"
	):
		clean_name += ".txt"

	return (
		CUSTOM_DIR
		+ "/"
		+ clean_name
	)


func save_generated_maze(
	lines: Array[String]
) -> Dictionary:

	ensure_folders()

	var index: int = 1
	var file_name: String
	var file_path: String


	while true:
		file_name = (
			"generated_"
			+ str(index)
			+ ".txt"
		)

		file_path = (
			GENERATED_DIR
			+ "/"
			+ file_name
		)

		if not FileAccess.file_exists(
			file_path
		):
			break

		index += 1


	var file: FileAccess = FileAccess.open(
		file_path,
		FileAccess.WRITE
	)

	if file == null:
		return {
			"success": false
		}


	for line in lines:
		file.store_line(line)


	file.close()


	return {
		"success": true,
		"file_name": file_name,
		"path": file_path,
		"maze_id": (
			"generated_"
			+ str(index)
		)
	}


func list_txt_files(
	folder_path: String
) -> Array[String]:

	var result: Array[String] = []

	var dir: DirAccess = DirAccess.open(
		folder_path
	)

	if dir == null:
		return result


	dir.list_dir_begin()

	var file_name: String = dir.get_next()

	while file_name != "":
		if (
			not dir.current_is_dir()
			and file_name.to_lower().ends_with(
				".txt"
			)
		):
			result.append(file_name)

		file_name = dir.get_next()

	dir.list_dir_end()

	return result


func get_custom_folder_os_path() -> String:
	return ProjectSettings.globalize_path(
		CUSTOM_DIR
	)
