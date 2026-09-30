extends Node


func find_path(
	maze_manager,
	start_position: Vector2i,
	start_has_key: bool
) -> Array[Vector2i]:

	var queue: Array[Dictionary] = [{
		"position": start_position,
		"has_key": start_has_key
	}]

	var head: int = 0
	var visited: Dictionary = {}
	var parent: Dictionary = {}

	var start_key: String = make_state_key(
		start_position,
		start_has_key
	)

	visited[start_key] = true

	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]

	while head < queue.size():
		var state: Dictionary = queue[head]
		head += 1

		var position: Vector2i = state["position"]
		var has_key: bool = state["has_key"]

		var current_key: String = make_state_key(
			position,
			has_key
		)

		if position == maze_manager.exit_position:
			return reconstruct_path(
				parent,
				current_key,
				start_key,
				start_position
			)

		for direction in directions:
			# 실제로 밟을 칸
			var entered_position: Vector2i = position + direction

			if not maze_manager.is_walkable(entered_position):
				continue

			var cell: String = maze_manager.get_cell(
				entered_position
			)

			var next_has_key: bool = has_key or cell == "K"

			if cell == "D" and not next_has_key:
				continue

			# R을 밟으면 다음 탐색 위치는 시작점
			var destination: Vector2i = entered_position

			if cell == "R":
				destination = maze_manager.start_position

			var next_key: String = make_state_key(
				destination,
				next_has_key
			)

			if visited.has(next_key):
				continue

			visited[next_key] = true

			# 복귀 위치와 실제로 밟은 칸을 구분해서 저장
			parent[next_key] = {
				"previous": current_key,
				"entered_position": entered_position
			}

			queue.append({
				"position": destination,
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
		+ ("1" if has_key else "0")
	)


func reconstruct_path(
	parent: Dictionary,
	end_key: String,
	start_key: String,
	start_position: Vector2i
) -> Array[Vector2i]:

	var path: Array[Vector2i] = []
	var current_key: String = end_key

	while current_key != start_key:
		if not parent.has(current_key):
			return []

		var link: Dictionary = parent[current_key]
		var entered_position: Vector2i = link["entered_position"]

		path.append(entered_position)
		current_key = str(link["previous"])

	path.append(start_position)
	path.reverse()

	return path
