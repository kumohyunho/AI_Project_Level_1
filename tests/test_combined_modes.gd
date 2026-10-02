extends SceneTree
var failures: int = 0
var checks: int = 0
func _initialize() -> void:
	call_deferred("run")
func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)
func frames() -> void:
	for i in range(8):
		await process_frame
func run() -> void:
	var main = load("res://scripts/main.gd").new()
	root.add_child(main)
	await frames()
	var gm = main.game_manager
	var ui = main.ui_manager
	var rules = load("res://scripts/mode_rules.gd")
	for i in range(3):
		var path: String = "user://combo_%d.txt" % i
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(FileAccess.get_file_as_string("res://maps/maze_01.txt"))
		f.close()
		gm.maze_registry.register_maze("generated_combo_%d" % i, path)
	var modes: Array[String] = ["normal", "fog", "stress", "stage", "fog+stress", "fog+stage", "stress+stage", "fog+stress+stage"]
	for mode in modes:
		gm.maze_registry.select_maze("maze_01")
		ui.set_selected_game_mode(mode)
		main.start_game()
		gm.timer_manager.stop_timer()
		gm.stress_manager.set_process(false)
		await frames()
		var fog: bool = rules.has_feature(mode, "fog")
		var stress: bool = rules.has_feature(mode, "stress")
		var stage: bool = rules.has_feature(mode, "stage")
		expect(gm.current_game_mode == mode, "mode " + mode)
		expect(ui.maze_renderer.is_fog_enabled() == fog, "fog " + mode)
		expect(gm.stress_manager.enabled == stress, "stress " + mode)
		expect(gm.stage_mode_manager.active == stage, "stage " + mode)
		expect(gm.stress_manager.torches.positions.is_empty() == not stress, "torches " + mode)
		expect(ui.info_panel.get_global_rect().end.y <= root.get_visible_rect().size.y + 1, "HUD bounds " + mode)
		expect(ui.info_panel.get_global_rect().encloses(ui.legend_grid.get_global_rect()), "legend bounds " + mode)
		gm.stress_manager.stress = 7 if stress else 0
		gm.timer_manager.remaining_time = 37
		gm.used_bfs = true
		expect(gm.save_current_game(), "save " + mode)
		ui.set_selected_game_mode("normal")
		main.continue_game()
		gm.timer_manager.stop_timer()
		gm.stress_manager.set_process(false)
		expect(gm.current_game_mode == mode and ui.selected_game_mode == mode, "restore combination " + mode)
		expect(gm.used_bfs, "restore BFS " + mode)
		expect(ui.fog_mode_button.button_pressed == fog and ui.stress_mode_button.button_pressed == stress and ui.stage_mode_button.button_pressed == stage, "restore checkboxes " + mode)
		expect(gm.stress_manager.stress == (7 if stress else 0), "restore stress " + mode)
		if stage:
			var ids: Array[String] = gm.stage_mode_manager.get_stage_ids()
			gm.player_controller.player_position = gm.maze_manager.exit_position
			gm.check_exit()
			gm.timer_manager.stop_timer()
			expect(gm.get_stage_number() == 2 and gm.get_current_maze_id() == ids[1], "advance " + mode)
			expect(gm.stress_manager.enabled == stress and gm.stress_manager.stress == 0, "next stage stress reset " + mode)
			expect(gm.get_remaining_time() == 37, "shared time " + mode)
			expect(gm.used_bfs, "BFS flag survives next stage " + mode)
			expect(ui.maze_renderer.is_fog_enabled() == fog, "next stage fog " + mode)
			for i in range(2):
				gm.player_controller.player_position = gm.maze_manager.exit_position
				gm.check_exit()
				gm.timer_manager.stop_timer()
			expect(gm.get_is_finished() and not gm.stage_mode_manager.active, "three stages finish " + mode)
			expect(ui.result_title_label.text == "연속 스테이지 완료!", "combined stage result " + mode)
	main.show_menu()
	ui.set_selected_game_mode("normal")
	ui.show_mode_popup()
	ui.fog_mode_button.button_pressed = true
	ui.stress_mode_button.button_pressed = true
	ui.stage_mode_button.button_pressed = true
	expect(ui.selected_game_mode == "fog+stress+stage" and ui.mode_overlay.visible, "checkboxes combine without closing")
	ui.mode_close_button.pressed.emit()
	expect(not ui.mode_overlay.visible, "done closes popup")
	ui.normal_mode_button.pressed.emit()
	expect(ui.selected_game_mode == "normal" and not ui.fog_mode_button.button_pressed and not ui.stress_mode_button.button_pressed and not ui.stage_mode_button.button_pressed, "clear all")
	expect(rules.normalize("stage+stress+fog") == "fog+stress+stage", "canonical ordering")
	var record = gm.record_manager
	record.save_best_record("combo_test", 30, "fog+stress")
	expect(record.load_best_record("combo_test", "normal") == -1 and record.load_best_record("combo_test", "stress") == -1, "combined records isolated")
	expect(record.load_best_record("combo_test", "fog+stress") == 30, "combined ranking")
	expect(not record.save_best_record("combo_test", 1, "fog+stress+stage"), "stage ranking excluded")
	main.queue_free()
	await process_frame
	print("COMBINED_MODES checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
