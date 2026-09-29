extends Node

var game_finished := false
var message := ""
var record_manager := preload("res://scripts/record_manager.gd").new()
var best_record := -1

var maze_manager := preload("res://scripts/maze_manager.gd").new()

var maze_label: Label
var player_position := Vector2i.ZERO
var move_count := 0
const CURRENT_MAZE_ID := "maze_01"
const CURRENT_MAZE_PATH := "res://maps/maze_01.txt"

func _ready() -> void:
	add_child(maze_manager)
	
	best_record = record_manager.load_best_record(CURRENT_MAZE_ID)
	
	maze_manager.load_maze(CURRENT_MAZE_PATH)

	player_position = maze_manager.start_position

	maze_label = Label.new()
	add_child(maze_label)

	maze_label.position = Vector2(100, 50)
	maze_label.add_theme_font_size_override("font_size", 32)

	var font := SystemFont.new()
	font.font_names = ["Consolas", "Courier New"]
	maze_label.add_theme_font_override("font", font)

	update_maze_display()


func _input(event: InputEvent) -> void:
	var direction := Vector2i.ZERO

	if event.is_action_pressed("move_up"):
		direction = Vector2i.UP

	elif event.is_action_pressed("move_down"):
		direction = Vector2i.DOWN

	elif event.is_action_pressed("move_left"):
		direction = Vector2i.LEFT

	elif event.is_action_pressed("move_right"):
		direction = Vector2i.RIGHT

	if direction != Vector2i.ZERO:
		move_player(direction)


func move_player(direction: Vector2i) -> void:
	if game_finished:
		return

	var next_position := player_position + direction

	if maze_manager.is_walkable(next_position):
		player_position = next_position
		move_count += 1

	if player_position == maze_manager.exit_position:
		game_finished = true
		var is_new_record: bool = record_manager.save_best_record(CURRENT_MAZE_ID,move_count)

		if is_new_record:
			best_record = move_count
			message = "출구에 도착했습니다!\n새로운 최고 기록입니다!"
		else:
			best_record = record_manager.load_best_record(CURRENT_MAZE_ID)
			message = "출구에 도착했습니다!"

	update_maze_display()


func update_maze_display() -> void:
	var result := ""

	for y in range(maze_manager.maze.size()):
		for x in range(maze_manager.maze[y].size()):
			var position := Vector2i(x, y)

			if position == player_position:
				result += "P"
			else:
				result += maze_manager.maze[y][x]

		result += "\n"

	result += "\n이동 횟수: " + str(move_count)

	if best_record == -1:
		result += "\n최고 기록: 없음"
	else:
		result += "\n최고 기록: " + str(best_record)

	if message != "":
		result += "\n" + message

	maze_label.text = result
