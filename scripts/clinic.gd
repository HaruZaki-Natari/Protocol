extends Node3D

## The black-market doctor. Stand next to it and press Y (or tap the CLINIC button) to open the
## mutation menu in the character window.

var world = null


func _ready() -> void:
	var s := Sprite3D.new()
	s.texture = load("res://art/game/npc.png")
	s.pixel_size = 0.017
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = false
	s.modulate = Color(0.55, 1.0, 0.7)
	s.position.y = 0.8
	add_child(s)
	var l := Label3D.new()
	l.text = "CLINIC"
	l.pixel_size = 0.01
	l.font_size = 40
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color(0.6, 1.0, 0.75)
	l.position.y = 2.2
	add_child(l)


func _process(_delta: float) -> void:
	if world == null or not world.in_run():
		return
	if world.context_action() == "doctor" and Input.is_action_just_pressed("btn_y"):
		world.open_clinic()
