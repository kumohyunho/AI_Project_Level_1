extends RefCounted

const BFSSolverScript = preload("res://scripts/bfs_solver.gd")

# 공유 미로를 변경하지 않고 BFS에 상대 경로와 복귀 위치를 전달한다.
func find_path(
	maze_manager,
	start_position: Vector2i,
	key_count: int,
	blocked_positions: Array,
	reset_position: Vector2i = Vector2i(-1, -1)
) -> Array[Vector2i]:
	if maze_manager == null or maze_manager.maze.is_empty():
		return []
	var solver = BFSSolverScript.new()
	var path: Array[Vector2i] = solver.find_path(
		maze_manager, start_position, maxi(key_count, 0),
		blocked_positions, reset_position
	)
	solver.free()
	return path
