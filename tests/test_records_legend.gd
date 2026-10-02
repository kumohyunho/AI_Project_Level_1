extends SceneTree
var checks: int = 0
var failures: int = 0

func _initialize() -> void:
	call_deferred("run")

func expect(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func frames() -> void:
	for i in range(5):
		await process_frame

func run() -> void:
	var main = load("res://scripts/main.gd").new()
	root.add_child(main)
	await frames()
	var gm = main.game_manager
	var ui = main.ui_manager
	var records = gm.record_manager
	var legacy_path: String = "user://best_records.json"
	var legacy := FileAccess.open(legacy_path, FileAccess.WRITE)
	legacy.store_string('{"maze_01":[1,2,3]}')
	legacy.close()
	var old_content: String = FileAccess.get_file_as_string(legacy_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(records.SAVE_PATH))
	expect(records.load_top_records("maze_01", "normal").is_empty(), "legacy mixed scores excluded")
	var modes: Array[String] = ["normal", "fog", "stress"]
	for i in range(3):
		ui.set_selected_game_mode(modes[i])
		main.start_game()
		expect(not gm.used_bfs, "new game resets BFS flag")
		gm.player_controller.move_count = 20 + i * 10
		gm.player_controller.player_position = gm.maze_manager.exit_position
		gm.check_exit()
		expect(records.load_top_records("maze_01", modes[i]) == [20 + i * 10], "manual clear mode score")
		expect(main.ui_manager.result_message_label.text.contains("최고 기록"), "manual new record result")
	for i in range(3):
		expect(records.load_best_record("maze_01", modes[i]) == 20 + i * 10, "separate mode best")
		ui.set_selected_game_mode(modes[i])
		main.start_game()
		expect(gm.get_current_best_record() == 20 + i * 10, "HUD mode best")
		gm.start_auto_solve()
		expect(gm.used_bfs, "BFS marks run immediately")
		gm.pause_game()
		expect(gm.save_current_game(), "save after BFS")
		gm.start_game("normal")
		gm.pause_game()
		expect(gm.continue_game(), "load BFS run")
		expect(gm.used_bfs and gm.current_game_mode == modes[i], "BFS flag and mode restored")
		gm.player_controller.move_count = 1
		gm.player_controller.player_position = gm.maze_manager.exit_position
		gm.check_exit()
		expect(records.load_top_records("maze_01", modes[i]) == [20 + i * 10], "BFS clear not ranked")
		expect(gm.get_message().contains("BFS 사용"), "BFS exclusion visible")
	expect(FileAccess.get_file_as_string(legacy_path) == old_content, "legacy file preserved")
	expect(not records.save_best_record("maze_01", 1, "stage"), "stage excluded from three rankings")

	ui.set_selected_game_mode("stress")
	main.start_game()
	gm.save_current_game()
	var data: Dictionary = gm.save_manager.load_game()
	data.erase("used_bfs")
	var saved := FileAccess.open(gm.save_manager.SAVE_PATH, FileAccess.WRITE)
	saved.store_string(JSON.stringify(data))
	saved.close()
	gm.pause_game()
	expect(gm.continue_game() and gm.used_bfs, "old save with unknown BFS history excluded")

	main.show_menu()
	main.show_top_records()
	await frames()
	var selectors: Array[Node] = main.records_popup.find_children("*", "OptionButton", true, false)
	expect(selectors.size() == 1, "ranking selector exists")
	var selector: OptionButton = selectors[0]
	expect(selector.item_count == 3, "three mode options")
	for i in range(3):
		selector.select(i)
		selector.item_selected.emit(i)
		var found: bool = false
		for label in main.records_popup.find_children("*", "Label", true, false):
			if label.text == str(20 + i * 10) + " 회":
				found = true
		expect(found, "popup switches scores " + modes[i])
	main.records_popup.hide()

	for size in [Vector2i(960, 720), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = size
		for mode in modes:
			ui.set_selected_game_mode(mode)
			main.start_game()
			gm.timer_manager.timer.stop()
			gm.stress_manager.set_process(false)
			await frames()
			expect(ui.legend_grid.get_child_count() == 4, "four legend items")
			var textures: Array = [ui.maze_renderer.key_texture, ui.maze_renderer.door_texture, ui.maze_renderer.trap_texture, ui.maze_renderer.return_texture]
			for i in range(4):
				var item = ui.legend_grid.get_child(i)
				var icon = item.get_child(0)
				expect(icon.texture == textures[i], "legend uses game texture")
				expect(ui.info_panel.get_global_rect().encloses(item.get_global_rect()), "legend inside HUD")
			expect(ui.info_panel.get_global_rect().end.y <= root.get_visible_rect().size.y + 1, "HUD inside viewport %s %s panel=%s viewport=%s" % [size, mode, ui.info_panel.get_global_rect(), root.get_visible_rect().size])
			expect(ui.info_panel.get_global_rect().encloses(ui.status_label.get_global_rect()), "status inside HUD")
			expect(ui.maze_area.get_global_rect().end.y <= ui.info_panel.position.y, "maze and HUD separate")
	await create_timer(0.2).timeout
	main.queue_free()
	await process_frame
	print("RECORD_LEGEND_CHECKS: ", checks, " FAILURES: ", failures)
	quit(1 if failures else 0)
