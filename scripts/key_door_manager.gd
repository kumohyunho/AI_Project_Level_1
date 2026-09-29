extends Node

var has_key: bool = false


func reset() -> void:
	has_key = false


func can_enter(cell: String) -> bool:
	if cell == "D" and not has_key:
		return false

	return true


func process_cell(cell: String) -> String:
	if cell == "K":
		has_key = true
		return "열쇠를 획득했습니다!"

	if cell == "D" and has_key:
		return "잠긴 문을 열었습니다!"

	return ""
