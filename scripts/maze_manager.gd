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
	
func find_path_bfs() -> Array[Vector2i]:
	var queue: Array[Vector2i] = []
	var visited: Dictionary = {}
	var parent: Dictionary = {}

	queue.append(start_position)
	visited[start_position] = true

	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]

	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()

		if current == exit_position:
			return reconstruct_path(parent)

		for direction in directions:
			var next: Vector2i = current + direction

			if is_walkable(next) and not visited.has(next):
				visited[next] = true
				parent[next] = current
				queue.append(next)

	return []
	
func reconstruct_path(parent: Dictionary) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var current: Vector2i = exit_position

	while current != start_position:
		path.push_front(current)

		if not parent.has(current):
			return []

		current = parent[current]

	path.push_front(start_position)

	return path
