extends Node

var is_finished: bool = false
var message: String = ""
var finish_reason: String = ""


func reset() -> void:
	is_finished = false
	finish_reason = ""
	message = ""


func finish_game(text: String, reason: String = "cleared") -> void:
	finish_reason = reason
	is_finished = true
	message = text


func set_message(text: String) -> void:
	message = text
