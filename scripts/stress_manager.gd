extends Node
## GameManager의 실제 이동 경로로 강제 이동시켜 K/D/T/R 이벤트를 그대로 적용한다.
const MAX_STRESS: int = 10
const STRESS_PER_SECOND: int = 1
const TORCH_RELIEF_PER_SECOND: int = 2
const EPISODE_CHANCE: float = 0.30
const EPISODE_SECONDS: float = 3.0
const RANDOM_MOVE_INTERVAL: float = 0.20
const TRAP_RADIUS: int = 3
const EPSILON: float = 0.000001

var torches = preload("res://scripts/torch_manager.gd").new()
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var game_manager
var enabled: bool = false
var stress: int = 0
var is_seizing: bool = false
var remaining_seconds: float = 0.0
var active: bool = false
var paused: bool = true
var second_clock: float = 0.0
var move_clock: float = 0.0
var move_interval: float = RANDOM_MOVE_INTERVAL
var target_trap: Vector2i = Vector2i(-1, -1)
var trap_passed: bool = false
var forced_path: Array[Vector2i] = []
var previous_position: Vector2i = Vector2i(-1, -1)
var episode_count: int = 0
var probability_checks: int = 0

func setup(manager) -> void:
	game_manager = manager
	rng.randomize()

func start_session(use_stress: bool = true) -> void:
	stop_session()
	enabled = use_stress
	stress = 0
	second_clock = 0.0
	episode_count = 0
	probability_checks = 0
	torches.positions.clear()
	if enabled:
		torches.place(game_manager.maze_manager, rng)
	active = true
	paused = false

func stop_session() -> void:
	active = false
	paused = true
	is_seizing = false
	remaining_seconds = 0.0
	move_clock = 0.0
	forced_path.clear()
	target_trap = Vector2i(-1, -1)
	trap_passed = false

func pause_session() -> void:
	paused = true

func resume_session() -> void:
	if active:
		paused = false

func _process(delta: float) -> void:
	var before: int = int(ceil(remaining_seconds * 10.0))
	advance(delta)
	if is_seizing and before != int(ceil(remaining_seconds * 10.0)):
		game_manager.state_changed.emit()

func advance(delta: float) -> void:
	if not enabled or not active or paused or game_manager == null:
		return
	if game_manager.state_manager.is_finished or game_manager.timer_manager.remaining_time <= 0:
		stop_session()
		return
	var left: float = maxf(delta, 0.0)
	while left > EPSILON and active and not paused:
		if is_seizing:
			var piece: float = minf(left, remaining_seconds)
			left -= piece
			remaining_seconds = maxf(0.0, remaining_seconds - piece)
			move_clock += piece
			while move_clock + EPSILON >= move_interval and is_seizing and active:
				move_clock = maxf(0.0, move_clock - move_interval)
				_move_once()
			if is_seizing and remaining_seconds <= EPSILON:
				_end_episode()
		else:
			var piece: float = minf(left, 1.0 - second_clock)
			left -= piece
			second_clock += piece
			if second_clock + EPSILON >= 1.0:
				second_clock = 0.0
				_normal_second()

func _normal_second() -> void:
	if not enabled:
		return
	# 횃불 범위에서는 +1 대신 -2. 겹치는 횃불도 중복 감소시키지 않는다.
	if torches.is_near(game_manager.get_player_position()):
		stress = maxi(0, stress - TORCH_RELIEF_PER_SECOND)
	else:
		stress = mini(MAX_STRESS, stress + STRESS_PER_SECOND)
	if stress == MAX_STRESS:
		probability_checks += 1
		if rng.randf() < EPISODE_CHANCE:
			_begin_episode()
	game_manager.state_changed.emit()

func _begin_episode() -> void:
	if not enabled or is_seizing or not active:
		return
	is_seizing = true
	stress = MAX_STRESS
	remaining_seconds = EPISODE_SECONDS
	move_clock = 0.0
	second_clock = 0.0
	trap_passed = false
	previous_position = Vector2i(-1, -1)
	episode_count += 1
	game_manager.auto_solver_manager.cancel_auto_solve()
	forced_path = _find_nearby_trap_path()
	# 도달 가능한 대상 함정까지의 경로를 3초 안에 밟고 이후 무작위 이동한다.
	move_interval = minf(RANDOM_MOVE_INTERVAL, (EPISODE_SECONDS - 0.25) / float(maxi(1, forced_path.size())))
	game_manager.state_manager.set_message("발작! 3초 동안 조작할 수 없습니다.")
	game_manager.state_changed.emit()

func _end_episode() -> void:
	is_seizing = false
	remaining_seconds = 0.0
	stress = 0
	second_clock = 0.0
	move_clock = 0.0
	move_interval = RANDOM_MOVE_INTERVAL
	forced_path.clear()
	game_manager.state_manager.set_message("발작 종료. 스트레스가 0으로 초기화되었습니다.")
	game_manager.state_changed.emit()

func _find_nearby_trap_path() -> Array[Vector2i]:
	target_trap = Vector2i(-1, -1)
	var origin: Vector2i = game_manager.get_player_position()
	var candidates: Array[Vector2i] = []
	for y in range(origin.y - TRAP_RADIUS, origin.y + TRAP_RADIUS + 1):
		for x in range(origin.x - TRAP_RADIUS, origin.x + TRAP_RADIUS + 1):
			var position: Vector2i = Vector2i(x, y)
			if game_manager.maze_manager.get_cell(position) in ["T", "R"] and position != origin:
				candidates.append(position)
	# 후보를 임의 순서로 검사한다. 실제 도달 가능한 함정 하나만 선택한다.
	while not candidates.is_empty():
		var index: int = rng.randi_range(0, candidates.size() - 1)
		var target: Vector2i = candidates[index]
		candidates.remove_at(index)
		var maze = preload("res://scripts/maze_manager.gd").new()
		maze.maze = game_manager.maze_manager.maze.duplicate(true)
		maze.start_position = game_manager.maze_manager.start_position
		maze.exit_position = target
		for y in range(maze.maze.size()):
			for x in range(maze.maze[y].size()):
				if maze.maze[y][x] in ["T", "R", "E"]:
					maze.maze[y][x] = "#"
		# 목표 R은 경로 탐색에서 도착 칸으로 취급하고 실제 이동에서 귀환 이벤트를 적용.
		maze.set_cell(target, ".")
		maze.set_cell(origin, ".")
		var path: Array[Vector2i] = game_manager.bfs_solver.find_path(maze, origin, game_manager.get_key_count())
		maze.free()
		if path.size() > 1:
			path.remove_at(0)
			target_trap = target
			return path
	return []

func _move_once() -> void:
	var origin: Vector2i = game_manager.get_player_position()
	var direction: Vector2i = Vector2i.ZERO
	if not forced_path.is_empty() and not trap_passed:
		direction = forced_path[0] - origin
		forced_path.remove_at(0)
	else:
		var choices: Array[Vector2i] = []
		for value in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = origin + value
			var cell: String = game_manager.maze_manager.get_cell(next)
			if game_manager.maze_manager.is_walkable(next) and game_manager.key_door_manager.can_enter(cell) and cell not in ["T", "R"]:
				choices.append(value)
		if choices.size() > 1:
			choices.erase(previous_position - origin)
		if choices.is_empty():
			return
		direction = choices[rng.randi_range(0, choices.size() - 1)]
	if absi(direction.x) + absi(direction.y) != 1:
		forced_path.clear()
		return
	var entered: Vector2i = origin + direction
	var cell: String = game_manager.maze_manager.get_cell(entered)
	var steps_before: int = game_manager.get_step_count()
	game_manager.move_player(direction, false, true)
	if game_manager.get_step_count() > steps_before:
		previous_position = origin
		if cell in ["T", "R"]:
			trap_passed = true
			move_interval = RANDOM_MOVE_INTERVAL
			forced_path.clear()
	else:
		forced_path.clear()

func serialize() -> Dictionary:
	var route: Array = []
	for position in forced_path:
		route.append([position.x, position.y])
	return {"version": 1, "stress": stress, "seizing": is_seizing,
		"remaining": remaining_seconds, "second_clock": second_clock,
		"move_clock": move_clock, "move_interval": move_interval,
		"target": [target_trap.x, target_trap.y], "trap_passed": trap_passed,
		"route": route, "previous": [previous_position.x, previous_position.y],
		"torches": torches.serialize(), "episodes": episode_count,
		"checks": probability_checks, "rng_state": str(rng.state)}

func restore(data: Dictionary, use_stress: bool = true) -> void:
	# 예전 저장 파일에는 스트레스 데이터가 없다. 새 규칙으로 0부터 시작한다.
	start_session(use_stress)
	if not enabled:
		return
	if data.is_empty() or int(data.get("version", 0)) != 1:
		return
	torches.restore(data.get("torches", []), game_manager.maze_manager)
	if torches.positions.is_empty():
		torches.place(game_manager.maze_manager, rng)
	stress = clampi(int(data.get("stress", 0)), 0, MAX_STRESS)
	is_seizing = bool(data.get("seizing", false))
	remaining_seconds = clampf(float(data.get("remaining", 0.0)), 0.0, EPISODE_SECONDS)
	second_clock = clampf(float(data.get("second_clock", 0.0)), 0.0, 0.999999)
	move_clock = maxf(0.0, float(data.get("move_clock", 0.0)))
	move_interval = maxf(0.00001, float(data.get("move_interval", RANDOM_MOVE_INTERVAL)))
	trap_passed = bool(data.get("trap_passed", false))
	var target: Array = data.get("target", [-1, -1])
	target_trap = Vector2i(int(target[0]), int(target[1]))
	var previous: Array = data.get("previous", [-1, -1])
	previous_position = Vector2i(int(previous[0]), int(previous[1]))
	forced_path.clear()
	for value in data.get("route", []):
		forced_path.append(Vector2i(int(value[0]), int(value[1])))
	episode_count = int(data.get("episodes", 0))
	probability_checks = int(data.get("checks", 0))
	if data.has("rng_state"):
		rng.state = int(str(data["rng_state"]))
	if is_seizing and remaining_seconds <= 0.0:
		_end_episode()
