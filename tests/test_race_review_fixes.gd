extends SceneTree

var checks: int = 0
var failures: int = 0
var preparation_frames: int = 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func set_maze(gm, lines: Array[String]) -> void:
	gm.maze_manager.maze.clear()
	for y in range(lines.size()):
		var row: Array = []
		for x in range(lines[y].length()):
			var cell: String = lines[y][x]
			row.append(cell)
			if cell == "S": gm.maze_manager.start_position = Vector2i(x, y)
			if cell == "E": gm.maze_manager.exit_position = Vector2i(x, y)
		gm.maze_manager.maze.append(row)
	gm.player_controller.reset(gm.maze_manager.start_position)
	gm.key_door_manager.reset()
	gm.state_manager.reset()
	gm.race_manager.stop_mode()
	gm.race_manager.mode_enabled = true
	gm.race_manager.running = true
	gm.timer_manager.start_timer(60)
	gm.stress_manager.start_session(false)

func count_preparation_frames() -> void:
	preparation_frames += 1

func run() -> void:
	var main = load("res://scripts/main.gd").new()
	root.add_child(main)
	await process_frame
	var gm = main.game_manager
	var race = gm.race_manager

	# A trapped player can pass; AI still takes one legal step.
	set_maze(gm, ["#######", "#S#..E#", "###.###", "#######"])
	race.ai_position = Vector2i(3, 2)
	race.ai_start_position = race.ai_position
	var before: Vector2i = gm.get_player_position()
	expect(not race.handle_player_turn(gm, Vector2i.RIGHT), "blocked move remains invalid")
	expect(race.pass_player_turn(gm), "trapped player can pass")
	expect(race.ai_position == Vector2i(3, 1), "AI advances on pass")
	expect(gm.get_player_position() == before and gm.player_controller.step_count == 0, "pass does not move/count player")
	expect(race.get_player_trail().is_empty(), "pass does not create player trail")
	main.is_in_menu = false
	var pass_key := InputEventKey.new()
	pass_key.keycode = KEY_SPACE
	pass_key.pressed = true
	main._input(pass_key)
	expect(race.ai_position == Vector2i(4, 1) and race.ai_step_count == 2, "Space dispatches exactly one AI turn")
	pass_key.echo = true
	main._input(pass_key)
	expect(race.ai_step_count == 2, "held Space echo does not repeat turns")
	gm.pause_game()
	expect(not race.pass_player_turn(gm), "paused race rejects pass")
	gm.resume_game()
	gm.timer_manager.remaining_time = 0
	expect(not race.pass_player_turn(gm), "expired race rejects pass")

	# R cannot teleport player onto AI; rejection occurs before counting movement.
	set_maze(gm, ["#######", "#S.R.E#", "#######"])
	gm.player_controller.player_position = Vector2i(2, 1)
	race.ai_position = Vector2i(1, 1)
	race.ai_start_position = Vector2i(4, 1)
	expect(not race.handle_player_turn(gm, Vector2i.RIGHT), "player R rejects occupied destination")
	expect(gm.get_player_position() == Vector2i(2, 1) and gm.player_controller.step_count == 0, "rejected R preserves player")

	# The only AI route uses R: blocked reset must make that route unavailable.
	set_maze(gm, ["########", "#S.E####", "#####.R#", "########"])
	race.ai_position = Vector2i(5, 2)
	race.ai_start_position = Vector2i(2, 1)
	var maze_before: Array = gm.maze_manager.maze.duplicate(true)
	var open_path: Array[Vector2i] = race.race_pathfinder.find_path(gm.maze_manager, race.ai_position, 0, [], race.ai_start_position)
	expect(open_path.size() == 3 and open_path[1] == Vector2i(6, 2), "R path counts one transition")
	var blocked: Array[Vector2i] = [race.ai_start_position]
	expect(race.race_pathfinder.find_path(gm.maze_manager, race.ai_position, 0, blocked, race.ai_start_position).is_empty(), "BFS rejects blocked R reset")
	expect(gm.maze_manager.maze == maze_before, "race BFS never mutates shared maze")
	gm.player_controller.player_position = race.ai_start_position
	var ai_before: Vector2i = race.ai_position
	race.pass_player_turn(gm)
	expect(race.ai_position == ai_before, "AI waits instead of teleporting onto player")
	gm.player_controller.player_position = Vector2i(1, 1)
	race.trail_manager.record_player_move(Vector2i(2, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(1, 1), Vector2i(3, 1))
	race.pass_player_turn(gm)
	expect(race.ai_position == ai_before, "AI waits when reset has opponent trail")
	race.trail_manager.reset()
	race.pass_player_turn(gm)
	expect(race.ai_position == race.ai_start_position, "AI resets normally after obstacle removed")

	# Default BFS callers retain key/door and R behavior.
	set_maze(gm, ["########", "#SKD.E##", "########"])
	var legal: Array[Vector2i] = gm.bfs_solver.find_path(gm.maze_manager, gm.maze_manager.start_position, 0)
	expect(legal.size() - 1 == 4, "default BFS collects key before door")
	gm.maze_manager.set_cell(Vector2i(2, 1), ".")
	expect(gm.bfs_solver.find_path(gm.maze_manager, gm.maze_manager.start_position, 0).is_empty(), "default BFS rejects locked door without key")

	# Invalid new/load requests must preserve paused race data.
	gm.maze_registry.select_maze("maze_01")
	expect(await gm.start_race_game(), "stock maze can start race")
	gm.pause_game()
	ai_before = race.ai_position
	var initial_player: int = race.get_player_initial_distance()
	var initial_ai: int = race.get_ai_initial_distance()
	expect(initial_player >= 0 and initial_ai >= 0, "initial distances are cached")
	var expected_p: Array[Vector2i] = race.race_pathfinder.find_path(gm.maze_manager, gm.maze_manager.start_position, 0, [], gm.maze_manager.start_position)
	var expected_ai: Array[Vector2i] = race.race_pathfinder.find_path(gm.maze_manager, race.ai_start_position, 0, [], race.ai_start_position)
	expect(initial_player == expected_p.size() - 1 and initial_ai == expected_ai.size() - 1, "cached distances use legal K/D/R paths")
	gm.save_manager.delete_save()
	expect(not gm.continue_game(), "missing save is rejected")
	expect(race.running and race.ai_position == ai_before and gm.timer_manager.timer.paused, "failed continue preserves race")
	gm.maze_registry.register_maze("review_missing", "user://does_not_exist_review.txt")
	gm.maze_registry.select_maze("review_missing")
	expect(not gm.start_game("normal"), "invalid normal start rejected")
	expect(race.running and race.ai_position == ai_before, "failed normal start preserves AI")
	expect(not await gm.start_race_game(), "invalid race start rejected")
	expect(race.running and race.ai_position == ai_before, "failed race validation preserves AI")
	expect(gm.resume_game(), "old race resumes after failed requests")
	expect(race.get_player_initial_distance() == initial_player and race.get_ai_initial_distance() == initial_ai, "cached distances survive refresh/failure")
	var original_rows: Array = gm.maze_manager.maze
	gm.maze_manager.maze = []
	expect(race.get_player_initial_distance() == initial_player and race.get_ai_initial_distance() == initial_ai, "getters do not search current maze")
	gm.maze_manager.maze = original_rows

	# UI preparation actually yields, locks all buttons, and does not spend game time.
	main.show_menu()
	main.ui_manager.record_button.disabled = true
	main._set_race_setup_busy(true)
	expect(main.race_ui_manager.race_button.disabled and main.ui_manager.resume_button.disabled, "preparation locks race and resume buttons")
	expect(not main.ui_manager.custom_file_input.editable, "preparation locks file input")
	main._set_race_setup_busy(false)
	expect(main.ui_manager.record_button.disabled, "preparation restores previously disabled button")
	expect(not main.race_ui_manager.race_button.disabled, "preparation restores race button")
	gm.maze_registry.select_maze("maze_01")
	process_frame.connect(count_preparation_frames)
	await main.start_race_game()
	process_frame.disconnect(count_preparation_frames)
	expect(preparation_frames >= 2, "preparation yields to render frames")
	expect(not main._race_setup_in_progress and not main.is_in_menu, "preparation ends in playable game")
	expect(gm.timer_manager.remaining_time == 60 and not gm.timer_manager.timer.paused, "race receives full 60 seconds")
	gm.pause_game()
	var saved_position: Vector2i = race.ai_position
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	main._input(key)
	expect(race.ai_position == saved_position, "Space does not advance paused race")
	race.stop_mode()
	expect(race.get_player_initial_distance() == -1 and race.get_ai_initial_distance() == -1, "stop clears cached distances")
	# A wider open map must yield during candidate evaluation itself.
	var wide_lines: Array[String] = []
	wide_lines.append("#".repeat(22))
	wide_lines.append("#S" + ".".repeat(19) + "#")
	for y in range(18): wide_lines.append("#" + ".".repeat(20) + "#")
	wide_lines.append("#" + ".".repeat(19) + "E#")
	wide_lines.append("#".repeat(22))
	set_maze(gm, wide_lines)
	gm.timer_manager.pause_timer()
	preparation_frames = 0
	process_frame.connect(count_preparation_frames)
	var selected: Vector2i = await race._select_ai_start_position(gm)
	process_frame.disconnect(count_preparation_frames)
	expect(selected != Vector2i(-1, -1), "large map still finds an AI start")
	expect(preparation_frames > 0, "candidate evaluation yields across frames")
	expect(gm.timer_manager.remaining_time == 60, "candidate evaluation does not consume paused timer")
	main.queue_free()
	await process_frame
	print("RACE_REVIEW_TESTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
