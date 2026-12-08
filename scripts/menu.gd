extends Node2D

const Parallax := preload("res://scripts/parallax.gd")
const Ninja := preload("res://scripts/ninja.gd")


func _ready() -> void:
	var bg := Parallax.new()
	add_child(bg)
	bg.speed = 220.0
	var ninja := Ninja.new()
	ninja.position = Vector2(250, Global.GROUND_Y)
	ninja.controls = false
	add_child(ninja)

	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Global.label("NINJA RUNNER", 104, Color(1, 0.9, 0.7))
	title.position = Vector2(0, 80)
	title.size.x = 1280
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(title)

	var v := VBoxContainer.new()
	v.position = Vector2(470, 262)
	v.add_theme_constant_override("separation", 18)
	ui.add_child(v)
	var endless := Global.button("ENDLESS", _start.bind(false), 340)
	v.add_child(endless)
	v.add_child(Global.button("???", _start.bind(true), 340))
	if not OS.has_feature("web"):
		v.add_child(Global.button("EXIT", get_tree().quit, 340))
	endless.grab_focus.call_deferred()

	var info := Global.label("BEST  %d" % Global.best, 30)
	info.position = Vector2(28, 22)
	ui.add_child(info)
	var help := Global.label("SPACE jump (twice = double)    A / D move    J throw    P pause    M mute    F11 full screen", 20, Color(1, 1, 1, 0.85))
	help.position = Vector2(0, 678)
	help.size.x = 1280
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(help)
	Global.play_music("menu")


func _start(mystery: bool) -> void:
	Global.mystery = mystery
	Global.sfx("power" if mystery else "crystal", -8.0)
	Global.go("game")
