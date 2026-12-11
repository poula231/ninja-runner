extends Node
# Autoload: input, music, sounds, saving and scene changes.

const GROUND_Y := 600.0
const PORTAL_SCORE := 50          # "???": score that opens the portal (lower it to test the story quickly)
const SAVE_PATH := "user://save.cfg"
const MUSIC_DB := -9.0

var mode := "story"               # "story" or "endless"
var chapter := 0                  # 0 prologue, 1 forest, 2 lake, 3 tower, 4 finale
var checkpoint := "start"         # "start" or "boss": where a retry begins
var reached := 0                  # furthest chapter saved
var best := 0
var finished := false
var music_vol := 0.8              # 0..1, set in SETTINGS
var sfx_vol := 0.9
var fullscreen := false
var _stopping := false
var moves := {"jump": 0, "throw": 0, "dash": 0, "parry": 0}   # the final boss studies these
var title_font: FontFile = preload("res://art/title.ttf")
var text_font: FontFile = preload("res://art/text.ttf")

var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _music_name := ""
var _wipe := ColorRect.new()
var _changing := false

const KEYS := {
	"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D], "up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S],
	"jump": [KEY_SPACE, KEY_UP, KEY_W], "throw": [KEY_J, KEY_X, KEY_KP_0], "dash": [KEY_K, KEY_SHIFT],
	"parry": [KEY_L, KEY_C], "slow": [KEY_I, KEY_Q], "pause": [KEY_ESCAPE, KEY_P], "restart": [KEY_R],
	"confirm": [KEY_SPACE, KEY_ENTER, KEY_J, KEY_KP_ENTER], "skip": [KEY_TAB],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action in KEYS:
		InputMap.add_action(action)
		for key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key      # physical keys, so an Arabic keyboard layout works too
			InputMap.action_add_event(action, ev)
	for action in ["throw", "confirm"]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		InputMap.action_add_event(action, click)

	for bus in ["Music", "SFX"]:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus)
		AudioServer.set_bus_send(idx, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		_players.append(p)

	# iris wipe used between the menu and the game
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float radius = 1.3;
uniform vec3 tint = vec3(0.0);
void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.7778, 1.0);
	COLOR = vec4(tint, smoothstep(radius - 0.02, radius + 0.02, length(p)));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_wipe.material = mat
	_wipe.size = Vector2(1280, 720)
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_wipe)

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best = cfg.get_value("game", "best", 0)
		reached = cfg.get_value("game", "reached", 0)
		finished = cfg.get_value("game", "finished", false)
		moves = cfg.get_value("game", "moves", moves)
		music_vol = clampf(float(cfg.get_value("settings", "music", music_vol)), 0.0, 1.0)
		sfx_vol = clampf(float(cfg.get_value("settings", "sfx", sfx_vol)), 0.0, 1.0)
		fullscreen = bool(cfg.get_value("settings", "fullscreen", false))
	apply_settings()


func _input(event: InputEvent) -> void:
	# _input (not _unhandled_input): a focused button must never swallow F11 or M
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_M:
			AudioServer.set_bus_mute(0, not AudioServer.is_bus_mute(0))
		elif event.physical_keycode == KEY_F11 or (event.physical_keycode == KEY_ENTER and event.alt_pressed):
			set_fullscreen(not fullscreen)
			get_viewport().set_input_as_handled()


func apply_settings() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(music_vol, 0.0001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), music_vol <= 0.001)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(sfx_vol, 0.0001)))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), sfx_vol <= 0.001)
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(want)


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	apply_settings()
	save()


# a very short freeze when something heavy lands (real time, so it ignores time_scale)
func hit_stop(seconds: float) -> void:
	if _stopping or Engine.time_scale < 0.99 or get_tree().paused:
		return
	_stopping = true
	Engine.time_scale = 0.03
	await get_tree().create_timer(seconds, true, false, true).timeout
	if Engine.time_scale < 0.5:
		Engine.time_scale = 1.0
	_stopping = false


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "best", best)
	cfg.set_value("game", "reached", reached)
	cfg.set_value("game", "finished", finished)
	cfg.set_value("game", "moves", moves)
	cfg.set_value("settings", "music", music_vol)
	cfg.set_value("settings", "sfx", sfx_vol)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.save(SAVE_PATH)


func save_best(score: int) -> void:
	if score > best:
		best = score
		save()


func reach(n: int) -> void:
	chapter = n
	checkpoint = "start"
	reached = maxi(reached, n)
	save()


# ---------------- sound ----------------

func play_music(track: String, fade := 1.0) -> void:
	if track == _music_name:
		return
	_music_name = track
	var old := _players[_active]
	_active = 1 - _active
	var now := _players[_active]
	var stream: AudioStreamOggVorbis = load("res://audio/music_%s.ogg" % track)
	stream.loop = true
	now.stream = stream
	now.volume_db = -40.0
	now.play()
	create_tween().tween_property(now, "volume_db", MUSIC_DB, fade)
	_fade_out(old, fade)


func stop_music(fade := 0.8) -> void:
	_music_name = ""
	_fade_out(_players[_active], fade)


func _fade_out(p: AudioStreamPlayer, time: float) -> void:
	var t := create_tween()
	t.tween_property(p, "volume_db", -60.0, time)
	t.tween_callback(func():
		if p.volume_db <= -59.0:
			p.stop())


# Soft particles instead of the default little squares.
# kind: dot, spark, smoke. Call it AFTER the scale and colour were set.
# grow: how big the soft shape is compared with the old square.
func fx(p: CPUParticles2D, kind := "dot", additive := true, grow := 2.4) -> CPUParticles2D:
	var tex: Texture2D = load("res://art/fx_%s.png" % kind)
	p.texture = tex
	var k: float = grow / (tex.get_width() * 0.5)
	p.scale_amount_min *= k
	p.scale_amount_max *= k
	if additive:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = m
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.7))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.1))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	p.color_ramp = g
	if kind == "smoke":
		p.angle_min = -90.0
		p.angle_max = 90.0
		p.angular_velocity_min = -40.0
		p.angular_velocity_max = 40.0
	return p


func panel_style() -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://art/ui_panel.png")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		s.set_texture_margin(side, 30.0)
		s.set_content_margin(side, 10.0)
	return s


func sfx(sound: String, volume := -4.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://audio/sfx_%s.wav" % sound)
	p.bus = "SFX"
	p.volume_db = volume
	p.pitch_scale = pitch * randf_range(0.95, 1.05)    # no two hits sound exactly alike
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


# ---------------- scene changes ----------------

func go(scene: String, color := Color.BLACK) -> void:
	if _changing:
		return
	_changing = true
	var mat: ShaderMaterial = _wipe.material
	mat.set_shader_parameter("tint", Vector3(color.r, color.g, color.b))
	var t := create_tween()
	t.tween_method(func(r): mat.set_shader_parameter("radius", r), 1.15, -0.05, 0.45)
	t.tween_callback(func():
		get_tree().paused = false
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene))
	t.tween_interval(0.15)
	t.tween_method(func(r): mat.set_shader_parameter("radius", r), -0.05, 1.15, 0.55)
	t.tween_callback(func(): _changing = false)


# ---------------- UI helpers ----------------

func label(text: String, size: int, color := Color.WHITE, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font else title_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.03, 0.12))
	l.add_theme_constant_override("outline_size", maxi(6, size / 7))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func centered(text: String, size: int, y: float, color := Color.WHITE) -> Label:
	var l := label(text, size, color)
	l.position = Vector2(0, y)
	l.size.x = 1280
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func button(text: String, action: Callable, width := 300.0, height := 64.0, size := 36) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, height)
	b.add_theme_font_override("font", title_font)
	b.add_theme_font_size_override("font_size", size)
	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxTexture.new()
		box.texture = load("res://art/ui_button.png" if state == "normal" else "res://art/ui_button_hot.png")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_texture_margin(side, 30.0)
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(action)
	b.mouse_entered.connect(b.grab_focus)
	return b
