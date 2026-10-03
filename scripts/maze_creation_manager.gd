extends Node


var validator = preload(
	"res://scripts/maze_validator.gd"
).new()

var generator = preload(
	"res://scripts/maze_generator.gd"
).new()

var file_manager = preload(
	"res://scripts/maze_file_manager.gd"
).new()


var maze_registry


func _ready() -> void:
	add_child(validator)
	add_child(generator)
	add_child(file_manager)


func setup(registry) -> void:
	maze_registry = registry

	file_manager.ensure_folders()

	_register_existing_maps()


# =========================
# 사용자 미로 검사
# =========================

func validate_custom_maze(
	file_name: String
) -> Dictionary:

	var path: String = (
		file_manager.get_custom_path(
			file_name
		)
	)

	if path == "":
		return {
			"valid": false,
			"errors": ["파일명을 입력하세요."]
		}


	var result: Dictionary = (
		validator.validate_file(path)
	)

	result["path"] = path


	if result["valid"]:
		var maze_id: String = (
			"custom_"
			+ _base_name(file_name)
		)

		maze_registry.register_maze(
			maze_id,
			path
		)

		maze_registry.select_maze(
			maze_id
		)

		result["maze_id"] = maze_id


	return result


# =========================
# 자동 미로 생성
# =========================

func generate_maze() -> Dictionary:
	var lines: Array[String] = generator.generate_maze(21, 21)

	if lines.is_empty():
		return {
			"success": false,
			"errors": ["미로 생성에 실패했습니다."]
		}

	# 생성된 미로 검사
	var validation: Dictionary = validator.validate_lines(lines)

	if not validation["valid"]:
		return {
			"success": false,
			"errors": validation["errors"]
		}

	# TXT 파일 저장
	var save_result: Dictionary = (
		file_manager.save_generated_maze(lines)
	)

	if not save_result.get("success", false):
		return {
			"success": false,
			"errors": ["생성된 미로 저장에 실패했습니다."]
		}

	# 미로 목록 등록 및 선택
	maze_registry.register_maze(
		save_result["maze_id"],
		save_result["path"]
	)

	maze_registry.select_maze(
		save_result["maze_id"]
	)

	return {
		"success": true,
		"maze_id": save_result["maze_id"],
		"path": save_result["path"],
		"source": "algorithm"
	}


func get_custom_folder_path() -> String:
	return (
		file_manager.get_custom_folder_os_path()
	)


# =========================
# 기존 사용자/생성 미로 등록
# =========================

func _register_existing_maps() -> void:
	# 목록만 등록하고 검증은 선택·시작·이어하기 전에 수행
	for file_name in file_manager.list_txt_files(
		file_manager.CUSTOM_DIR
	):
		maze_registry.register_maze(
			"custom_" + _base_name(file_name),
			file_manager.CUSTOM_DIR + "/" + file_name
		)

	for file_name in file_manager.list_txt_files(
		file_manager.GENERATED_DIR
	):
		var maze_id: String = _base_name(file_name)

		# 미로 선택 팝업과 동일한 ID 규칙 사용
		if not maze_id.begins_with("generated_"):
			maze_id = "generated_" + maze_id

		maze_registry.register_maze(
			maze_id,
			file_manager.GENERATED_DIR + "/" + file_name
		)


func _base_name(
	file_name: String
) -> String:

	var clean: String = file_name.get_file()

	if clean.to_lower().ends_with(".txt"):
		return clean.substr(
			0,
			clean.length() - 4
		)

	return clean
