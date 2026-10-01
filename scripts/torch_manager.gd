extends RefCounted
## 횃불은 TXT 문자를 변경하지 않는 별도 좌표 목록이다.
const MIN_TORCHES: int = 1
const MAX_TORCHES: int = 7
const RELIEF_RADIUS: int = 1
var positions: Array[Vector2i] = []

static func count_for_size(width: int, height: int) -> int:
	# 441칸(21×21) -> 5개. 면적에 비례하며 1~7개로 제한한다.
	return clampi(int(round(float(width * height) * 5.0 / 441.0)), MIN_TORCHES, MAX_TORCHES)

func place(maze_manager, rng: RandomNumberGenerator) -> void:
	positions.clear()
	if maze_manager.maze.is_empty():
		return
	var candidates: Array[Vector2i] = []
	var open_cells: Array[Vector2i] = []
	var height: int = maze_manager.maze.size()
	var width: int = maze_manager.maze[0].size()
	# 벽으로 완전히 분리된 구역은 배치 대상에서 제외한다.
	var queue: Array[Vector2i] = [maze_manager.start_position]
	var reached: Dictionary = {maze_manager.start_position: true}
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		var symbol: String = maze_manager.get_cell(cell)
		if symbol != "#":
			open_cells.append(cell)
		if symbol == ".":
			candidates.append(cell)
		for direction in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + direction
			if maze_manager.is_walkable(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	var desired: int = count_for_size(width, height)
	# 특수 기호를 덮지 않는 일반 통로를 우선 사용한다.
	if candidates.size() < desired:
		for cell in open_cells:
			if not candidates.has(cell):
				candidates.append(cell)
	if candidates.is_empty():
		return
	positions.append(candidates[rng.randi_range(0, candidates.size() - 1)])
	# 이미 놓인 횃불과 가장 먼 후보를 택해 한곳에 몰리지 않도록 한다.
	while positions.size() < mini(desired, candidates.size()):
		var best: Array[Vector2i] = []
		var best_distance: int = -1
		for cell in candidates:
			if positions.has(cell):
				continue
			var distance: int = 2147483647
			for placed in positions:
				distance = mini(distance, absi(cell.x - placed.x) + absi(cell.y - placed.y))
			if distance > best_distance:
				best_distance = distance
				best.clear()
				best.append(cell)
			elif distance == best_distance:
				best.append(cell)
		positions.append(best[rng.randi_range(0, best.size() - 1)])

func is_near(position: Vector2i) -> bool:
	for torch in positions:
		if absi(position.x - torch.x) <= RELIEF_RADIUS and absi(position.y - torch.y) <= RELIEF_RADIUS:
			return true
	return false

func serialize() -> Array:
	var result: Array = []
	for position in positions:
		result.append([position.x, position.y])
	return result

func restore(values: Array, maze_manager) -> void:
	positions.clear()
	for value in values:
		if not value is Array or value.size() != 2:
			continue
		var position: Vector2i = Vector2i(int(value[0]), int(value[1]))
		if maze_manager.is_walkable(position) and not positions.has(position):
			positions.append(position)
		if positions.size() >= MAX_TORCHES:
			break
