extends Node


const MAX_ATTEMPTS: int = 60
const BRANCH_COUNT: int = 3
const MIN_ESCAPE_STEPS: int = 30
const MIN_BRANCH_SPAN: int = 3

# T와 R을 합친 최대 함정 개수
const MAX_TOTAL_TRAPS: int = 5

# 실제 화면 격자 기준
const MIN_KEY_DISTANCE: int = 8
const MIN_TRAP_DISTANCE: int = 6

const SPECIAL_PLACEMENT_ATTEMPTS: int = 32

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.RIGHT
]

var _requested_trap_total: int = 2

# =========================
# 미로 생성 진입점
# =========================

func generate_maze(
	width: int = 21,
	height: int = 21
) -> Array[String]:

	width = maxi(width, 15)
	height = maxi(height, 15)

	if width % 2 == 0:
		width += 1

	if height % 2 == 0:
		height += 1

	# 재시도하더라도 이번에 결정한 함정 개수는 유지
	_requested_trap_total = randi_range(2, MAX_TOTAL_TRAPS)

	for attempt in range(MAX_ATTEMPTS):
		var lines: Array[String] = _generate_once(width, height)

		if not lines.is_empty():
			return lines

	return []


func _generate_once(
	width: int,
	height: int
) -> Array[String]:

	var columns: int = int((width - 1) / 2.0)
	var rows: int = int((height - 1) / 2.0)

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

	# 2. 출구 후보와 기준 경로 수집
	var candidates: Array = []
	var longest: int = 0

	for cell in cells:
		if cell == start:
			continue

		# 출구는 사방에 이웃 셀이 있는 위치에서 선택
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

	# 3. 기준 경로와 세 우회 경로 보호
	var protected_cells: Dictionary = {}

	for cell in main_path:
		protected_cells[cell] = true

	if not _add_distributed_loops(
		graph,
		cells,
		main_path,
		exit,
		protected_cells
	):
		return []

	# 4. 출구 입구 수 설정
	var entrance_count: int = randi_range(1, 4)
	var previous: Vector2i = main_path[main_path.size() - 2]

	_set_exit_entrances(
		graph,
		exit,
		previous,
		entrance_count
	)

	# 5. 출구를 거치지 않고 각 구역에 접근하도록 연결
	if not _connect_without_exit(graph, cells, start, exit):
		return []

	if not _make_all_regions_useful(graph, cells, exit):
		return []

	# 6. 최단 이동 거리 검사
	var shortest: Array[Vector2i] = _find_path(
		graph,
		start,
		exit
	)

	if shortest.is_empty():
		return []

	var shortest_steps: int = (shortest.size() - 1) * 2
	var minimum_steps: int = mini(
		MIN_ESCAPE_STEPS,
		width + height - 12
	)

	if shortest_steps < minimum_steps:
		return []

	# 7. 출구 입구 검사
	var entrances: Array = graph[exit]

	if entrances.size() != entrance_count:
		return []

	var forbidden: Dictionary = {}
	forbidden[exit] = true

	for entrance in entrances:
		if _find_path(
			graph,
			start,
			entrance,
			forbidden
		).is_empty():
			return []

	# 8. K·D·T·R 배치
	var special: Dictionary = _place_special_cells(
		graph,
		cells,
		main_path,
		start,
		exit,
		protected_cells
	)

	if special.is_empty():
		return []

	return _to_lines(
		graph,
		cells,
		start,
		exit,
		width,
		height,
		special
	)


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
# 초반·중반·후반 우회 구간
# =========================

func _add_distributed_loops(
	graph: Dictionary,
	cells: Array[Vector2i],
	main_path: Array[Vector2i],
	exit: Vector2i,
	protected_cells: Dictionary
) -> bool:

	var path_indices: Dictionary = {}

	for i in range(main_path.size()):
		path_indices[main_path[i]] = i

	var groups: Array = [[], [], []]

	for cell in cells:
		for direction in [
			Vector2i.RIGHT,
			Vector2i.DOWN
		]:
			var next: Vector2i = cell + direction

			if not graph.has(next):
				continue

			if graph[cell].has(next):
				continue

			var tree_path: Array[Vector2i] = _find_path(
				graph,
				cell,
				next
			)

			if tree_path.has(exit):
				continue

			var left: int = main_path.size()
			var right: int = -1

			for position in tree_path:
				if path_indices.has(position):
					var index: int = int(path_indices[position])
					left = mini(left, index)
					right = maxi(right, index)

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

	for choice in selected:
		_link(graph, choice["a"], choice["b"])

	var used_detour_cells: Dictionary = {}

	for choice in selected:
		var left: int = int(choice["left"])
		var right: int = int(choice["right"])

		var branch_start: Vector2i = main_path[left]
		var branch_end: Vector2i = main_path[right]

		var forbidden: Dictionary = {}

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

		# 우회 경로에 T·R 배치 금지
		for cell in detour:
			protected_cells[cell] = true

		# 서로 다른 우회 구간의 내부 통로 중복 금지
		for i in range(1, detour.size() - 1):
			var position: Vector2i = detour[i]

			if used_detour_cells.has(position):
				return false

			used_detour_cells[position] = true

	return true


# =========================
# 출구 입구 수 설정
# =========================

func _set_exit_entrances(
	graph: Dictionary,
	exit: Vector2i,
	previous: Vector2i,
	required: int
) -> void:

	var others: Array[Vector2i] = []

	for neighbor in _neighbors(graph, exit):
		if neighbor != previous:
			others.append(neighbor)

	others.shuffle()

	var old_neighbors: Array = graph[exit].duplicate()

	for neighbor in old_neighbors:
		graph[neighbor].erase(exit)

	graph[exit] = []

	# 기준 경로의 마지막 연결 유지
	_link(graph, exit, previous)

	for i in range(required - 1):
		_link(graph, exit, others[i])


# =========================
# 출구를 제외한 통로 연결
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
	height: int,
	special: Dictionary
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

	# K·D·T·R 배치
	for cell in special:
		var x: int = cell.x * 2 + 1
		var y: int = cell.y * 2 + 1

		grid[y][x] = special[cell]

	# 시작점과 출구 배치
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
# 한 통로에만 의존하는 구역 보완
# =========================

func _make_all_regions_useful(
	graph: Dictionary,
	cells: Array[Vector2i],
	exit: Vector2i
) -> bool:

	for blocked_cell in cells:
		if blocked_cell == exit:
			continue

		var forbidden: Dictionary = {}
		forbidden[exit] = true
		forbidden[blocked_cell] = true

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

			if reachable.size() == cells.size() - 2:
				break

			var bridges: Array = []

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

	return true


# =========================
# 지정 셀을 제외한 도달 영역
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


# =========================
# K·D·T·R 배치
# =========================

func _place_special_cells(
	graph: Dictionary,
	cells: Array[Vector2i],
	main_path: Array[Vector2i],
	start: Vector2i,
	exit: Vector2i,
	protected_cells: Dictionary
) -> Dictionary:

	if main_path.size() < 14:
		return {}

	var special: Dictionary = {}
	var door_cells: Array[Vector2i] = []

	# =========================
	# 1. 기존 문 배치 유지
	# =========================

	for neighbor in graph[exit]:
		door_cells.append(neighbor)

	if door_cells.is_empty() or door_cells.has(start):
		return {}

	var locked_cells: Dictionary = {}

	for cell in door_cells:
		special[cell] = "D"
		locked_cells[cell] = true

	# 문을 통과하지 않고 탈출할 수 있으면 재생성
	if not _find_path(
		graph,
		start,
		exit,
		locked_cells
	).is_empty():
		return {}

	# =========================
	# 2. 멀리 있는 열쇠 후보 탐색
	# =========================

	var forbidden: Dictionary = locked_cells.duplicate()
	forbidden[exit] = true

	var key_options: Array = []
	var farthest_steps: int = 0

	for cell in cells:
		if cell == start or cell == exit:
			continue

		if special.has(cell):
			continue

		# 시작점과 출구 양쪽에서 최소 8칸 떨어진 위치
		if (
			_tile_distance(start, cell) < MIN_KEY_DISTANCE
			or _tile_distance(exit, cell) < MIN_KEY_DISTANCE
		):
			continue

		# 문 없이 이동 가능한 경로
		var route: Array[Vector2i] = _find_path(
			graph,
			start,
			cell,
			forbidden
		)

		if route.is_empty():
			continue

		var steps: int = (route.size() - 1) * 2

		farthest_steps = maxi(farthest_steps, steps)

		key_options.append({
			"cell": cell,
			"steps": steps
		})

	if key_options.is_empty():
		return {}

	# 실제 이동 거리도 비교적 먼 후보 사용
	var minimum_steps: int = maxi(
		MIN_KEY_DISTANCE,
		int(farthest_steps * 0.60)
	)

	var key_candidates: Array[Vector2i] = []

	for option in key_options:
		if int(option["steps"]) >= minimum_steps:
			key_candidates.append(option["cell"])

	key_candidates.shuffle()

	# D=1이면 K=1, D>=2이면 K=D-1
	var key_count: int = maxi(1, door_cells.size() - 1)

	if key_candidates.size() < key_count:
		return {}

	var key_cells: Array[Vector2i] = []

	for i in range(key_count):
		var cell: Vector2i = key_candidates[i]
		special[cell] = "K"
		key_cells.append(cell)

	# =========================
	# 3. 함정 후보 수집
	# =========================

	var trap_candidates: Array[Vector2i] = []

	for cell in cells:
		if cell == start or cell == exit:
			continue

		if special.has(cell):
			continue

		# 기존 기준 경로와 세 우회 경로 보호
		if protected_cells.has(cell):
			continue

		trap_candidates.append(cell)

	# T와 R을 최소 하나씩 넣을 공간 필요
	if trap_candidates.size() < 2:
		return {}

	var total_traps: int = _requested_trap_total

	# 공간이 부족하면 함정을 줄이지 않고 미로를 재생성
	if trap_candidates.size() < total_traps:
		return {}

	# =========================
	# 4. 간격을 유지하며 T·R 배치
	# =========================

	for attempt in range(SPECIAL_PLACEMENT_ATTEMPTS):
		trap_candidates.shuffle()

		var result: Dictionary = special.duplicate()
		var placed_traps: Array[Vector2i] = []

		# T와 R이 각각 최소 1개가 되도록 분배
		var desired_returns: int = randi_range(
			1,
			total_traps - 1
		)

		var blocked: Dictionary = {}
		blocked[exit] = true

		var return_count: int = 0

		# 먼저 R 배치
		for cell in trap_candidates:
			if return_count >= desired_returns:
				break

			if not _has_trap_spacing(cell, placed_traps):
				continue

			var trial: Dictionary = blocked.duplicate()
			trial[cell] = true

			# R을 피해서도 나머지 구역이 연결되어야 함
			var remaining: Dictionary = _reachable_without(
				graph,
				start,
				trial
			)

			if remaining.size() != cells.size() - trial.size():
				continue

			# 문이 닫히고 R을 피한 상태에서도
			# 모든 열쇠를 획득할 수 있어야 함
			var key_blocked: Dictionary = trial.duplicate()

			for door in door_cells:
				key_blocked[door] = true

			var key_reachable: Dictionary = _reachable_without(
				graph,
				start,
				key_blocked
			)

			var keys_accessible: bool = true

			for key_cell in key_cells:
				if not key_reachable.has(key_cell):
					keys_accessible = false
					break

			if not keys_accessible:
				continue

			result[cell] = "R"
			blocked = trial
			placed_traps.append(cell)
			return_count += 1

		if return_count != desired_returns:
			continue

		# 남은 개수는 T로 배치
		for cell in trap_candidates:
			if placed_traps.size() >= total_traps:
				break

			if result.has(cell):
				continue

			if not _has_trap_spacing(cell, placed_traps):
				continue

			result[cell] = "T"
			placed_traps.append(cell)

		if placed_traps.size() == total_traps:
			return result

	# 필수 개수나 간격을 만족하지 못하면
	# 기존 generate_maze()에서 미로 재생성
	return {}


# 논리 셀 좌표 → 실제 화면 격자 거리
func _tile_distance(
	a: Vector2i,
	b: Vector2i
) -> int:

	return (
		absi(a.x - b.x)
		+ absi(a.y - b.y)
	) * 2


# 종류와 관계없이 모든 함정 사이 간격 검사
func _has_trap_spacing(
	candidate: Vector2i,
	placed: Array[Vector2i]
) -> bool:

	for trap_cell in placed:
		if _tile_distance(candidate, trap_cell) < MIN_TRAP_DISTANCE:
			return false

	return true
