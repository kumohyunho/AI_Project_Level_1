extends Node

signal time_changed
signal time_up

var timer: Timer
var remaining_time: int = 0


func _ready() -> void:
	timer = Timer.new()
	add_child(timer)

	timer.wait_time = 1.0
	timer.one_shot = false

	timer.timeout.connect(_on_timeout)


func start_timer(seconds: int) -> void:
	remaining_time = seconds

	timer.start()

	time_changed.emit()


func stop_timer() -> void:
	timer.stop()


func _on_timeout() -> void:
	remaining_time -= 1

	time_changed.emit()

	if remaining_time <= 0:
		remaining_time = 0
		timer.stop()

		time_up.emit()
