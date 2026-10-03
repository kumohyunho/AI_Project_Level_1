extends Node


const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.RIGHT
]


# =========================================================
# BFS 최단 경로
# =========================================================

func find_path(
	maze_manager,
	start_position: Vector2i,
	start_key_count: int,
	blocked_positions: Array = [],
	reset_position: Vector2i = Vector2i(-1, -1)
) -> Array[Vector2i]:


	var blocked_lookup: Dictionary = {}
	for blocked_position: Vector2i in blocked_positions:
		if blocked_position != start_position and blocked_position != maze_manager.exit_position:
			blocked_lookup[blocked_position] = true
	var reset_destination: Vector2i = reset_position
	if reset_destination == Vector2i(-1, -1):
		reset_destination = maze_manager.start_position


	# =====================================================
	# K / D 위치에 번호 부여
	#
	# bit mask를 사용하여
	# 어떤 K를 먹었는지
	# 어떤 D를 열었는지 기억한다.
	# =====================================================

	var key_indices: Dictionary = {}
	var door_indices: Dictionary = {}


	_build_special_indices(
		maze_manager.maze,
		key_indices,
		door_indices
	)


	# =====================================================
	# BFS Queue
	# =====================================================

	var queue: Array[Dictionary] = [
		{
			"position":
				start_position,

			"key_count":
				start_key_count,

			"collected_keys":
				0,

			"opened_doors":
				0
		}
	]


	var head: int = 0

	var visited: Dictionary = {}

	var parent: Dictionary = {}


	var start_state_key: String = (
		_make_state_key(
			start_position,
			start_key_count,
			0,
			0
		)
	)


	visited[start_state_key] = true


	# =====================================================
	# BFS
	# =====================================================

	while head < queue.size():

		var state: Dictionary = (
			queue[head]
		)

		head += 1


		var position: Vector2i = (
			state["position"]
		)

		var key_count: int = int(
			state["key_count"]
		)

		var collected_keys: int = int(
			state["collected_keys"]
		)

		var opened_doors: int = int(
			state["opened_doors"]
		)


		var current_state_key: String = (
			_make_state_key(
				position,
				key_count,
				collected_keys,
				opened_doors
			)
		)


		# =================================================
		# 출구 도착
		# =================================================

		if position == maze_manager.exit_position:

			return (
				_reconstruct_path(
					parent,
					current_state_key,
					start_state_key,
					start_position
				)
			)


		# =================================================
		# 상하좌우 탐색
		# =================================================

		for direction: Vector2i in DIRECTIONS:

			var entered_position: Vector2i = (
				position
				+ direction
			)


			if blocked_lookup.has(entered_position):
				continue

			if not maze_manager.is_walkable(
				entered_position
			):

				continue


			var cell: String = (
				maze_manager.get_cell(
					entered_position
				)
			)


			var next_key_count: int = (
				key_count
			)

			var next_collected_keys: int = (
				collected_keys
			)

			var next_opened_doors: int = (
				opened_doors
			)


			var position_key: String = (
				_position_key(
					entered_position
				)
			)


			# =============================================
			# K
			#
			# 같은 열쇠를 여러 번 먹지 못하도록
			# bit mask로 획득 여부 확인
			# =============================================

			if (
				cell == "K"
				and key_indices.has(
					position_key
				)
			):

				var key_index: int = int(
					key_indices[
						position_key
					]
				)

				var key_bit: int = (
					1 << key_index
				)


				if (
					next_collected_keys
					& key_bit
				) == 0:

					next_collected_keys |= (
						key_bit
					)

					next_key_count += 1


			# =============================================
			# D
			# =============================================

			if (
				cell == "D"
				and door_indices.has(
					position_key
				)
			):

				var door_index: int = int(
					door_indices[
						position_key
					]
				)

				var door_bit: int = (
					1 << door_index
				)


				# 이미 연 문이면 자유 통과
				if (
					next_opened_doors
					& door_bit
				) == 0:

					# 새 문을 열 열쇠가 없음
					if next_key_count <= 0:

						continue


					# 열쇠 1개 소비
					next_key_count -= 1


					# 열린 문으로 기록
					next_opened_doors |= (
						door_bit
					)


			# =============================================
			# R
			# =============================================

			var destination: Vector2i = (
				entered_position
			)


			if cell == "R":

				destination = (
					reset_destination
				)


				# R은 진입 칸뿐 아니라 복귀 칸도 비어 있어야 한다.
				if blocked_lookup.has(destination) or not maze_manager.is_walkable(destination):
					continue


			# =============================================
			# 다음 상태
			# =============================================

			var next_state_key: String = (
				_make_state_key(
					destination,
					next_key_count,
					next_collected_keys,
					next_opened_doors
				)
			)


			if visited.has(
				next_state_key
			):

				continue


			visited[next_state_key] = true


			parent[next_state_key] = {
				"previous":
					current_state_key,

				"entered_position":
					entered_position
			}


			queue.append(
				{
					"position":
						destination,

					"key_count":
						next_key_count,

					"collected_keys":
						next_collected_keys,

					"opened_doors":
						next_opened_doors
				}
			)


	return []


# =========================================================
# K / D 인덱스 생성
# =========================================================

func _build_special_indices(
	maze: Array,
	key_indices: Dictionary,
	door_indices: Dictionary
) -> void:

	var key_index: int = 0
	var door_index: int = 0


	for y: int in range(
		maze.size()
	):

		var row: Array = (
			maze[y]
		)


		for x: int in range(
			row.size()
		):

			var cell: String = str(
				row[x]
			)


			var position: Vector2i = (
				Vector2i(
					x,
					y
				)
			)


			var map_key: String = (
				_position_key(
					position
				)
			)


			if cell == "K":

				key_indices[
					map_key
				] = key_index

				key_index += 1


			elif cell == "D":

				door_indices[
					map_key
				] = door_index

				door_index += 1


# =========================================================
# 상태 키
# =========================================================

func _make_state_key(
	position: Vector2i,
	key_count: int,
	collected_keys: int,
	opened_doors: int
) -> String:

	return (
		str(position.x)
		+ ","
		+ str(position.y)
		+ ","
		+ str(key_count)
		+ ","
		+ str(collected_keys)
		+ ","
		+ str(opened_doors)
	)


# =========================================================
# 좌표 → Dictionary Key
# =========================================================

func _position_key(
	position: Vector2i
) -> String:

	return (
		str(position.x)
		+ ","
		+ str(position.y)
	)


# =========================================================
# 경로 복원
# =========================================================

func _reconstruct_path(
	parent: Dictionary,
	end_key: String,
	start_key: String,
	start_position: Vector2i
) -> Array[Vector2i]:

	var path: Array[Vector2i] = []

	var current_key: String = (
		end_key
	)


	while current_key != start_key:

		if not parent.has(
			current_key
		):

			return []


		var link: Dictionary = (
			parent[current_key]
		)


		var entered_position: Vector2i = (
			link["entered_position"]
		)


		path.append(
			entered_position
		)


		current_key = str(
			link["previous"]
		)


	path.append(
		start_position
	)


	path.reverse()


	return path
