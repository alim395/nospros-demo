extends Panel
class_name WebPage

@export var backgroundColor : Color = Color.WHITE
@export var tiled : bool = false
@export var tileTexture : Texture2D
@export var websiteName : String = "exampleName"
@export var address : String = "http://www.example.com/index.php"
## Delay before content begins loading in seconds.
@export var initDelay : float = 0.4
@export var tileDelay : float = 1.0
@export var imageDelay : float = 0.33
@export var defaultTheme : Theme
@export var skip : bool = false

# Content
var contentContainer : BoxContainer
var webTexts : Array[RichTextLabel]
var webImages : Array[TextureRect]
var numContent : int = 0
var progress : int = 0

# Cache Properties
@export var tileCacheable : bool = false
@export var tileCacheKey : String = ""
@export_range(0.1, 1.0) var cachedSpeedScale : float = 0.6
var bypassCache : bool = false
var _delayScale : float = 1.0

var webPanels : Array[WebPanel]
var _panelTexts : Dictionary[WebPanel, Array] = {}
var _panelImages : Dictionary[WebPanel, Array] = {}
var _startedPanelImages : Array[TextureRect] = []   # so Stop can cancel them
var _stopped : bool = false

var isLoading : bool = true
signal item_loaded
signal load_finished

signal requestPage(pageName)
signal requestDownload(downloadKey)

const DOWNLOAD_PREFIX : String = "download:"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Apply theme if no parents
	if not self.get_parent().get_parent():
		theme = defaultTheme
	else:
		theme = null

	# Get Content
	contentContainer = $ScrollContainer/MarginContainer/webPageContainer
	_collect(contentContainer)
	_computeDelayScale()
	
	# Background: plain color first, tiles pop in (instantly if cached)
	applyFlatBackground()
	if tiled and tileTexture:
		loadTiledBackground()
	elif tiled:
		push_warning("WebPage '%s': tiled is on but tileTexture is empty, using backgroundColor" % websiteName)

	loadContent()
	#print_tree_pretty()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	if progress < numContent:
		isLoading = true
	else:
		isLoading = false

func _collect(node : Node, panel : WebPanel = null) -> void:
	for c in node.get_children():
		if _isLocked(c):
			c.visible = false
			continue
		if c is RichTextLabel:
			c.visible = false
			numContent += 1
			if panel:
				_panelTexts[panel].append(c)
			else:
				webTexts.append(c)
		elif c is TextureRect:
			c.visible = false
			numContent += 1
			if panel:
				_panelImages[panel].append(c)
			else:
				webImages.append(c)
		elif c is Container:
			var target : WebPanel = panel
			if c is WebPanel and panel == null and not skip:
				var wp : WebPanel = c as WebPanel
				if not _panelCached(wp):
					wp.hold()
				webPanels.append(wp)
				_panelTexts[wp] = []
				_panelImages[wp] = []
				target = wp
			_collect(c, target)

# Check for Secret Tag
func _isLocked(n : Node) -> bool:
	if not n.has_meta("requiresSecret"):
		return false
	return not globalParameters.isSecretUnlocked(str(n.get_meta("requiresSecret")))

func applyFlatBackground() -> void:
	var styleBox : StyleBoxFlat = get_theme_stylebox("panel").duplicate()
	styleBox.set("bg_color", backgroundColor)
	add_theme_stylebox_override("panel", styleBox)

func loadTiledBackground() -> void:
	if not (skip or _tileCached()):
		await get_tree().create_timer(tileDelay * _delayScale).timeout
		if not is_inside_tree():
			return
		if tileCacheable:
			WebDirectory.markCached(_tileKey())   # a real load just finished
	applyTiledBackground()

func applyTiledBackground() -> void:
	var tileBox := StyleBoxTexture.new()
	tileBox.texture = tileTexture
	# Margins stay at 0, so the whole texture is the "center" patch, which tiles
	tileBox.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	tileBox.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	add_theme_stylebox_override("panel", tileBox)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func revealPanels(from : Node) -> void:
	var p : Node = from.get_parent()
	while p and p != contentContainer:
		if p is WebPanel:
			(p as WebPanel).reveal()
		p = p.get_parent()

func loadContent() -> void:
	print("Loading Content...")
	await get_tree().create_timer(initDelay * _delayScale).timeout
	for t in webTexts:
		t.visible = true
		incrementProgress()
	for p : WebPanel in webPanels.duplicate():
		loadPanel(p)
	if not skip:
		await get_tree().create_timer(initDelay * _delayScale).timeout
	for i in webImages:
		startImage(i)

func startImage(i : TextureRect) -> void:
	i.visible = true
	var wi : WebImage = i as WebImage
	if skip or _imageCached(i):
		wi.skip_load() # GIFs start animating via load_finished
		incrementProgress()
		return
	wi.loadTimeScale = _delayScale
	wi.load_finished.connect(incrementProgress)
	wi.start_load()

func loadPanel(p : WebPanel) -> void:
	await get_tree().create_timer(p.revealDelay * _delayScale).timeout
	if _stopped or not webPanels.has(p):
		return

	for t in _panelTexts[p]:
		t.visible = true
		incrementProgress()
	_panelTexts[p].clear()

	showPanelTexture(p)

	await get_tree().create_timer(initDelay * _delayScale).timeout
	if _stopped:
		return
	for i in _panelImages[p]:
		_startedPanelImages.append(i)
		startImage(i)


func showPanelTexture(p : WebPanel) -> void:
	var wasHeld : bool = p.isHeld()
	if wasHeld:   # cached panels already show their artwork, so no wait
		await get_tree().create_timer(p.textureDelay * _delayScale).timeout
	if _stopped or not webPanels.has(p):
		return
	webPanels.erase(p)
	p.showTexture()
	if wasHeld and p.cacheable:
		WebDirectory.markCached(p.getCacheKey())

func stopLoad() -> void:
	_stopped = true
	for p : WebPanel in webPanels.duplicate():
		webPanels.erase(p)
		p.showTexture()
		for t in _panelTexts[p]:
			t.visible = true
			incrementProgress()
		_panelTexts[p].clear()

	var loadingImages : Array[TextureRect] = []
	loadingImages.append_array(webImages)
	loadingImages.append_array(_startedPanelImages)
	for i in loadingImages:
		if i.is_loading():
			var imageError : ImageError = WebDirectory.imageError.instantiate()
			imageError.setText(i.altText)
			imageError.setSize(i.size.x, i.size.y)
			i.replace_by(imageError)
			i.queue_free()
			incrementProgress()
	webImages.clear()
	_startedPanelImages.clear()

func incrementProgress(i : int = 1):
	progress += i
	if progress >= numContent:
		print("All content Loaded!")
		load_finished.emit()
	else:
		item_loaded.emit()

func getProgressPercent() -> float:
	if (not isLoading) or skip:
		return 100.0
	else:
		if progress == 0.0:
			return 0.0
		#print(float(progress)/numContent)
		return float(progress)/numContent

func _tileKey() -> String:
	if tileCacheKey != "":
		return tileCacheKey
	return tileTexture.resource_path if tileTexture else ""

func _tileCached() -> bool:
	return tiled and tileTexture != null and tileCacheable \
		and not bypassCache and WebDirectory.isCached(_tileKey())

func _panelCached(p : WebPanel) -> bool:
	return p.cacheable and not bypassCache and WebDirectory.isCached(p.getCacheKey())

func _imageCached(i : TextureRect) -> bool:
	return not bypassCache and i is WebImage and (i as WebImage).isCached()

func _allImages() -> Array[TextureRect]:
	var all : Array[TextureRect] = []
	all.append_array(webImages)
	for p : WebPanel in _panelImages.keys():
		for i in _panelImages[p]:
			all.append(i)
	return all

# Adjust loading for a warm page i.e. cache hit.
func _computeDelayScale() -> void:
	_delayScale = 1.0
	if bypassCache or skip:
		return
	var warm : bool = _tileCached()
	for p : WebPanel in webPanels:
		if _panelCached(p):
			warm = true
	for i in _allImages():
		if _imageCached(i):
			warm = true
	if warm:
		_delayScale = cachedSpeedScale

func _on_body_text_meta_clicked(meta: Variant) -> void:
	var target : String = str(meta)
	print("Link clicked: ", target)
	if target.begins_with(DOWNLOAD_PREFIX):
		requestDownload.emit(target.trim_prefix(DOWNLOAD_PREFIX))
	else:
		requestPage.emit(target)
