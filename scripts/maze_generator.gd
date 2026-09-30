extends Node


const MAX_ATTEMPTS: int = 60
const BRANCH_COUNT: int = 3

# 기본 21×21 미로에서 필요한 최소 탈출 이동 수
const MIN_ESCAPE_STEPS: int = 30

# 우회 구간이 너무 짧아지지 않도록 설정
# 논리 셀 사이 3번 이동 = 화면 격자에서 6칸 이동
const MIN_BRANCH_SPAN: int = 3

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.RIGHT
]


func generate_maze(
	width: int = 21,
	height: int = 21
) -> Array[String]:

	# 세 우회 구간을 배치할 공간 확보
	width = maxi(width, 15)
	height = maxi(height, 15)

	if width % 2 == 0:
		width += 1

	if height % 2 == 0:
		height += 1

	for attempt in range(MAX_ATTEMPTS):
		var lines: Array[String] = _generate_once(
			width,
			height
		)

		if not lines.is_empty():
			return lines

	# 조건을 만족하지 못한 결과는 반환하지 않음
	return []


func _generate_once(
	width: int,
	height: int
) -> Array[String]:

	var columns: int = int((width - 1) / 2)
	var rows: int = int((height - 1) / 2)

	# graph[셀] = 연결된 이웃 셀 목록
	var graph: Dictionary = {}
	var cells: Array[Vector2i] = []

	for y in range(rows):
		for x in range(columns):
			var cell := Vector2i(x, y)
			cells.append(cell)
			graph[cell] = []

	var start: Vector2i = cells[
		randi_range(0, cells.size() - 1)
	]

	# 1. 랜덤 DFS로 기본 트리 구성
	_build_tree(graph, start)

	# 2. 출구 후보와 S → E 경로 수집
	var candidates: Array = []
	var longest: int = 0

	for cell in cells:
		if cell == start:
			continue

		# 출구는 사방에 이웃 셀이 있는 위치만 사용
		if (
			cell.x <= 0
			or cell.x >= columns - 1
			or cell.y <= 0
			or cell.y >= rows - 1
		):
			continue

		var route: Array[Vector2i] = _find_path(
			graph,
			start,
			cell
		)

		longest = maxi(longest, route.size())

		candidates.append({
			"exit": cell,
			"path": route
		})

	# 비교적 긴 경로 중에서 랜덤 선택
	var minimum_length: int = maxi(
		14,
		int(longest * 0.70)
	)

	var far_candidates: Array = []

	for candidate in candidates:
		var route: Array = candidate["path"]

		if route.size() >= minimum_length:
			far_candidates.append(candidate)

	if far_candidates.is_empty():
		return []

	var selected: Dictionary = far_candidates[
		randi_range(0, far_candidates.size() - 1)
	]

	var exit: Vector2i = selected["exit"]
	var main_path: Array[Vector2i] = selected["path"]

	# 3. 초반·중반·후반에 독립적인 우회 구간 추가
	if not _add_distributed_loops(graph, cells, main_path, exit):
		return []

	# 4. 출구 입구 수를 정확히 1~4개로 설정
	var entrance_count: int = randi_range(1, 4)
	var previous: Vector2i = main_path[main_path.size() - 2]

	_set_exit_entrances(
		graph,
		exit,
		previous,
		entrance_count
	)

	# 5. E를 거치지 않고도 각 입구에 접근 가능하도록 연결
	if not _connect_without_exit(graph, cells, start, exit):
		return []

	# 막다른 구역과 한 통로에만 의존하는 구역 보완
	if not _make_all_regions_useful(graph, cells, exit):
		return []

	# 연결 보완 후 실제 최단 경로를 다시 검사
	var shortest: Array[Vector2i] = _find_path(
		graph,
		start,
		exit
		)
	
	if shortest.is_empty():
		return []

	# 논리 셀 사이 이동 1회 = 화면 격자 이동 2회
	var shortest_steps: int = (shortest.size() - 1) * 2

	# 작은 미로는 거리 기준을 완화
	var minimum_steps: int = mini(
		MIN_ESCAPE_STEPS,
		width + height - 12
		)

	if shortest_steps < minimum_steps:
		return []

	# 6. 최종 입구 검사
	var entrances: Array = graph[exit]

	if entrances.size() != entrance_count:
		return []

	var forbidden: Dictionary = {}
	forbidden[exit] = true

	for entrance in entrances:
		if _find_path(graph, start, entrance, forbidden).is_empty():
			return []

	return _to_lines(graph, cells, start, exit, width, height)


# =========================
# 랜덤 DFS
# =========================

func _build_tree(
	graph: Dictionary,
	start: Vector2i
) -> void:

	var stack: Array[Vector2i] = [start]
	var visited: Dictionary = {}
	visited[start] = true

	while not stack.is_empty():
		var current: Vector2i = stack.back()
		var candidates: Array[Vector2i] = []

		for next in _neighbors(graph, current):
			if not visited.has(next):
				candidates.append(next)

		if candidates.is_empty():
			stack.pop_back()
			continue

		var next: Vector2i = candidates[
			randi_range(0, candidates.size() - 1)
		]

		_link(graph, current, next)

		visited[next] = true
		stack.append(next)


# =========================
# 초반·중반·후반 우회 구간 구성
# =========================

func _add_distributed_loops(
	graph: Dictionary,
	cells: Array[Vector2i],
	main_path: Array[Vector2i],
	exit: Vector2i
) -> bool:

	var path_indices: Dictionary = {}

	for i in range(main_path.size()):
		path_indices[main_path[i]] = i

	# 각 구간에서 사용할 연결 후보
	var groups: Array = [[], [], []]

	for cell in cells:
		# 같은 연결을 중복 검사하지 않음
		for direction in [
			Vector2i.RIGHT,
			Vector2i.DOWN
		]:
			var next: Vector2i = cell + direction

			if not graph.has(next):
				continue

			if graph[cell].has(next):
				continue

			# 현재는 트리이므로 두 셀 사이 경로는 하나
			var tree_path: Array[Vector2i] = _find_path(
				graph,
				cell,
				next
			)

			# 출구 주변 연결은 중간 우회 구간으로 인정하지 않음
			if tree_path.has(exit):
				continue

			var left: int = main_path.size()
			var right: int = -1

			for position in tree_path:
				if path_indices.has(position):
					var index: int = int(path_indices[position])
					left = mini(left, index)
					right = maxi(right, index)

			# 시작점과 출구 자체는 분기 구간에서 제외
			if left < 1 or right >= main_path.size() - 1:
				continue

			if right - left < MIN_BRANCH_SPAN:
				continue

			var usable: float = float(main_path.size() - 2)

			var left_group: int = int(
				float(left - 1) * BRANCH_COUNT / usable
			)

			var right_group: int = int(
				float(right - 1) * BRANCH_COUNT / usable
			)

			# 하나의 우회 구간은 한 영역 안에서 갈라지고 합쳐져야 함
			if left_group != right_group:
				continue

			groups[left_group].append({
				"a": cell,
				"b": next,
				"left": left,
				"right": right
			})

	var selected: Array = []

	for group in groups:
		if group.is_empty():
			return false

		var choice: Dictionary = group[
			randi_range(0, group.size() - 1)
		]

		selected.append(choice)

	# 각 영역에 연결 하나씩 추가
	for choice in selected:
		_link(graph, choice["a"], choice["b"])

	# 실제 우회 경로가 기준 경로 내부를 공유하지 않는지 검사
	var used_detour_cells: Dictionary = {}

	for choice in selected:
		var left: int = int(choice["left"])
		var right: int = int(choice["right"])

		var branch_start: Vector2i = main_path[left]
		var branch_end: Vector2i = main_path[right]

		var forbidden: Dictionary = {}

		# 분기점·합류점을 제외한 기준 경로는 모두 통과 금지
		for position in main_path:
			if position != branch_start and position != branch_end:
				forbidden[position] = true

		var detour: Array[Vector2i] = _find_path(
			graph,
			branch_start,
			branch_end,
			forbidden
		)

		if detour.size() < 2:
			return false

		# 서로 다른 우회 구간끼리 내부 통로를 공유하지 않음
		for i in range(1, detour.size() - 1):
			var position: Vector2i = detour[i]

			if used_detour_cells.has(position):
				return false

			used_detour_cells[position] = true

	return true


# =========================
# 출구 입구 수: 정확히 1~4개
# =========================

func _set_exit_entrances(
	graph: Dictionary,
	exit: Vector2i,
	previous: Vector2i,
	required: int
) -> void:

	# 기존 기준 경로의 마지막 연결은 유지
	var others: Array[Vector2i] = []

	for neighbor in _neighbors(graph, exit):
		if neighbor != previous:
			others.append(neighbor)

	others.shuffle()

	# 기존 출구 연결 해제
	var old_neighbors: Array = graph[exit].duplicate()

	for neighbor in old_neighbors:
		graph[neighbor].erase(exit)

	graph[exit] = []

	_link(graph, exit, previous)

	for i in range(required - 1):
		_link(graph, exit, others[i])


# =========================
# 출구를 제외한 통로 연결 보완
# =========================

func _connect_without_exit(
	graph: Dictionary,
	cells: Array[Vector2i],
	start: Vector2i,
	exit: Vector2i
) -> bool:

	for attempt in range(cells.size()):
		var reachable: Dictionary = {}
		var queue: Array[Vector2i] = [start]
		var head: int = 0

		reachable[start] = true

		while head < queue.size():
			var current: Vector2i = queue[head]
			head += 1

			for next in graph[current]:
				if next == exit or reachable.has(next):
					continue

				reachable[next] = true
				queue.append(next)

		if reachable.size() == cells.size() - 1:
			return true

		var bridges: Array = []

		for cell in reachable:
			for next in _neighbors(graph, cell):
				if next == exit or reachable.has(next):
					continue

				bridges.append([cell, next])

		if bridges.is_empty():
			return false

		var bridge: Array = bridges[
			randi_range(0, bridges.size() - 1)
		]

		_link(graph, bridge[0], bridge[1])

	return false


# =========================
# BFS 경로 탐색
# =========================

func _find_path(
	graph: Dictionary,
	start: Vector2i,
	goal: Vector2i,
	forbidden: Dictionary = {}
) -> Array[Vector2i]:

	var queue: Array[Vector2i] = [start]
	var parents: Dictionary = {}
	var head: int = 0

	parents[start] = start

	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1

		if current == goal:
			var path: Array[Vector2i] = []

			while current != start:
				path.append(current)
				current = parents[current]

			path.append(start)
			path.reverse()

			return path

		for next in graph[current]:
			if forbidden.has(next) or parents.has(next):
				continue

			parents[next] = current
			queue.append(next)

	return []


# =========================
# 격자상 이웃 셀
# =========================

func _neighbors(
	graph: Dictionary,
	cell: Vector2i
) -> Array[Vector2i]:

	var result: Array[Vector2i] = []

	for direction in DIRECTIONS:
		var next: Vector2i = cell + direction

		if graph.has(next):
			result.append(next)

	return result


# =========================
# 양방향 통로 연결
# =========================

func _link(
	graph: Dictionary,
	a: Vector2i,
	b: Vector2i
) -> void:

	if not graph[a].has(b):
		graph[a].append(b)
		graph[b].append(a)


# =========================
# 논리 그래프 → 미로 TXT
# =========================

func _to_lines(
	graph: Dictionary,
	cells: Array[Vector2i],
	start: Vector2i,
	exit: Vector2i,
	width: int,
	height: int
) -> Array[String]:

	var grid: Array = []

	for y in range(height):
		var row: Array = []

		for x in range(width):
			row.append("#")

		grid.append(row)

	for cell in cells:
		var tile := Vector2i(
			cell.x * 2 + 1,
			cell.y * 2 + 1
		)

		grid[tile.y][tile.x] = "."

		for neighbor in graph[cell]:
			var direction: Vector2i = neighbor - cell
			var passage: Vector2i = tile + direction

			grid[passage.y][passage.x] = "."

	grid[start.y * 2 + 1][start.x * 2 + 1] = "S"
	grid[exit.y * 2 + 1][exit.x * 2 + 1] = "E"

	var lines: Array[String] = []

	for row in grid:
		var line: String = ""

		for cell in row:
			line += str(cell)

		lines.append(line)

	return lines


# =========================
# 모든 구역을 대체 경로로 활용할 수 있도록 연결
# =========================

func _make_all_regions_useful(
	graph: Dictionary,
	cells: Array[Vector2i],
	exit: Vector2i
) -> bool:

	# 출구를 제외하고 각 셀을 하나씩 막아 본다.
	for blocked_cell in cells:
		if blocked_cell == exit:
			continue

		var forbidden: Dictionary = {}
		forbidden[exit] = true
		forbidden[blocked_cell] = true

		# 막지 않은 셀 하나를 탐색 시작점으로 사용
		var root := Vector2i(-1, -1)

		for cell in cells:
			if not forbidden.has(cell):
				root = cell
				break

		if root == Vector2i(-1, -1):
			return false

		while true:
			var reachable: Dictionary = _reachable_without(
				graph,
				root,
				forbidden
			)

			# 출구와 검사 중인 셀을 제외한 나머지가 모두 연결됨
			if reachable.size() == cells.size() - 2:
				break

			var bridges: Array = []

			# 연결된 영역과 분리된 영역 사이의 벽을 찾는다.
			for cell in reachable:
				for next in _neighbors(graph, cell):
					if forbidden.has(next):
						continue

					if reachable.has(next):
						continue

					bridges.append([cell, next])

			if bridges.is_empty():
				return false

			var selected: Array = bridges[
				randi_range(0, bridges.size() - 1)
			]

			_link(graph, selected[0], selected[1])

			# 매번 도달 가능한 영역이 커지므로
			# 같은 상태에서 계속 반복하지 않는다.

	return true


# =========================
# 지정된 셀을 제외한 도달 영역 탐색
# =========================

func _reachable_without(
	graph: Dictionary,
	start: Vector2i,
	forbidden: Dictionary
) -> Dictionary:

	var reachable: Dictionary = {}

	if forbidden.has(start):
		return reachable

	var queue: Array[Vector2i] = [start]
	var head: int = 0

	reachable[start] = true

	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1

		for next in graph[current]:
			if forbidden.has(next):
				continue

			if reachable.has(next):
				continue

			reachable[next] = true
			queue.append(next)

	return reachable
