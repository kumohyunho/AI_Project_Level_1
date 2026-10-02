extends Node


var MazeManagerScript = preload(
	"res://scripts/maze_manager.gd"
)


func analyze(game_manager) -> Dictionary:
	var result: Dictionary = {
		"valid": false,
		"error": "",
		"actual_steps": 0,
		"record_moves": 0,
		"optimal_steps": -1,
		"extra_steps": 0,
		"efficiency": 0.0,
		"unique_visited": 0,
		"walkable_cells": 0,
		"exploration_rate": 0.0
	}

	var maze_path: String = (
		game_manager.get_current_maze_path()
	)

	if maze_path.is_empty():
		result["error"] = "현재 미로 경로가 없습니다."
		return result

	# 현재 플레이에서는 K가 획득되면 '.'으로 바뀌기 때문에,
	# 원본 TXT를 다시 불러와 분석용 미로를 별도로 만든다.
	var analysis_maze = MazeManagerScript.new()

	if not analysis_maze.load_maze(maze_path):
		analysis_maze.free()
		result["error"] = "분석용 미로를 불러올 수 없습니다."
		return result

	var optimal_path: Array[Vector2i] = (
	game_manager.bfs_solver.find_path(
		analysis_maze,
		analysis_maze.start_position,
		0
		)
	)

	if optimal_path.is_empty():
		analysis_maze.free()
		result["error"] = "BFS 최단 경로를 계산할 수 없습니다."
		return result

	var actual_steps: int = (
		game_manager.get_step_count()
	)

	var record_moves: int = (
		game_manager.get_move_count()
	)

	var optimal_steps: int = max(
		optimal_path.size() - 1,
		0
	)

	var extra_steps: int = max(
		actual_steps - optimal_steps,
		0
	)

	var efficiency: float = 0.0

	if actual_steps > 0:
		efficiency = clamp(
			float(optimal_steps)
			/ float(actual_steps)
			* 100.0,
			0.0,
			100.0
		)

	var unique_visited: int = (
		game_manager.get_visited_path().size()
	)

	var walkable_cells: int = (
		_count_walkable_cells(
			analysis_maze.maze
		)
	)

	var exploration_rate: float = 0.0

	if walkable_cells > 0:
		exploration_rate = clamp(
			float(unique_visited)
			/ float(walkable_cells)
			* 100.0,
			0.0,
			100.0
		)

	analysis_maze.free()
	result["valid"] = true
	result["actual_steps"] = actual_steps
	result["record_moves"] = record_moves
	result["optimal_steps"] = optimal_steps
	result["extra_steps"] = extra_steps
	result["efficiency"] = efficiency
	result["unique_visited"] = unique_visited
	result["walkable_cells"] = walkable_cells
	result["exploration_rate"] = exploration_rate

	return result


func build_result_text(
	game_manager,
	completed: bool
) -> String:

	var analysis: Dictionary = analyze(
		game_manager
	)

	if not analysis.get("valid", false):
		return (
			"[ 경로 분석 ]\n"
			+ "분석 실패 : "
			+ str(analysis.get("error", "알 수 없는 오류"))
		)

	var actual_steps: int = int(
		analysis["actual_steps"]
	)

	var record_moves: int = int(
		analysis["record_moves"]
	)

	var optimal_steps: int = int(
		analysis["optimal_steps"]
	)

	var extra_steps: int = int(
		analysis["extra_steps"]
	)

	var unique_visited: int = int(
		analysis["unique_visited"]
	)

	var walkable_cells: int = int(
		analysis["walkable_cells"]
	)

	var efficiency: float = float(
		analysis["efficiency"]
	)

	var exploration_rate: float = float(
		analysis["exploration_rate"]
	)

	var text: String = (
		"[ 마지막 스테이지 경로 분석 ]"
		if game_manager.current_game_mode == "stage"
		else "[ 경로 분석 ]"
	)

	text += (
		"\n실제 이동 : "
		+ str(actual_steps)
		+ "회"
	)

	text += (
		"\n기록 이동 : "
		+ str(record_moves)
		+ "회"
	)

	text += (
		"\nBFS 최단 이동 : "
		+ str(optimal_steps)
		+ "회"
	)

	if completed:
		text += (
			"\n우회 이동 : +"
			+ str(extra_steps)
			+ "회"
		)

		text += (
			"\n경로 효율 : "
			+ ("%.1f" % efficiency)
			+ "%"
		)

	else:
		text += (
			"\n경로 효율 : 완주 실패로 계산 제외"
		)

	text += (
		"\n탐색한 칸 : "
		+ str(unique_visited)
		+ " / "
		+ str(walkable_cells)
	)

	text += (
		"\n탐색 비율 : "
		+ ("%.1f" % exploration_rate)
		+ "%"
	)

	return text


func _count_walkable_cells(
	maze: Array
) -> int:

	var count: int = 0

	for row_value in maze:
		var row: Array = row_value

		for cell_value in row:
			if str(cell_value) != "#":
				count += 1

	return count
