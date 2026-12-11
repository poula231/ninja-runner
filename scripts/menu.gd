extends Node2D

const Parallax := preload("res://scripts/parallax.gd")
const Ninja := preload("res://scripts/ninja.gd")

var bg: Node2D


func _ready() -> void:
	bg = Parallax.new()
	add_child(bg)
	bg.speed = 220.0
	var ninja := Ninja.new()
	ninja.position = Vector2(250, Global.GROUND_Y)
	ninja.controls = false
	ninja.shadow_strength = 1.0 if Global.reached == 0 or Global.finished else 0.0
	add_child(ninja)

	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Global.centered("NINJA RUNNER", 118, 56, Color(1, 0.9, 0.7))
	ui.add_child(title)
	ui.add_child(Global.centered("SHADOW ECHO", 40, 188, Color(0.8, 0.7, 1.0)))

	var v := VBoxContainer.new()
	v.position = Vector2(470, 240)
	v.add_theme_constant_override("separation", 8)
	ui.add_child(v)
	var buttons: Array = []
	if Global.reached > 0:
		buttons.append(["CONTINUE  -  CHAPTER %d" % Global.reached if Global.reached < 4 else "CONTINUE  -  FINALE", _story.bind(Global.reached)])
	buttons.append(["???", _story.bind(0)])
	buttons.append(["ENDLESS", _endless])
	for b in buttons:
		v.add_child(Global.button(b[0], b[1], 340, 60, 34))
	# settings and exit share one row, so the menu still fits when CONTINUE is there
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(Global.button("SETTINGS", _settings, 218, 60, 30))
	if not OS.has_feature("web"):
		row.add_child(Global.button("EXIT", get_tree().quit, 108, 60, 30))
	v.add_child(row)
	v.get_child(0).grab_focus.call_deferred()

	var info := Global.label("BEST  %d" % Global.best, 30)
	info.position = Vector2(28, 22)
	ui.add_child(info)
	var help := Global.label("SPACE jump x2     A / D move     J or CLICK throw     K dash     L parry     I slow time     P pause     M mute     F11 full screen", 17, Color(1, 1, 1, 0.85), Global.text_font)
	help.position = Vector2(0, 682)
	help.size.x = 1280
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(help)
	Global.play_music("menu")


func _settings() -> void:
	var o := preload("res://scripts/overlay.gd").new()
	add_child(o)
	o.open_settings(func():
		o.queue_free())


func _story(chapter: int) -> void:
	Global.mode = "story"
	Global.chapter = chapter
	Global.checkpoint = "start"
	Global.sfx("power", -8.0)
	Global.go("game")


func _endless() -> void:
	Global.mode = "endless"
	Global.sfx("crystal", -8.0)
	Global.go("game")
