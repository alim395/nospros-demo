extends Control

const OUTLINE := Color("969696")
const COLORS : Array[Color] = [
	Color("519ad3"), Color("5fc6ec"), Color("9bb6d7"), Color("5fc6ec"), Color("519ad3")
]
const STEP_TIME := 0.11
const SLOTS := 15
const BLOCKS := 3
const SLOT_WIDTH := 6
const FIRST_STEP := 1 - BLOCKS

var step := FIRST_STEP
var timer := Timer.new()

func _ready() -> void:
	timer.wait_time = STEP_TIME
	timer.timeout.connect(_on_timeout)
	add_child(timer)

func start() -> void:
	step = FIRST_STEP
	queue_redraw()
	show()
	timer.start()

func stop() -> void:
	timer.stop()

func _on_timeout() -> void:
	step += 1
	if step > SLOTS:
		step = FIRST_STEP
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(2, 0, 93, 1), OUTLINE)
	draw_rect(Rect2(2, 12, 93, 1), OUTLINE)
	draw_rect(Rect2(0, 2, 1, 9), OUTLINE)
	draw_rect(Rect2(96, 2, 1, 9), OUTLINE)
	for corner in [Vector2(1, 1), Vector2(95, 1), Vector2(1, 11), Vector2(95, 11)]:
		draw_rect(Rect2(corner, Vector2.ONE), OUTLINE)

	for i in BLOCKS:
		var slot := step + i
		if slot < 0 or slot >= SLOTS:
			continue
		for c in COLORS.size():
			draw_rect(Rect2(4 + slot * SLOT_WIDTH + c, 3, 1, 7), COLORS[c])
