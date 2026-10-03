extends SceneTree
var failures: int = 0
var checks: int = 0
var main
func _initialize() -> void:
	call_deferred("run")
func check(value: bool, description: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(description)
func run() -> void:
	main = preload("res://scripts/main.gd").new()
	root.add_child(main)
	await process_frame
	var gm = main.game_manager
	var ui = main.ui_manager
	for mode in ["normal", "fog", "stress", "normal"]:
		ui.set_selected_game_mode(mode)
		main.start_game()
		gm.timer_manager.timer.stop()
		gm.stress_manager.set_process(false)
		check(gm.current_game_mode == mode, "actual mode " + mode)
		check(gm.stress_manager.enabled == (mode == "stress"), "stress enabled only in stress mode")
		check(ui.maze_renderer.is_fog_enabled() == (mode == "fog"), "fog independent from stress")
		check(ui.status_label.text.contains("스트레스") == (mode == "stress"), "HUD mode gating")
		check(gm.stress_manager.torches.positions.is_empty() == (mode != "stress"), "torch mode gating")
		if mode != "stress":
			gm.stress_manager.advance(50.0)
			check(gm.stress_manager.stress == 0 and not gm.stress_manager.is_seizing, "normal/fog no stress or episodes")
			gm.stress_manager._begin_episode()
			check(not gm.stress_manager.is_seizing, "disabled episode guard")
		var before: int = gm.get_step_count()
		gm.move_player(Vector2i.RIGHT)
		check(gm.get_step_count() == before + 1, "movement works " + mode)
		main.show_menu()
		ui.set_selected_game_mode("fog" if mode != "fog" else "stress")
		main.resume_game()
		check(ui.selected_game_mode == mode and gm.current_game_mode == mode, "resume preserves active mode")
		gm.save_current_game()
		var data: Dictionary = gm.save_manager.load_game()
		check(data.get("game_mode", "") == mode, "save records mode")
		ui.set_selected_game_mode("normal" if mode == "stress" else "stress")
		main.show_menu()
		main.continue_game()
		gm.timer_manager.timer.stop()
		check(ui.selected_game_mode == mode and gm.current_game_mode == mode, "continue restores UI and mode")
		check(gm.stress_manager.enabled == (mode == "stress"), "continue restores enabled flag")
	# Checkbox toggles combine modes and keep the popup open.
	main.show_menu()
	ui.set_selected_game_mode("normal")
	ui.show_mode_popup()
	ui.stress_mode_button.button_pressed = true
	check(ui.selected_game_mode == "stress", "stress checkbox selects stress")
	check(ui.mode_overlay.visible, "stress toggle keeps popup open")
	ui.fog_mode_button.button_pressed = true
	check(ui.selected_game_mode == "fog+stress", "fog and stress combine")
	ui.stage_mode_button.button_pressed = true
	check(ui.selected_game_mode == "fog+stress+stage", "all three checkboxes combine")
	check(ui.mode_overlay.visible, "combined selection keeps popup open")
	ui.stress_mode_button.button_pressed = false
	check(ui.selected_game_mode == "fog+stage", "unchecking stress preserves other modes")
	ui.normal_mode_button.pressed.emit()
	check(ui.selected_game_mode == "normal", "normal button clears combined mode")
	check(not ui.fog_mode_button.button_pressed and not ui.stress_mode_button.button_pressed and not ui.stage_mode_button.button_pressed, "normal button clears all checkboxes")
	ui.stress_mode_button.button_pressed = true
	ui.hide_mode_popup()
	main.start_game()
	gm.timer_manager.timer.stop()
	check(gm.stress_manager.enabled, "stress checkbox followed by start")
	gm.save_current_game()
	var legacy: Dictionary = gm.save_manager.load_game()
	legacy.erase("game_mode")
	var file: FileAccess = FileAccess.open(gm.save_manager.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	main.show_menu()
	main.continue_game()
	gm.timer_manager.timer.stop()
	check(gm.current_game_mode == "normal" and not gm.stress_manager.enabled, "legacy mode-less save defaults to normal")
	print("MODE_SELECTION_TEST checks=", checks, " failures=", failures)
	main.queue_free()
	await process_frame
	quit(0 if failures == 0 else 1)
