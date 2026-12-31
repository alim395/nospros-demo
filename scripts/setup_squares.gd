extends Control

const COUNT := 5
const SPACING := 14
const STEP_TIME := 0.3
const DIM := Color("0a6a4a")
const LIT := Color("5fe05f")

var step := 0
var timer := Timer.new()

func _ready() -> void:
	timer.wait_time = STEP_TIME
	timer.timeout.connect(_on_timeout)
	add_child(timer)
	timer.start()

func stop() -> void:
	timer.stop()

func _on_timeout() -> void:
	step = (step + 1) % COUNT
	queue_redraw()

func _draw() -> void:
	for i in COUNT:
		if i == step:
			draw_rect(Rect2(i * SPACING, 0, 7, 7), LIT)
		else:
			draw_rect(Rect2(i * SPACING + 2, 2, 3, 3), DIM)
