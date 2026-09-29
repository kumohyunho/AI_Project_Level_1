extends Node

var is_finished: bool = false
var message: String = ""


func reset() -> void:
	is_finished = false
	message = ""


func finish_game(text: String) -> void:
	is_finished = true
	message = text


func set_message(text: String) -> void:
	message = text
