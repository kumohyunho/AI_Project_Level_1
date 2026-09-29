extends Node


func build_menu_info(game_manager) -> String:
	return (
		"선택된 미로: "
		+ game_manager.get_current_maze_id()
	)


func build_top_records(game_manager) -> String:
	var records: Array[int] = (
		game_manager.get_top_records()
	)

	var text: String = (
		game_manager.get_current_maze_id()
		+ " TOP 3\n"
	)

	if records.is_empty():
		text += "\n기록이 없습니다."
		return text

	for i in range(records.size()):
		text += (
			"\n"
			+ str(i + 1)
			+ "위 : "
			+ str(records[i])
			+ "회"
		)

	return text
