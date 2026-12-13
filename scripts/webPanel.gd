extends PanelContainer
class_name WebPanel

@export var revealDelay : float = 0.3
@export var textureDelay : float = 0.25
#@export var textureFade : float = 0.0

var _held : bool = false
var _baseAlpha : float = 1.0

# Cache Properties
@export var cacheable : bool = false
@export var cacheKey : String = ""

## Hide the panel's own artwork. Children and layout are untouched
func hold() -> void:
	_held = true
	_baseAlpha = self_modulate.a
	self_modulate.a = 0.0

## Show the artwork. Safe to call repeatedly or on a panel that was never held
func showTexture() -> void:
	if not _held:
		return
	_held = false
	#if textureFade > 0.0:
		#create_tween().tween_property(self, "self_modulate:a", _baseAlpha, textureFade)
	#else:
	self_modulate.a = _baseAlpha

func getCacheKey() -> String:
	if cacheKey != "":
		return cacheKey
	var tb := get_theme_stylebox("panel") as StyleBoxTexture
	if tb and tb.texture and tb.texture.resource_path != "":
		return tb.texture.resource_path
	return ""

func isHeld() -> bool:
	return _held
