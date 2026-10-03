extends RefCounted


const MazeManagerScript = preload(
	"res://scripts/maze_manager.gd"
)

const BFSSolverScript = preload(
	"res://scripts/bfs_solver.gd"
)


const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.RIGHT
]


# =========================================================
# 기존 BFS를 재사용하면서 상대의 지나온 길을 임시 벽으로 처리
# =========================================================

func find_path(
	maze_manager,
	start_position: Vector2i,
	key_count: int,
	blocked_positions: Array[Vector2i],
	reset_position: Vector2i = Vector2i(-1, -1)
) -> Array[Vector2i]:

	if maze_manager == null:
		return []

	if maze_manager.maze.is_empty():
		return []


	var temporary_maze = (
		MazeManagerScript.new()
	)

	temporary_maze.maze = (
		maze_manager.maze.duplicate(
			true
		)
	)


	# R 함정은 각 참가자의 시작 위치로 되돌아가도록 한다.
	if _is_inside(
		temporary_maze.maze,
		reset_position
	):
		temporary_maze.start_position = (
			reset_position
		)
	else:
		temporary_maze.start_position = (
			maze_manager.start_position
		)


	temporary_maze.exit_position = (
		maze_manager.exit_position
	)


	for position: Vector2i in blocked_positions:

		if position == start_position:
			continue

		if position == temporary_maze.exit_position:
			continue

		if not _is_inside(
			temporary_maze.maze,
			position
		):
			continue

		temporary_maze.set_cell(
			position,
			"#"
		)


	var solver = (
		BFSSolverScript.new()
	)


	var path: Array[Vector2i] = (
		solver.find_path(
			temporary_maze,
			start_position,
			maxi(
				key_count,
				0
			)
		)
	)


	solver.free()
	temporary_maze.free()

	return path


# =========================================================
# 상대의 지나온 길 때문에 물리적으로 출구가 완전히 막혔는지 검사
#
# K/D 상태는 무시하고 벽(#)과 상대 경로만 검사한다.
# 따라서 상대가 아직 열지 않은 D 때문에 너무 일찍 패배 처리되는 일을 막는다.
# =========================================================

func has_geometric_path(
	maze_manager,
	start_position: Vector2i,
	blocked_positions: Array[Vector2i]
) -> bool:

	if maze_manager == null:
		return false

	if not _is_inside(
		maze_manager.maze,
		start_position
	):
		return false


	var blocked_lookup: Dictionary = {}

	for position: Vector2i in blocked_positions:
		if position == start_position:
			continue

		if position == maze_manager.exit_position:
			continue

		blocked_lookup[position] = true


	var queue: Array[Vector2i] = [
		start_position
	]

	var head: int = 0

	var visited: Dictionary = {
		start_position: true
	}


	while head < queue.size():

		var current: Vector2i = (
			queue[head]
		)

		head += 1


		if current == maze_manager.exit_position:
			return true


		for direction: Vector2i in DIRECTIONS:

			var next_position: Vector2i = (
				current + direction
			)


			if not _is_inside(
				maze_manager.maze,
				next_position
			):
				continue


			if blocked_lookup.has(
				next_position
			):
				continue


			if str(
				maze_manager.maze[
					next_position.y
				][
					next_position.x
				]
			) == "#":
				continue


			if visited.has(
				next_position
			):
				continue


			visited[next_position] = true
			queue.append(next_position)


	return false


func _is_inside(
	maze: Array,
	position: Vector2i
) -> bool:

	if position.y < 0:
		return false

	if position.y >= maze.size():
		return false

	if position.x < 0:
		return false

	if position.x >= maze[position.y].size():
		return false

	return true
