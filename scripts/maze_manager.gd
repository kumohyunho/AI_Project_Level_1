extends Node

var maze: Array = []
var start_position := Vector2i.ZERO
var exit_position := Vector2i.ZERO

func load_maze(file_path: String) -> void:
	var file := FileAccess.open(file_path, FileAccess.READ)

	if file == null:
		print("미로 파일을 열 수 없습니다.")
		return

	maze.clear()

	var y := 0

	while not file.eof_reached():
		var line := file.get_line()

		if line.is_empty():
			continue

		var row: Array = []

		for x in range(line.length()):
			var cell := line[x]
			row.append(cell)

			if cell == "S":
				start_position = Vector2i(x, y)

			elif cell == "E":
				exit_position = Vector2i(x, y)

		maze.append(row)
		y += 1

	file.close()

	print("미로 불러오기 완료")
	print("시작 위치: ", start_position)
	print("출구 위치: ", exit_position)
	
	
func get_maze_text() -> String:
	var result := ""

	for row in maze:
		for cell in row:
			result += cell

		result += "\n"

	return result	


func is_walkable(position: Vector2i) -> bool:
	if position.y < 0 or position.y >= maze.size():
		return false

	if position.x < 0 or position.x >= maze[position.y].size():
		return false

	return maze[position.y][position.x] != "#"
