extends Node


const PENALTY_TRAP_COUNT: int = 3
const RESET_TRAP_COUNT: int = 2


func generate_maze(
	width: int = 21,
	height: int = 21
) -> Array[String]:

	width = max(width, 11)
	height = max(height, 11)

	# 미로 생성 알고리즘을 위해 홀수 크기로 맞춤
	if width % 2 == 0:
		width += 1

	if height % 2 == 0:
		height += 1


	var grid: Array = []

	for y in range(height):
		var row: Array = []

		for x in range(width):
			row.append("#")

		grid.append(row)


	var start := Vector2i(1, 1)
	var exit := Vector2i(
		width - 2,
		height - 2
	)


	# =========================
	# DFS 미로 생성
	# =========================

	grid[start.y][start.x] = "."

	var stack: Array[Vector2i] = [
		start
	]


	while not stack.is_empty():
		var current: Vector2i = (
			stack[stack.size() - 1]
		)

		var directions: Array[Vector2i] = [
			Vector2i(2, 0),
			Vector2i(-2, 0),
			Vector2i(0, 2),
			Vector2i(0, -2)
		]

		directions.shuffle()

		var moved: bool = false


		for direction in directions:
			var next: Vector2i = (
				current + direction
			)

			if (
				next.x <= 0
				or next.x >= width - 1
				or next.y <= 0
				or next.y >= height - 1
			):
				continue


			if grid[next.y][next.x] != "#":
				continue


			var between := Vector2i(
				current.x
				+ int(direction.x / 2),

				current.y
				+ int(direction.y / 2)
			)


			grid[between.y][between.x] = "."
			grid[next.y][next.x] = "."

			stack.append(next)

			moved = true
			break


		if not moved:
			stack.pop_back()


	# =========================
	# S → E 정답 경로 찾기
	# =========================

	var solution_path: Array[Vector2i] = (
		_find_path(
			grid,
			start,
			exit
		)
	)


	if solution_path.is_empty():
		return []


	# =========================
	# K / D 배치
	# =========================

	_place_key_and_door(
		grid,
		solution_path
	)


	# =========================
	# T / R 배치
	# =========================

	_place_traps(
		grid,
		solution_path,
		start,
		exit
	)


	# 마지막에 시작 / 출구 설정
	grid[start.y][start.x] = "S"
	grid[exit.y][exit.x] = "E"


	return _grid_to_lines(
		grid
	)


# =========================
# K / D 배치
# =========================

func _place_key_and_door(
	grid: Array,
	solution_path: Array[Vector2i]
) -> void:

	if solution_path.size() < 7:
		return


	# 정답 경로 약 30% 위치에 열쇠
	var key_index: int = clampi(
		int(solution_path.size() * 0.30),
		2,
		solution_path.size() - 4
	)


	# 정답 경로 약 75% 위치에 문
	var door_index: int = clampi(
		int(solution_path.size() * 0.75),
		key_index + 2,
		solution_path.size() - 2
	)


	var key_position: Vector2i = (
		solution_path[key_index]
	)

	var door_position: Vector2i = (
		solution_path[door_index]
	)


	grid[key_position.y][key_position.x] = "K"

	grid[door_position.y][door_position.x] = "D"


# =========================
# T / R 함정 배치
# =========================

func _place_traps(
	grid: Array,
	solution_path: Array[Vector2i],
	start: Vector2i,
	exit: Vector2i
) -> void:

	var path_cells: Dictionary = {}

	for i in range(solution_path.size()):
		path_cells[solution_path[i]] = i


	var candidates: Array[Vector2i] = []


	# =========================
	# 정답 경로의 초중반만 사용
	# =========================

	var start_index: int = max(
		2,
		int(solution_path.size() * 0.10)
	)

	var end_index: int = min(
		solution_path.size() - 2,
		int(solution_path.size() * 0.65)
	)


	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]


	# =========================
	# 정답 경로 옆의 샛길 입구 탐색
	# =========================

	for i in range(
		start_index,
		end_index
	):
		var path_position: Vector2i = (
			solution_path[i]
		)


		for direction in directions:
			var candidate: Vector2i = (
				path_position + direction
			)


			if not _is_inside(
				grid,
				candidate
			):
				continue


			# 통로만 사용
			if grid[candidate.y][candidate.x] != ".":
				continue


			# 정답 경로 자체에는 함정을 두지 않음
			if path_cells.has(candidate):
				continue


			# 시작점 근처 제외
			if _manhattan_distance(
				candidate,
				start
			) <= 2:
				continue


			# 출구 근처 제외
			if _manhattan_distance(
				candidate,
				exit
			) <= 3:
				continue


			if not candidates.has(candidate):
				candidates.append(
					candidate
				)


	candidates.shuffle()


	var candidate_index: int = 0


	# =========================
	# T 배치
	# =========================

	for i in range(
		PENALTY_TRAP_COUNT
	):
		if candidate_index >= candidates.size():
			break


		var position: Vector2i = (
			candidates[candidate_index]
		)

		grid[position.y][position.x] = "T"

		candidate_index += 1


	# =========================
	# R 배치
	# =========================

	for i in range(
		RESET_TRAP_COUNT
	):
		if candidate_index >= candidates.size():
			break


		var position: Vector2i = (
			candidates[candidate_index]
		)

		grid[position.y][position.x] = "R"

		candidate_index += 1


# =========================
# 기본 경로 탐색
# =========================

func _find_path(
	grid: Array,
	start: Vector2i,
	exit: Vector2i
) -> Array[Vector2i]:

	var queue: Array[Vector2i] = []
	var visited: Dictionary = {}
	var parent: Dictionary = {}


	queue.append(start)
	visited[start] = true


	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]


	while not queue.is_empty():
		var current: Vector2i = (
			queue.pop_front()
		)


		if current == exit:
			return _reconstruct_path(
				parent,
				start,
				exit
			)


		for direction in directions:
			var next: Vector2i = (
				current + direction
			)


			if (
				next.y < 0
				or next.y >= grid.size()
			):
				continue


			if (
				next.x < 0
				or next.x >= grid[next.y].size()
			):
				continue


			if grid[next.y][next.x] == "#":
				continue


			if visited.has(next):
				continue


			visited[next] = true
			parent[next] = current

			queue.append(next)


	return []


# =========================
# 경로 복원
# =========================

func _reconstruct_path(
	parent: Dictionary,
	start: Vector2i,
	exit: Vector2i
) -> Array[Vector2i]:

	var path: Array[Vector2i] = []

	var current: Vector2i = exit


	while true:
		path.push_front(current)

		if current == start:
			break


		if not parent.has(current):
			return []


		var previous: Vector2i = (
			parent[current]
		)

		current = previous


	return path


# =========================
# 거리 계산
# =========================

func _manhattan_distance(
	a: Vector2i,
	b: Vector2i
) -> int:

	return (
		abs(a.x - b.x)
		+ abs(a.y - b.y)
	)


# =========================
# Grid → TXT
# =========================

func _grid_to_lines(
	grid: Array
) -> Array[String]:

	var lines: Array[String] = []


	for y in range(grid.size()):
		var line: String = ""

		for x in range(grid[y].size()):
			line += str(
				grid[y][x]
			)

		lines.append(line)


	return lines

func _is_inside(
	grid: Array,
	position: Vector2i
) -> bool:

	if position.y < 0:
		return false

	if position.y >= grid.size():
		return false

	if position.x < 0:
		return false

	if position.x >= grid[position.y].size():
		return false

	return true
