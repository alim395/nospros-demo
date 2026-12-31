extends VBoxContainer

const setupPagePath : String = "res://scenes/setup/pageRes/"
#@export var pages : Array[SetupPage]

var order : Array[SetupPage]
var index := 0

func _ready() -> void:
	_load_pages()
	if order.is_empty():
		push_warning("No setup pages found in " + setupPagePath)
		return
	order.shuffle()
	_show_page()
	$Timer.timeout.connect(_on_timer_timeout)
	$Timer.start()

func _load_pages() -> void:
	for fileName in ResourceLoader.list_directory(setupPagePath):
		if not fileName.ends_with(".tres"):
			continue
		var page := load(setupPagePath + fileName) as SetupPage
		if page:
			order.append(page)

func stop() -> void:
	$Timer.stop()

func _on_timer_timeout() -> void:
	index = (index + 1) % order.size()
	_show_page()

func _show_page() -> void:
	$Title.text = order[index].title
	$Body.text = order[index].body
