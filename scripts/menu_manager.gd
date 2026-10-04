extends Node


func build_menu_info(game_manager) -> String:
	return (
		"선택된 미로: "
		+ game_manager.get_current_maze_id()
	)
