extends SceneTree

var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func run() -> void:
	var main = load("res://scripts/main.gd").new()
	root.add_child(main)
	await process_frame
	var gm = main.game_manager
	expect(gm.start_game("stress"), "start stress")
	gm.pause_game()
	gm.stress_manager.stress = 8
	gm.stress_manager.second_clock = 0.45
	var snapshot: Dictionary = gm.stress_manager.serialize()
	var old_position: Vector2i = gm.get_player_position()
	gm.save_manager.delete_save()
	expect(not gm.continue_game(), "missing save must fail")
	expect(gm.stress_manager.active and gm.stress_manager.paused, "failed continue preserves paused session")
	expect(gm.stress_manager.serialize() == snapshot, "failed continue preserves stress")
	expect(gm.get_player_position() == old_position, "failed continue preserves player")
	expect(gm.resume_game(), "resume after failed continue")
	gm.pause_game()
	expect(not gm.start_game("stage"), "stage without maps fails")
	expect(gm.current_game_mode == "stress", "failed start preserves mode")
	expect(gm.stress_manager.serialize() == snapshot, "failed start preserves stress")
	expect(gm.resume_game(), "resume after failed stage start")
	gm.pause_game()
	var bad := FileAccess.open(gm.save_manager.SAVE_PATH, FileAccess.WRITE)
	bad.store_string('{"maze_id":"maze_01"}')
	bad.close()
	expect(not gm.continue_game(), "incomplete save fails")
	expect(gm.resume_game(), "incomplete save preserves resume")
	gm.pause_game()
	expect(gm.save_current_game(), "save maze1")
	gm.maze_registry.select_maze("maze_02")
	expect(gm.start_game("normal"), "start maze2")
	gm.pause_game()
	expect(gm.continue_game(), "load maze1 while maze2 paused")
	expect(gm.get_current_maze_id() == "maze_01", "saved maze restored")
	expect(gm.current_game_mode == "stress" and gm.stress_manager.stress == 8, "saved mode/stress restored")
	gm.pause_game()

	var lines: Array[String] = ["##########", "#SKDDE####"]
	for i in range(8):
		lines.append("##########")
	var validator = gm.maze_creation_manager.validator
	expect(not validator.validate_lines(lines)["valid"], "one key cannot open two doors")
	lines[1] = "#SKKDDE###"
	expect(validator.validate_lines(lines)["valid"], "two keys open two doors")

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in range(5):
		gm.route_analysis_manager.analyze(gm)
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	expect(orphan_before == orphan_after, "analysis does not leak orphan nodes")

	main.show_menu()
	await process_frame
	await process_frame
	var menu_height: float = main.ui_manager.menu_panel.size.y
	main.ui_manager.set_menu_info("미로 검사 실패\n" + "잘못된 문자입니다.\n".repeat(100))
	await process_frame
	await process_frame
	expect(main.ui_manager.menu_panel.size.y <= menu_height + 1, "long messages do not grow menu")
	expect(main.ui_manager.info_popup.visible, "detail popup visible")
	expect(main.ui_manager.info_popup.size.y <= 380, "detail popup height bounded")
	expect(main.ui_manager.info_popup_text.get_v_scroll_bar().max_value > main.ui_manager.info_popup_text.size.y, "long details scroll")
	main.ui_manager.info_popup.hide()

	for i in range(3):
		var path: String = "user://stage_test_%d.txt" % i
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(FileAccess.get_file_as_string("res://maps/maze_01.txt"))
		file.close()
		gm.maze_registry.register_maze("generated_test_%d" % i, path)
	expect(gm.start_game("stage"), "stage starts with three maps")
	expect(gm.save_current_game(), "save stage run")
	gm.pause_game()
	expect(gm.continue_game(), "restore stage run")
	expect(gm.stage_mode_manager.active and gm.stage_mode_manager.stage_ids.size() == 3, "stage sequence restored")
	var next_id: String = gm.stage_mode_manager.stage_ids[1]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(gm.maze_registry.maze_paths[next_id]))
	gm.player_controller.player_position = gm.maze_manager.exit_position
	gm.check_exit()
	expect(gm.state_manager.finish_reason == "load_error", "stage load failure classified")
	expect(main.ui_manager.result_title_label.text == "불러오기 실패", "load failure not shown as success")
	expect(gm.state_manager.is_finished, "load error ends session")

	gm.maze_registry.select_maze("maze_01")
	expect(gm.start_game("normal"), "normal restart after error")
	gm.timer_manager.remaining_time = 0
	gm._on_time_up()
	expect(gm.state_manager.finish_reason == "timeout", "timeout classification")
	expect(main.ui_manager.result_title_label.text == "시간 초과", "timeout title")
	expect(gm.start_game("normal"), "restart after timeout")
	gm.player_controller.player_position = gm.maze_manager.exit_position
	gm.check_exit()
	expect(gm.state_manager.finish_reason == "cleared", "clear classification")
	expect(main.ui_manager.result_title_label.text == "미로 탈출 성공!", "clear title")
	main.queue_free()
	await process_frame
	print("STABILITY CHECKS: ", checks, " FAILURES: ", failures)
	quit(1 if failures else 0)
