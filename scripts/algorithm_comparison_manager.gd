extends Node


var MazeManagerScript = preload(
	"res://scripts/maze_manager.gd"
)


const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.RIGHT,
	Vector2i.DOWN,
	Vector2i.LEFT
]


# =========================================================
# BFS / DFS / AI 비교 실행
# =========================================================

func compare(game_manager) -> Dictionary:

	var maze_path: String = (
		game_manager.get_current_maze_path()
	)


	if maze_path.is_empty():

		return {
			"valid": false,
			"error": "현재 미로 경로가 없습니다."
		}


	# =====================================================
	# 현재 플레이 중인 미로가 아니라
	# 원본 TXT를 새로 읽어서 분석한다.
	#
	# 이유:
	# K를 먹으면 현재 maze에서는 K가 '.'으로 변경되기 때문
	# =====================================================

	var analysis_maze = (
		MazeManagerScript.new()
	)


	if not analysis_maze.load_maze(
		maze_path
	):

		return {
			"valid": false,
			"error": "분석용 미로를 불러올 수 없습니다."
		}


	# =====================================================
	# 열쇠 위치 확인
	#
	# AI 휴리스틱 계산에서 사용
	# =====================================================

	var key_position: Vector2i = (
		_find_cell(
			analysis_maze.maze,
			"K"
		)
	)


	# =====================================================
	# BFS
	# =====================================================

	var bfs_result: Dictionary = (
		_run_bfs(
			analysis_maze,
			analysis_maze.start_position,
			false
		)
	)


	# =====================================================
	# DFS
	# =====================================================

	var dfs_result: Dictionary = (
		_run_dfs(
			analysis_maze,
			analysis_maze.start_position,
			false
		)
	)


	# =====================================================
	# AI 휴리스틱
	# Greedy Best-First Search
	# =====================================================

	var ai_result: Dictionary = (
		_run_greedy_ai(
			analysis_maze,
			analysis_maze.start_position,
			false,
			key_position
		)
	)


	return {
		"valid": true,
		"bfs": bfs_result,
		"dfs": dfs_result,
		"ai": ai_result
	}


# =========================================================
# 비교 결과를 화면에 표시할 문자열 생성
# =========================================================

func build_comparison_text(
	game_manager
) -> String:

	var result: Dictionary = (
		compare(
			game_manager
		)
	)


	if not result.get(
		"valid",
		false
	):

		return (
			"알고리즘 비교 실패\n"
			+ str(
				result.get(
					"error",
					"알 수 없는 오류"
				)
			)
		)


	var bfs: Dictionary = (
		result["bfs"]
	)

	var dfs: Dictionary = (
		result["dfs"]
	)

	var ai: Dictionary = (
		result["ai"]
	)


	var text: String = ""


	text += (
		"동일한 미로를 세 가지 탐색 방식으로 분석했습니다."
	)


	# =====================================================
	# BFS
	# =====================================================

	text += (
		"\n\n[BFS - 너비 우선 탐색]"
	)

	text += (
		_format_result(
			bfs
		)
	)

	text += (
		"\n특징 : 동일 비용 환경에서 최단 경로 보장"
	)


	# =====================================================
	# DFS
	# =====================================================

	text += (
		"\n\n[DFS - 깊이 우선 탐색]"
	)

	text += (
		_format_result(
			dfs
		)
	)

	text += (
		"\n특징 : 깊은 경로를 우선 탐색, "
		+ "최단 경로는 보장하지 않음"
	)


	# =====================================================
	# AI
	# =====================================================

	text += (
		"\n\n[AI 휴리스틱 - Greedy Best-First]"
	)

	text += (
		_format_result(
			ai
		)
	)

	text += (
		"\n특징 : 열쇠/출구까지의 거리를 이용해 "
		+ "유망한 방향을 우선 탐색"
	)


	text += (
		"\n\n※ 탐색 상태 수가 작을수록 "
		+ "검색 범위를 적게 사용한 것입니다."
	)

	text += (
		"\n※ 계산 시간은 실행 환경에 따라 "
		+ "달라질 수 있습니다."
	)


	return text


# =========================================================
# 하나의 알고리즘 결과 문자열
# =========================================================

func _format_result(
	result: Dictionary
) -> String:

	if not result.get(
		"found",
		false
	):

		return (
			"\n경로 길이 : 탐색 실패"
			+ "\n탐색 상태 : "
			+ str(
				result.get(
					"explored_states",
					0
				)
			)
			+ "개"
			+ "\n계산 시간 : "
			+ _format_time_ms(
				int(
					result.get(
						"elapsed_usec",
						0
					)
				)
			)
		)


	return (
		"\n경로 길이 : "
		+ str(
			result.get(
				"path_steps",
				0
			)
		)
		+ "회"
		+ "\n탐색 상태 : "
		+ str(
			result.get(
				"explored_states",
				0
			)
		)
		+ "개"
		+ "\n계산 시간 : "
		+ _format_time_ms(
			int(
				result.get(
					"elapsed_usec",
					0
				)
			)
		)
	)


# =========================================================
# 마이크로초 → 밀리초
# =========================================================

func _format_time_ms(
	elapsed_usec: int
) -> String:

	var elapsed_ms: float = (
		float(elapsed_usec)
		/ 1000.0
	)


	return (
		"%.3f ms"
		% elapsed_ms
	)


# =========================================================
# BFS
# =========================================================

func _run_bfs(
	maze_manager,
	start_position: Vector2i,
	start_has_key: bool
) -> Dictionary:

	var started_at: int = (
		Time.get_ticks_usec()
	)


	var queue: Array[Dictionary] = [
		{
			"position": start_position,
			"has_key": start_has_key
		}
	]


	var head: int = 0

	var visited: Dictionary = {}

	var parent: Dictionary = {}

	var explored_states: int = 0


	var start_key: String = (
		_make_state_key(
			start_position,
			start_has_key
		)
	)


	visited[start_key] = true


	while head < queue.size():

		var state: Dictionary = (
			queue[head]
		)

		head += 1

		explored_states += 1


		var position: Vector2i = (
			state["position"]
		)

		var has_key: bool = (
			state["has_key"]
		)


		var current_key: String = (
			_make_state_key(
				position,
				has_key
			)
		)


		# =================================================
		# 출구 도착
		# =================================================

		if position == maze_manager.exit_position:

			return (
				_build_found_result(
					parent,
					current_key,
					start_key,
					start_position,
					explored_states,
					Time.get_ticks_usec()
					- started_at
				)
			)


		# =================================================
		# 다음 상태
		# =================================================

		for next_state in _get_next_states(
			maze_manager,
			position,
			has_key
		):

			var next_position: Vector2i = (
				next_state["position"]
			)

			var next_has_key: bool = (
				next_state["has_key"]
			)


			var next_key: String = (
				_make_state_key(
					next_position,
					next_has_key
				)
			)


			if visited.has(
				next_key
			):
				continue


			visited[next_key] = true


			parent[next_key] = {
				"previous": current_key,

				"entered_position":
					next_state[
						"entered_position"
					]
			}


			queue.append(
				{
					"position":
						next_position,

					"has_key":
						next_has_key
				}
			)


	return (
		_build_failed_result(
			explored_states,
			Time.get_ticks_usec()
			- started_at
		)
	)


# =========================================================
# DFS
# =========================================================

func _run_dfs(
	maze_manager,
	start_position: Vector2i,
	start_has_key: bool
) -> Dictionary:

	var started_at: int = (
		Time.get_ticks_usec()
	)


	var stack: Array[Dictionary] = [
		{
			"position":
				start_position,

			"has_key":
				start_has_key
		}
	]


	var visited: Dictionary = {}

	var parent: Dictionary = {}

	var explored_states: int = 0


	var start_key: String = (
		_make_state_key(
			start_position,
			start_has_key
		)
	)


	while not stack.is_empty():

		var state: Dictionary = (
			stack.pop_back()
		)


		var position: Vector2i = (
			state["position"]
		)

		var has_key: bool = (
			state["has_key"]
		)


		var current_key: String = (
			_make_state_key(
				position,
				has_key
			)
		)


		if visited.has(
			current_key
		):
			continue


		visited[current_key] = true

		explored_states += 1


		# =================================================
		# 출구
		# =================================================

		if position == maze_manager.exit_position:

			return (
				_build_found_result(
					parent,
					current_key,
					start_key,
					start_position,
					explored_states,
					Time.get_ticks_usec()
					- started_at
				)
			)


		var next_states: Array[Dictionary] = (
			_get_next_states(
				maze_manager,
				position,
				has_key
			)
		)


		# =================================================
		# 역순 삽입
		#
		# Stack 특성 때문에 탐색 방향을 일정하게 유지
		# =================================================

		for index: int in range(
			next_states.size() - 1,
			-1,
			-1
		):

			var next_state: Dictionary = (
				next_states[index]
			)


			var next_position: Vector2i = (
				next_state["position"]
			)

			var next_has_key: bool = (
				next_state["has_key"]
			)


			var next_key: String = (
				_make_state_key(
					next_position,
					next_has_key
				)
			)


			if visited.has(
				next_key
			):
				continue


			if not parent.has(
				next_key
			):

				parent[next_key] = {
					"previous":
						current_key,

					"entered_position":
						next_state[
							"entered_position"
						]
				}


			stack.append(
				{
					"position":
						next_position,

					"has_key":
						next_has_key
				}
			)


	return (
		_build_failed_result(
			explored_states,
			Time.get_ticks_usec()
			- started_at
		)
	)


# =========================================================
# AI 휴리스틱 탐색
#
# Greedy Best-First Search
# =========================================================

func _run_greedy_ai(
	maze_manager,
	start_position: Vector2i,
	start_has_key: bool,
	key_position: Vector2i
) -> Dictionary:

	var started_at: int = (
		Time.get_ticks_usec()
	)


	var open_list: Array[Dictionary] = [
		{
			"position":
				start_position,

			"has_key":
				start_has_key,

			"priority":
				_heuristic(
					start_position,
					start_has_key,
					key_position,
					maze_manager.exit_position
				)
		}
	]


	var visited: Dictionary = {}

	var parent: Dictionary = {}

	var explored_states: int = 0


	var start_key: String = (
		_make_state_key(
			start_position,
			start_has_key
		)
	)


	while not open_list.is_empty():

		# =================================================
		# 휴리스틱 값이 가장 작은 상태 선택
		# =================================================

		var best_index: int = (
			_find_best_priority_index(
				open_list
			)
		)


		var state: Dictionary = (
			open_list[best_index]
		)


		open_list.remove_at(
			best_index
		)


		var position: Vector2i = (
			state["position"]
		)

		var has_key: bool = (
			state["has_key"]
		)


		var current_key: String = (
			_make_state_key(
				position,
				has_key
			)
		)


		if visited.has(
			current_key
		):
			continue


		visited[current_key] = true

		explored_states += 1


		# =================================================
		# 출구
		# =================================================

		if position == maze_manager.exit_position:

			return (
				_build_found_result(
					parent,
					current_key,
					start_key,
					start_position,
					explored_states,
					Time.get_ticks_usec()
					- started_at
				)
			)


		# =================================================
		# 다음 상태
		# =================================================

		for next_state in _get_next_states(
			maze_manager,
			position,
			has_key
		):

			var next_position: Vector2i = (
				next_state["position"]
			)

			var next_has_key: bool = (
				next_state["has_key"]
			)


			var next_key: String = (
				_make_state_key(
					next_position,
					next_has_key
				)
			)


			if visited.has(
				next_key
			):
				continue


			if not parent.has(
				next_key
			):

				parent[next_key] = {
					"previous":
						current_key,

					"entered_position":
						next_state[
							"entered_position"
						]
				}


			open_list.append(
				{
					"position":
						next_position,

					"has_key":
						next_has_key,

					"priority":
						_heuristic(
							next_position,
							next_has_key,
							key_position,
							maze_manager.exit_position
						)
				}
			)


	return (
		_build_failed_result(
			explored_states,
			Time.get_ticks_usec()
			- started_at
		)
	)


# =========================================================
# 다음 이동 상태 계산
# =========================================================

func _get_next_states(
	maze_manager,
	position: Vector2i,
	has_key: bool
) -> Array[Dictionary]:

	var result: Array[Dictionary] = []


	for direction: Vector2i in DIRECTIONS:

		var entered_position: Vector2i = (
			position
			+ direction
		)


		if not maze_manager.is_walkable(
			entered_position
		):

			continue


		var cell: String = (
			maze_manager.get_cell(
				entered_position
			)
		)


		# =================================================
		# K 획득
		# =================================================

		var next_has_key: bool = (
			has_key
			or cell == "K"
		)


		# =================================================
		# 잠긴 문
		# =================================================

		if (
			cell == "D"
			and not next_has_key
		):

			continue


		var destination: Vector2i = (
			entered_position
		)


		# =================================================
		# R 함정
		# =================================================

		if cell == "R":

			destination = (
				maze_manager.start_position
			)


		result.append(
			{
				"position":
					destination,

				"entered_position":
					entered_position,

				"has_key":
					next_has_key
			}
		)


	return result


# =========================================================
# AI 휴리스틱 계산
# =========================================================

func _heuristic(
	position: Vector2i,
	has_key: bool,
	key_position: Vector2i,
	exit_position: Vector2i
) -> int:

	# =====================================================
	# 열쇠가 아직 없다면
	#
	# 현재 위치 → K
	# +
	# K → 출구
	# =====================================================

	if (
		not has_key
		and key_position
		!= Vector2i(-1, -1)
	):

		return (
			_manhattan(
				position,
				key_position
			)
			+
			_manhattan(
				key_position,
				exit_position
			)
		)


	# =====================================================
	# 열쇠 보유
	# 현재 위치 → 출구
	# =====================================================

	return (
		_manhattan(
			position,
			exit_position
		)
	)


# =========================================================
# Manhattan Distance
# =========================================================

func _manhattan(
	a: Vector2i,
	b: Vector2i
) -> int:

	return (
		abs(
			a.x - b.x
		)
		+
		abs(
			a.y - b.y
		)
	)


# =========================================================
# Open List에서 가장 작은 휴리스틱 찾기
# =========================================================

func _find_best_priority_index(
	open_list: Array[Dictionary]
) -> int:

	var best_index: int = 0

	var best_priority: int = int(
		open_list[0]["priority"]
	)


	for index: int in range(
		1,
		open_list.size()
	):

		var priority: int = int(
			open_list[index][
				"priority"
			]
		)


		if priority < best_priority:

			best_priority = (
				priority
			)

			best_index = (
				index
			)


	return best_index


# =========================================================
# 탐색 성공 결과
# =========================================================

func _build_found_result(
	parent: Dictionary,
	end_key: String,
	start_key: String,
	start_position: Vector2i,
	explored_states: int,
	elapsed_usec: int
) -> Dictionary:

	var path: Array[Vector2i] = (
		_reconstruct_path(
			parent,
			end_key,
			start_key,
			start_position
		)
	)


	return {
		"found":
			not path.is_empty(),

		"path":
			path,

		"path_steps":
			max(
				path.size() - 1,
				0
			),

		"explored_states":
			explored_states,

		"elapsed_usec":
			elapsed_usec
	}


# =========================================================
# 탐색 실패 결과
# =========================================================

func _build_failed_result(
	explored_states: int,
	elapsed_usec: int
) -> Dictionary:

	return {
		"found": false,

		"path": [],

		"path_steps": -1,

		"explored_states":
			explored_states,

		"elapsed_usec":
			elapsed_usec
	}


# =========================================================
# 탐색 경로 복원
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
			link[
				"entered_position"
			]
		)


		path.append(
			entered_position
		)


		current_key = str(
			link[
				"previous"
			]
		)


	path.append(
		start_position
	)


	path.reverse()


	return path


# =========================================================
# BFS / DFS 상태 식별 키
# =========================================================

func _make_state_key(
	position: Vector2i,
	has_key: bool
) -> String:

	return (
		str(position.x)
		+ ","
		+ str(position.y)
		+ ","
		+ (
			"1"
			if has_key
			else "0"
		)
	)


# =========================================================
# 특정 문자 위치 탐색
# =========================================================

func _find_cell(
	maze: Array,
	target: String
) -> Vector2i:

	for y: int in range(
		maze.size()
	):

		var row: Array = (
			maze[y]
		)


		for x: int in range(
			row.size()
		):

			if str(
				row[x]
			) == target:

				return Vector2i(
					x,
					y
				)


	return Vector2i(
		-1,
		-1
	)
