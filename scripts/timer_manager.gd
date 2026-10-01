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
	timer.stop()
	timer.paused = false

	remaining_time = maxi(seconds, 0)
	time_changed.emit()

	if remaining_time == 0:
		time_up.emit()
		return

	timer.start()


func pause_timer() -> void:
	timer.paused = true



func stop_timer() -> void:
	timer.stop()
	timer.paused = false


func _on_timeout() -> void:
	remaining_time = maxi(remaining_time - 1, 0)

	if remaining_time == 0:
		timer.stop()

	time_changed.emit()

	if remaining_time == 0:
		time_up.emit()
