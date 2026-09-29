extends Node


func find_path(
	maze_manager,
	start_position: Vector2i,
	start_has_key: bool
) -> Array[Vector2i]:

	var queue: Array[Dictionary] = []
	var visited: Dictionary = {}
	var parent: Dictionary = {}

	var start_state: Dictionary = {
		"position": start_position,
		"has_key": start_has_key
	}

	var start_key: String = make_state_key(
		start_position,
		start_has_key
	)

	queue.append(start_state)
	visited[start_key] = true

	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]

	while not queue.is_empty():
		var current_state: Dictionary = queue.pop_front()

		var current_position: Vector2i = (
			current_state["position"]
		)

		var current_has_key: bool = (
			current_state["has_key"]
		)

		# 출구 도착
		if current_position == maze_manager.exit_position:
			return reconstruct_path(
				parent,
				current_position,
				current_has_key,
				start_position,
				start_has_key
			)

		for direction in directions:
			var next_position: Vector2i = (
				current_position + direction
			)

			# 벽 또는 맵 바깥
			if not maze_manager.is_walkable(next_position):
				continue

			var cell: String = maze_manager.get_cell(
			next_position)	

			# 함정 회피
			if cell == "T" or cell == "R":
				continue

			var next_has_key: bool = current_has_key

			# 열쇠 획득
			if cell == "K":
				next_has_key = true

			# 열쇠가 없으면 잠긴 문 통과 불가
			if cell == "D" and not next_has_key:
				continue

			var next_key: String = make_state_key(
				next_position,
				next_has_key
			)

			if visited.has(next_key):
				continue

			visited[next_key] = true

			var current_key: String = make_state_key(
				current_position,
				current_has_key
			)

			parent[next_key] = current_key

			queue.append({
				"position": next_position,
				"has_key": next_has_key
			})

	return []
	
	
func make_state_key(
	position: Vector2i,
	has_key: bool
) -> String:

	return (
		str(position.x)
		+ ","
		+ str(position.y)
		+ ","
		+ str(has_key)
	)
	
	
func reconstruct_path(
	parent: Dictionary,
	end_position: Vector2i,
	end_has_key: bool,
	start_position: Vector2i,
	start_has_key: bool
) -> Array[Vector2i]:

	var path: Array[Vector2i] = []

	var current_position: Vector2i = end_position
	var current_has_key: bool = end_has_key

	var start_key: String = make_state_key(
		start_position,
		start_has_key
	)

	while true:
		path.push_front(current_position)

		var current_key: String = make_state_key(
			current_position,
			current_has_key
		)

		if current_key == start_key:
			break

		if not parent.has(current_key):
			return []

		var previous_key: String = parent[current_key]

		var parts: PackedStringArray = previous_key.split(",")

		current_position = Vector2i(
			int(parts[0]),
			int(parts[1])
		)

		current_has_key = parts[2] == "true"

	return path
