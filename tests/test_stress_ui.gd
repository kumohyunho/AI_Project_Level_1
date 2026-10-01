extends SceneTree
var errors: Array[String] = []
var main

func _initialize() -> void:
	call_deferred("run")

func verify(condition: bool, message: String) -> void:
	if not condition:
		errors.append(message)
		push_error(message)

func settle() -> void:
	for i in range(5):
		await process_frame

func run() -> void:
	main = preload("res://scripts/main.gd").new()
	root.add_child(main)
	await settle()
	main.ui_manager.set_selected_game_mode("stress")
	main.start_game()
	main.game_manager.timer_manager.timer.stop()
	main.game_manager.stress_manager.set_process(false)
	await settle()
	verify(main.game_manager.stress_manager.active, "stress active after UI start")
	verify(main.ui_manager.status_label.text.contains("스트레스"), "stress HUD exists")
	verify(main.ui_manager.status_label.text.contains("횃불"), "torch HUD exists")
	verify(main.ui_manager.maze_renderer.torch_positions.size() > 0, "renderer receives torches")
	for viewport_size in [Vector2i(960, 720), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = viewport_size
		main.ui_manager._on_viewport_size_changed()
		await settle()
		var ui = main.ui_manager
		verify(ui.maze_renderer.size.x <= ui.maze_area.size.x + 1.0, "maze fits horizontally " + str(viewport_size))
		verify(ui.maze_renderer.size.y <= ui.maze_area.size.y + 1.0, "maze fits vertically " + str(viewport_size))
		verify(ui.info_panel.position.y + ui.info_panel.size.y <= ui.game_root.size.y + 1.0, "HUD fits bottom " + str(viewport_size))
	# Fog still masks torch cells outside the current 5x5 area.
	main.ui_manager.selected_game_mode = "fog"
	main.ui_manager.apply_selected_game_mode()
	main.update_game_display()
	await settle()
	var renderer = main.ui_manager.maze_renderer
	verify(renderer.is_fog_enabled(), "fog mode preserved")
	verify(not renderer.is_inside_vision(Vector2i(10, 10), Vector2i(1, 1)), "fog mask remains bounded")
	main.game_manager.stress_manager._begin_episode()
	main.update_game_display()
	await settle()
	verify(renderer.player_seizing, "episode warning passed to renderer")
	verify(main.ui_manager.status_label.text.contains("조작 불가"), "episode HUD")
	main.show_menu()
	verify(main.game_manager.stress_manager.paused, "menu pauses stress")
	verify(not main.ui_manager.resume_button.disabled, "resume button enabled")
	main.resume_game()
	verify(not main.game_manager.stress_manager.paused, "resume UI resumes stress")
	main.game_manager.stress_manager.advance(3.0)
	main.update_game_display()
	await settle()
	verify(main.ui_manager.status_label.text.contains("0 / 10"), "HUD resets to zero")
	print("STRESS_UI_TEST failures=", errors.size())
	for message in errors:
		print("FAILED: ", message)
	main.queue_free()
	await process_frame
	quit(0 if errors.is_empty() else 1)
