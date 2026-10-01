extends SceneTree
## 실행 전 MAZE_STRESS_TEST=1 및 별도의 XDG_DATA_HOME을 설정한다.
const Game = preload("res://scripts/game_manager.gd")
const Torch = preload("res://scripts/torch_manager.gd")
var gm
var failures: Array[String] = []
var checks: int = 0
var finished_count: int = 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, text: String) -> void:
	checks += 1
	if not condition:
		failures.append(text)
		push_error("FAIL: " + text)

func fixture(width: int = 21, height: int = 21) -> void:
	gm.stress_manager.stop_session()
	gm.state_manager.reset()
	gm.key_door_manager.reset()
	gm.maze_manager.maze.clear()
	for y in range(height):
		var row: Array = []
		for x in range(width):
			row.append("#" if x == 0 or y == 0 or x == width - 1 or y == height - 1 else ".")
		gm.maze_manager.maze.append(row)
	gm.maze_manager.start_position = Vector2i(1, 1)
	gm.maze_manager.exit_position = Vector2i(width - 2, height - 2)
	gm.maze_manager.set_cell(gm.maze_manager.start_position, "S")
	gm.maze_manager.set_cell(gm.maze_manager.exit_position, "E")
	gm.player_controller.reset(gm.maze_manager.start_position)
	gm.timer_manager.remaining_time = 600
	gm.stress_manager.rng.seed = 12345
	gm.stress_manager.start_session()
	gm.stress_manager.torches.positions.clear()
	gm.stress_manager.set_process(false)

func begin_episode() -> void:
	gm.stress_manager._begin_episode()

func run() -> void:
	if OS.get_environment("MAZE_STRESS_TEST") != "1":
		push_error("테스트 전용 사용자 데이터 폴더와 MAZE_STRESS_TEST=1을 설정하세요.")
		quit(2)
		return
	gm = Game.new()
	root.add_child(gm)
	gm.game_finished.connect(func(): finished_count += 1)
	# 1. Fractional seconds accumulate correctly. No frame-rate-dependent growth.
	fixture()
	for i in range(90):
		gm.stress_manager.advance(0.1)
	expect(gm.stress_manager.stress == 9, "9 seconds -> stress 9")
	expect(gm.stress_manager.probability_checks == 0, "no chance checks before stress 10")
	gm.stress_manager.advance(0.99)
	expect(gm.stress_manager.stress == 9, "partial second does not increment")
	gm.stress_manager.advance(0.01)
	expect(gm.stress_manager.stress == 10, "10 seconds -> stress 10")
	expect(gm.stress_manager.probability_checks == 1, "chance begins upon reaching 10")
	# 2. Seeded statistical sanity check around 30%, never over maximum.
	var episodes: int = 0
	gm.stress_manager.rng.seed = 20261001
	for i in range(3000):
		gm.stress_manager.stress = 10
		gm.stress_manager._normal_second()
		if gm.stress_manager.is_seizing:
			episodes += 1
			gm.stress_manager._end_episode()
		expect(gm.stress_manager.stress <= 10, "stress upper bound")
	expect(episodes >= 780 and episodes <= 1020, "30 percent sample: " + str(episodes) + "/3000")
	# 3. Manual and automatic control are blocked during exactly three seconds.
	fixture()
	begin_episode()
	var start: Vector2i = gm.get_player_position()
	gm.move_player(Vector2i.RIGHT)
	expect(gm.get_player_position() == start, "manual movement blocked")
	gm.move_player(Vector2i.DOWN, true)
	expect(gm.get_player_position() == start, "automatic movement blocked")
	gm.start_auto_solve()
	expect(not gm.auto_solver_manager.auto_solving, "BFS command blocked")
	var checks_before: int = gm.stress_manager.probability_checks
	gm.stress_manager.advance(2.999)
	expect(gm.stress_manager.is_seizing, "still active before three seconds")
	expect(gm.get_step_count() > 0, "random forced movement occurs")
	expect(gm.stress_manager.probability_checks == checks_before, "no recursive episode checks")
	gm.stress_manager.advance(0.001)
	expect(not gm.stress_manager.is_seizing and gm.stress_manager.stress == 0, "episode ends at three seconds and resets stress")
	gm.stress_manager.advance(0.99)
	expect(gm.stress_manager.stress == 0, "fresh second clock after episode")
	gm.stress_manager.advance(0.01)
	expect(gm.stress_manager.stress == 1, "stress grows again after full second")
	# 4. T and R are each visited only once, with actual game effects.
	for kind in ["T", "R"]:
		fixture()
		gm.maze_manager.set_cell(Vector2i(3, 1), kind)
		begin_episode()
		expect(gm.stress_manager.target_trap == Vector2i(3, 1), "trap target selected: " + kind)
		gm.stress_manager.advance(0.4)
		expect(gm.stress_manager.trap_passed, "trap entered: " + kind)
		if kind == "T":
			expect(gm.get_move_count() - gm.get_step_count() == 5, "T adds exactly five")
		else:
			expect(gm.get_player_position() == gm.maze_manager.start_position, "R actual teleport")
		gm.stress_manager.advance(2.6)
		if kind == "T":
			expect(gm.get_move_count() - gm.get_step_count() == 5, "T not retriggered during same episode")
	# 7x7 uses Chebyshev distance <=3 including diagonal corners.
	fixture()
	gm.maze_manager.set_cell(Vector2i(4, 4), "T")
	gm.maze_manager.set_cell(Vector2i(5, 1), "R")
	begin_episode()
	expect(gm.stress_manager.target_trap == Vector2i(4, 4), "7x7 inclusive boundary")
	gm.stress_manager.advance(3.0)
	expect(gm.get_move_count() - gm.get_step_count() == 5, "diagonal target reached within three seconds")
	# A nearby but sealed trap is not reached by walking through walls.
	fixture()
	gm.maze_manager.set_cell(Vector2i(3, 3), "T")
	for point in [Vector2i(2, 3), Vector2i(4, 3), Vector2i(3, 2), Vector2i(3, 4)]:
		gm.maze_manager.set_cell(point, "#")
	begin_episode()
	expect(gm.stress_manager.target_trap == Vector2i(-1, -1), "unreachable trap ignored")
	gm.stress_manager.advance(3.0)
	expect(gm.get_move_count() == gm.get_step_count(), "no phantom trap damage")
	# 5. Nearby torch replaces +1 with -2 and overlapping lights do not stack.
	fixture()
	gm.stress_manager.stress = 9
	gm.stress_manager.torches.positions.assign([Vector2i(3, 3), Vector2i(2, 2)])
	gm.stress_manager.advance(1.0)
	expect(gm.stress_manager.stress == 7, "torch net minus two, not minus one/four")
	gm.stress_manager.advance(10.0)
	expect(gm.stress_manager.stress == 0, "torch clamps at zero")
	expect(gm.stress_manager.probability_checks == 0, "torch relief avoids threshold check")
	expect(gm.stress_manager.torches.is_near(Vector2i(5, 5)), "5x5 boundary included")
	expect(not gm.stress_manager.torches.is_near(Vector2i(6, 5)), "outside torch radius")
	# 6. Number and distributed placement, no map mutation.
	for size_value in [10, 12, 15, 21, 25, 31, 51]:
		fixture(size_value, size_value)
		var before: String = JSON.stringify(gm.get_maze())
		gm.stress_manager.torches.place(gm.maze_manager, gm.stress_manager.rng)
		expect(gm.stress_manager.torches.positions.size() == Torch.count_for_size(size_value, size_value), "torch count at " + str(size_value))
		expect(gm.stress_manager.torches.positions.size() >= 1 and gm.stress_manager.torches.positions.size() <= 7, "torch bounds")
		expect(before == JSON.stringify(gm.get_maze()), "torch overlay doesn't change map")
		for point in gm.stress_manager.torches.positions:
			expect(gm.maze_manager.get_cell(point) == ".", "torch on ordinary floor")
	expect(Torch.count_for_size(21, 21) == 5, "21x21 exactly five")
	# 7. Pause freezes elapsed fractional clocks and a running episode.
	fixture()
	begin_episode()
	gm.stress_manager.advance(0.7)
	gm.pause_game()
	var paused: String = JSON.stringify(gm.stress_manager.serialize())
	gm.stress_manager.advance(100.0)
	expect(paused == JSON.stringify(gm.stress_manager.serialize()), "menu freezes stress and episode")
	expect(gm.resume_game(), "resume existing session")
	gm.stress_manager.advance(2.3)
	expect(not gm.stress_manager.is_seizing, "resume uses remaining duration")
	# 8. Save restores active episode, exact torch coordinates and RNG stream.
	gm.maze_registry.select_maze("maze_01")
	expect(gm.start_game("stress"), "start real original maze")
	gm.timer_manager.timer.stop()
	gm.stress_manager.set_process(false)
	begin_episode()
	gm.stress_manager.advance(0.6)
	var before_save: Dictionary = gm.stress_manager.serialize().duplicate(true)
	expect(gm.session_manager.save_current_game(gm), "save active episode")
	gm.stress_manager.advance(0.9)
	expect(gm.continue_game(), "load active episode")
	gm.timer_manager.timer.stop()
	expect(JSON.stringify(before_save) == JSON.stringify(gm.stress_manager.serialize()), "exact stress state restored")
	var count_before: int = gm.get_step_count()
	gm.move_player(Vector2i.RIGHT)
	expect(gm.get_step_count() == count_before, "loaded episode still blocks input")
	gm.stress_manager.advance(float(before_save["remaining"]))
	expect(gm.stress_manager.stress == 0 and not gm.stress_manager.is_seizing, "loaded episode completes")
	# 9. Legacy save with no stress field remains loadable.
	var saved: Dictionary = gm.save_manager.load_game()
	saved.erase("stress_system")
	var file: FileAccess = FileAccess.open(gm.save_manager.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	expect(gm.continue_game(), "legacy save loads")
	gm.timer_manager.timer.stop()
	expect(gm.stress_manager.stress == 0 and not gm.stress_manager.is_seizing, "legacy save starts at zero")
	# 10. Time-up stops involuntary movement and emits one terminal result.
	fixture()
	begin_episode()
	gm.timer_manager.remaining_time = 0
	gm._on_time_up()
	var final_position: Vector2i = gm.get_player_position()
	gm.stress_manager.advance(10.0)
	expect(gm.get_player_position() == final_position, "no movement after game end")
	expect(not gm.stress_manager.active and not gm.stress_manager.is_seizing, "stress stops at game end")
	expect(finished_count == 1, "one finish signal")
	# 11. Consumed keys/opened doors during a forced route keep latest mechanics.
	fixture(11, 11)
	for y in range(1, 10):
		for x in range(1, 10):
			gm.maze_manager.set_cell(Vector2i(x, y), "#")
	for x in range(1, 6):
		gm.maze_manager.set_cell(Vector2i(x, 1), ".")
	gm.maze_manager.set_cell(Vector2i(1, 1), "S")
	gm.maze_manager.set_cell(Vector2i(2, 1), "K")
	gm.maze_manager.set_cell(Vector2i(3, 1), "D")
	gm.maze_manager.set_cell(Vector2i(4, 1), "T")
	begin_episode()
	gm.stress_manager.advance(3.0)
	expect(gm.maze_manager.get_cell(Vector2i(2, 1)) == ".", "forced move consumes K tile")
	expect(gm.maze_manager.get_cell(Vector2i(3, 1)) == ".", "forced move opens D permanently")
	expect(gm.get_key_count() == 0, "forced move spends one key")
	expect(gm.get_move_count() - gm.get_step_count() == 5, "forced key-door route reaches trap once")
	# A geometrically nearby trap may require a long detour; still enter within 3 s.
	fixture(21, 21)
	for y in range(1, 20):
		for x in range(1, 20):
			gm.maze_manager.set_cell(Vector2i(x, y), "#")
	for y in range(1, 19):
		gm.maze_manager.set_cell(Vector2i(1, y), ".")
		gm.maze_manager.set_cell(Vector2i(3, y), ".")
	gm.maze_manager.set_cell(Vector2i(2, 18), ".")
	gm.maze_manager.set_cell(Vector2i(1, 1), "S")
	gm.maze_manager.set_cell(Vector2i(3, 1), "T")
	begin_episode()
	expect(gm.stress_manager.forced_path.size() > 30, "long detour selected")
	gm.stress_manager.advance(3.0)
	expect(gm.get_move_count() - gm.get_step_count() == 5, "long detour hits trap exactly once in three seconds")
	expect(not gm.stress_manager.is_seizing, "long detour doesn't extend episode")
	# Multiple nearby traps: choose one, don't step on a second during wandering.
	fixture()
	gm.maze_manager.set_cell(Vector2i(2, 1), "T")
	gm.maze_manager.set_cell(Vector2i(1, 2), "T")
	begin_episode()
	gm.stress_manager.advance(3.0)
	expect(gm.get_move_count() - gm.get_step_count() == 5, "only one of multiple nearby traps")
	# Even fully blocked movement doesn't prevent the three-second state timeout.
	fixture()
	gm.maze_manager.set_cell(Vector2i(2, 1), "#")
	gm.maze_manager.set_cell(Vector2i(1, 2), "#")
	begin_episode()
	gm.stress_manager.advance(3.0)
	expect(not gm.stress_manager.is_seizing and gm.stress_manager.stress == 0, "blocked episode still finishes")
	# 12. Generated 21x21 map also has five overlays without changing K/D/T/R.
	gm.maze_registry.select_maze("maze_01")
	var generated: Dictionary = gm.generate_maze()
	expect(generated.get("success", false), "original generator integration")
	if generated.get("success", false):
		expect(gm.start_game("stress"), "generated maze starts")
		gm.timer_manager.timer.stop()
		expect(gm.stress_manager.torches.positions.size() == 5, "generated maze five torches")
	print("STRESS_TEST_RESULT checks=", checks, " failures=", failures.size(), " sampled_episodes=", episodes)
	for failure in failures:
		print("FAILED: ", failure)
	gm.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
