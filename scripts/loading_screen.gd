extends CanvasLayer

## Loading screen between class pick and gameplay: the room is dark, a spotlight opens on the
## chosen character, a progress bar fills, and the screen fades to black before the run starts.

signal finished

const TIPS := [
	"Dash through danger. Dashing gives a short window of protection.",
	"Get in a car with Y. Hitting people with a car hurts them.",
	"Gorillas hit hard. Thieves run fast. Pick the class that fits your style.",
	"Bolts are fast but fragile up close. Save them for range.",
]

var _spot: TextureRect
var _sprite: TextureRect
var _name: Label
var _tip: Label
var _fill: ColorRect
var _fade: ColorRect
var _bar_w := 420.0
var _t := 0.0
var _duration := 2.4
var _running := false


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var bg := TextureRect.new()
	bg.texture = load("res://art/game/title_bg.png") as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.modulate = Color(0.25, 0.25, 0.3)
	add_child(bg)

	# Spotlight: a radial gradient that opens from a point to reveal the character.
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 0.95, 0.85, 1), Color(1, 0.95, 0.85, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 512
	gt.height = 512
	_spot = TextureRect.new()
	_spot.texture = gt
	_spot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spot.stretch_mode = TextureRect.STRETCH_SCALE
	_spot.size = Vector2(900.0, 900.0)
	_spot.position = Vector2(640.0 - 450.0, 360.0 - 450.0)
	_spot.pivot_offset = Vector2(450.0, 450.0)
	_spot.material = _additive()
	_spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_spot)

	_sprite = TextureRect.new()
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.size = Vector2(300.0, 300.0)
	_sprite.position = Vector2(640.0 - 150.0, 300.0 - 150.0)
	_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sprite)

	_name = Label.new()
	_name.position = Vector2(0.0, 500.0)
	_name.size = Vector2(1280.0, 60.0)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override("font_size", 40)
	add_child(_name)

	_tip = Label.new()
	_tip.position = Vector2(0.0, 580.0)
	_tip.size = Vector2(1280.0, 40.0)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.add_theme_font_size_override("font_size", 18)
	_tip.add_theme_color_override("font_color", Color(0.8, 0.8, 0.85))
	add_child(_tip)

	var track := ColorRect.new()
	track.color = Color(0.15, 0.15, 0.18)
	track.position = Vector2(640.0 - _bar_w * 0.5, 640.0)
	track.size = Vector2(_bar_w, 6.0)
	add_child(track)
	_fill = ColorRect.new()
	_fill.color = Color(0.95, 0.75, 0.35)
	_fill.position = track.position
	_fill.size = Vector2(0.0, 6.0)
	add_child(_fill)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)


## Shows the loading screen for one class, then emits finished.
func start(def: Dictionary) -> void:
	visible = true
	_running = true
	_t = 0.0
	_fade.color.a = 0.0
	_sprite.texture = load(def["sprite"]) as Texture2D
	_name.text = def["name"].to_upper()
	_tip.text = TIPS[randi() % TIPS.size()]
	_spot.scale = Vector2(0.05, 0.05)
	_fill.size.x = 0.0
	var tw := create_tween()
	tw.tween_property(_spot, "scale", Vector2(1.0, 1.0), 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_fill, "size:x", _bar_w, _duration)
	tw.tween_interval(0.2)
	tw.tween_property(_fade, "color:a", 1.0, 0.4)
	tw.tween_callback(_done)


func _done() -> void:
	_running = false
	visible = false
	finished.emit()


func _process(delta: float) -> void:
	if not _running:
		return
	_t += delta
	_sprite.position.y = 300.0 - 150.0 + sin(_t * 3.0) * 4.0


# Additive blend for glows: CanvasItem has no blend_mode constant; it goes through a CanvasItemMaterial.
func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m
