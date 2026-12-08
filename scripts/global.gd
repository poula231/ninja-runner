extends Node
# Autoload: shared settings, input, music, sounds, saving and scene changes.

const GROUND_Y := 600.0
const PORTAL_SCORE := 50          # "???" mode: score that opens the portal (lower it to test the boss quickly)
const SAVE_PATH := "user://save.cfg"
const MUSIC_DB := -8.0

var mystery := false              # false = endless, true = "???"
var best := 0
var font: FontFile = preload("res://art/jokerman.ttf")

var _music := AudioStreamPlayer.new()
var _music_name := ""
var _fade := ColorRect.new()
var _changing := false

const KEYS := {
	"left": [KEY_LEFT, KEY_A],
	"right": [KEY_RIGHT, KEY_D],
	"jump": [KEY_SPACE, KEY_UP, KEY_W],
	"throw": [KEY_J, KEY_X, KEY_K, KEY_0, KEY_KP_0],
	"pause": [KEY_ESCAPE, KEY_P],
	"restart": [KEY_R],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action in KEYS:
		InputMap.add_action(action)
		for key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key      # physical keys, so an Arabic keyboard layout works too
			InputMap.action_add_event(action, ev)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("throw", click)

	add_child(_music)
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade.color = Color(0, 0, 0, 0)
	_fade.size = Vector2(1280, 720)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best = cfg.get_value("game", "best", 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M:
			AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
		elif event.physical_keycode == KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func save_best(score: int) -> void:
	if score <= best:
		return
	best = score
	var cfg := ConfigFile.new()
	cfg.set_value("game", "best", best)
	cfg.save(SAVE_PATH)


func play_music(track: String) -> void:
	if track == _music_name and _music.playing:
		return
	_music_name = track
	var stream: AudioStreamOggVorbis = load("res://audio/music_%s.ogg" % track)
	stream.loop = true
	_music.stream = stream
	_music.volume_db = -30.0
	_music.play()
	create_tween().tween_property(_music, "volume_db", MUSIC_DB, 0.8)


func stop_music(time := 0.6) -> void:
	_music_name = ""
	var t := create_tween()
	t.tween_property(_music, "volume_db", -50.0, time)
	t.tween_callback(func():
		if _music_name == "":
			_music.stop())


func sfx(sound: String, volume := -4.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://audio/sfx_%s.wav" % sound)
	p.volume_db = volume
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func go(scene: String, color := Color.BLACK) -> void:
	if _changing:
		return
	_changing = true
	_fade.color = Color(color, 0.0)
	var t := create_tween()
	t.tween_property(_fade, "color:a", 1.0, 0.35)
	t.tween_callback(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene))
	t.tween_interval(0.1)
	t.tween_property(_fade, "color:a", 0.0, 0.35)
	t.tween_callback(func(): _changing = false)


func label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.12))
	l.add_theme_constant_override("outline_size", maxi(6, size / 7))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func button(text: String, action: Callable, width := 300.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 72)
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", 38)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.09, 0.05, 0.17, 0.85) if state == "normal" else Color(0.38, 0.16, 0.52, 0.95)
		box.set_corner_radius_all(18)
		box.set_border_width_all(3)
		box.border_color = Color(1, 0.86, 0.6) if state != "normal" else Color(1, 1, 1, 0.35)
		if state == "focus":
			box.draw_center = false
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(action)
	b.mouse_entered.connect(b.grab_focus)
	return b
