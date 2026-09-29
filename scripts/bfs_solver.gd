extends Node


func find_path(maze_manager) -> Array[Vector2i]:
	var queue: Array[Vector2i] = []
	var visited: Dictionary = {}
	var parent: Dictionary = {}

	var start: Vector2i = maze_manager.start_position
	var exit: Vector2i = maze_manager.exit_position

	queue.append(start)
	visited[start] = true

	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]

	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()

		if current == exit:
			return reconstruct_path(
				parent,
				start,
				exit
			)

		for direction in directions:
			var next: Vector2i = current + direction

			if maze_manager.is_walkable(next) and not visited.has(next):
				visited[next] = true
				parent[next] = current
				queue.append(next)

	return []


func reconstruct_path(
	parent: Dictionary,
	start: Vector2i,
	exit: Vector2i
) -> Array[Vector2i]:

	var path: Array[Vector2i] = []
	var current: Vector2i = exit

	while current != start:
		path.push_front(current)

		if not parent.has(current):
			return []

		current = parent[current]

	path.push_front(start)

	return path
