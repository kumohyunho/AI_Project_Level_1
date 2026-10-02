extends Node


const MIN_SIZE: int = 10

const ALLOWED_CELLS: Array[String] = [
	"#",
	".",
	"S",
	"E",
	"K",
	"D",
	"T",
	"R"
]


func validate_file(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {
			"valid": false,
			"errors": ["미로 파일을 찾을 수 없습니다."],
			"width": 0,
			"height": 0
		}

	var file: FileAccess = FileAccess.open(
		file_path,
		FileAccess.READ
	)

	if file == null:
		return {
			"valid": false,
			"errors": ["미로 파일을 열 수 없습니다."],
			"width": 0,
			"height": 0
		}

	var text: String = file.get_as_text()
	file.close()

	text = text.replace("\r", "")

	var raw_lines: PackedStringArray = text.split(
		"\n",
		true
	)

	# 파일 끝의 빈 행은 모두 제거 (중간의 빈 행은 검사 오류 유지)
	while (
		raw_lines.size() > 0
		and raw_lines[raw_lines.size() - 1] == ""
	):
		raw_lines.remove_at(
			raw_lines.size() - 1
		)

	var lines: Array[String] = []

	for line in raw_lines:
		lines.append(line)

	return validate_lines(lines)


func validate_lines(
	lines: Array[String]
) -> Dictionary:

	var errors: Array[String] = []

	if lines.is_empty():
		errors.append("미로 내용이 없습니다.")

		return {
			"valid": false,
			"errors": errors,
			"width": 0,
			"height": 0
		}


	var height: int = lines.size()
	var width: int = lines[0].length()

	if height < MIN_SIZE:
		errors.append(
			"미로 높이는 최소 10칸 이상이어야 합니다."
		)

	if width < MIN_SIZE:
		errors.append(
			"미로 너비는 최소 10칸 이상이어야 합니다."
		)


	var start_count: int = 0
	var exit_count: int = 0

	var start_position := Vector2i.ZERO
	var exit_position := Vector2i.ZERO


	for y in range(height):
		var line: String = lines[y]

		if line.length() != width:
			errors.append(
				"모든 행의 길이가 같아야 합니다. "
				+ str(y + 1)
				+ "번째 행을 확인하세요."
			)

		for x in range(line.length()):
			var cell: String = line[x]

			if not ALLOWED_CELLS.has(cell):
				errors.append(
					"허용되지 않은 문자: "
					+ cell
					+ " ("
					+ str(x)
					+ ", "
					+ str(y)
					+ ")"
				)

			if cell == "S":
				start_count += 1
				start_position = Vector2i(x, y)

			elif cell == "E":
				exit_count += 1
				exit_position = Vector2i(x, y)


	if start_count != 1:
		errors.append(
			"시작 위치 S는 정확히 1개여야 합니다."
		)

	if exit_count != 1:
		errors.append(
			"출구 E는 정확히 1개여야 합니다."
		)


	# 기본 구조가 정상일 때만 경로 검사
	if errors.is_empty():
		if not _has_valid_path(
			lines,
			start_position,
			exit_position
		):
			errors.append(
				"S에서 E까지 이동 가능한 경로가 없습니다."
			)


	return {
		"valid": errors.is_empty(),
		"errors": errors,
		"width": width,
		"height": height
	}


# =========================
# 실제 탈출 가능 여부 검사
# =========================

func _has_valid_path(
	lines: Array[String],
	start_position: Vector2i,
	exit_position: Vector2i
) -> bool:
	var maze = preload("res://scripts/maze_manager.gd").new()
	var solver = preload("res://scripts/bfs_solver.gd").new()
	maze.start_position = start_position
	maze.exit_position = exit_position
	for line in lines:
		var row: Array = []
		for cell in line:
			row.append(cell)
		maze.maze.append(row)
	var found: bool = not solver.find_path(maze, start_position, 0).is_empty()
	solver.free()
	maze.free()
	return found
