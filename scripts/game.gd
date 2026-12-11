extends Node2D
# The one and only game scene. Runs, cutscenes and boss fights all happen here,
# so there is never a loading cut between them. story.gd tells it what to do.

signal tick(delta: float)

const Parallax := preload("res://scripts/parallax.gd")
const Ninja := preload("res://scripts/ninja.gd")
const Runner := preload("res://scripts/runner.gd")
const Arena := preload("res://scripts/arena.gd")
const Actor := preload("res://scripts/actor.gd")
const Cinema := preload("res://scripts/cinema.gd")
const Overlay := preload("res://scripts/overlay.gd")

var bg: Node2D
var runner: Node2D
var player: Node2D
var arena: Node2D
var cinema: CanvasLayer
var overlay: CanvasLayer
var camera := Camera2D.new()
var echo_blocks := false
var dead := false
var no_pause := false            # the ending screen
var light_offset := Vector2(40, -60)
var light_radius := 280.0
var spot := Vector3.ZERO          # one extra light: world x, y, radius
var invincible := false          # used by the automatic tests

var stage := Node2D.new()        # actors and props
var _ambient := CPUParticles2D.new()
var _ambient_k := 2.0 / 32.0            # soft dot size compared with the old squares
var _water := ColorRect.new()
var _mirror := ColorRect.new()
var _gears := Node2D.new()
var _dark := ColorRect.new()
var _dark_target := 0.0
var lamps_for_dark: Array = []
var _tint := ColorRect.new()
var _impact := ColorRect.new()          # the two-tone "impact frame"
var _next_impact := 0.0
var _hud := CanvasLayer.new()
var _score: Label
var _info: Label
var _banner: Label
var _hearts: Array = []
var _boss_name: Label
var _boss_bar := ProgressBar.new()
var _meter := ProgressBar.new()
var _abilities: Label
var _progress := ProgressBar.new()
var _shake := 0.0
var _zoom := 1.0
var _focus := Vector2(640, 360)
var _time := 0.0


func _ready() -> void:
	bg = Parallax.new()
	add_child(bg)
	_build_scenery()
	runner = Runner.new()
	runner.game = self
	player = Ninja.new()
	player.position = Vector2(240, Global.GROUND_Y)
	runner.player = player
	add_child(runner)
	add_child(stage)
	add_child(player)
	player.died.connect(_on_died)
	camera.position = _focus
	add_child(camera)
	_build_dark()
	_build_hud()
	cinema = Cinema.new()
	add_child(cinema)
	overlay = Overlay.new()
	add_child(overlay)
	runner.scored.connect(_on_scored)


# ---------------- scenery ----------------

func _build_scenery() -> void:
	_gears.modulate.a = 0.0
	for g in [[Vector2(170, 250), 1.0, 0.25], [Vector2(560, 120), 0.7, -0.4], [Vector2(900, 360), 1.35, 0.18], [Vector2(1230, 150), 0.9, -0.3]]:
		var s := Sprite2D.new()
		s.texture = preload("res://art/gear_big.png")
		s.position = g[0]
		s.scale = Vector2.ONE * g[1]
		s.modulate = Color(1, 0.8, 0.6, 0.28)
		s.set_meta("spin", g[2])
		_gears.add_child(s)
	add_child(_gears)

	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float flip = 0.0;
void fragment() {
	float y = mix(UV.y, 1.0 - UV.y, flip);
	float w = sin(UV.x * 55.0 + TIME * 2.2 + y * 22.0) * sin(UV.x * 23.0 - TIME * 1.4 + y * 40.0);
	vec3 deep = mix(vec3(0.20, 0.42, 0.68), vec3(0.01, 0.04, 0.16), y);
	float line = smoothstep(0.55, 0.95, w) * (1.0 - y) * 0.7;
	float edge = smoothstep(0.05, 0.0, y);
	COLOR = vec4(deep + line + edge * 0.6, 0.94);
}"""
	for r in [_water, _mirror]:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		r.material = mat
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.modulate.a = 0.0
		add_child(r)
	_water.position = Vector2(-40, 568)
	_water.size = Vector2(1360, 190)
	_mirror.position = Vector2(-40, -40)
	_mirror.size = Vector2(1360, 192)
	(_mirror.material as ShaderMaterial).shader = shader.duplicate()
	(_mirror.material as ShaderMaterial).set_shader_parameter("flip", 1.0)

	_ambient.position = Vector2(640, 360)
	_ambient.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ambient.emission_rect_extents = Vector2(760, 330)
	_ambient.amount = 60
	_ambient.lifetime = 5.0
	_ambient.preprocess = 5.0
	_ambient.spread = 40.0
	_ambient.gravity = Vector2.ZERO
	_ambient.z_index = 3
	Global.fx(_ambient, "dot", true, 2.0)
	add_child(_ambient)


# one call changes colours, floor and floating particles, all with soft fades
func set_world(theme: String, time := 2.5) -> void:
	if time <= 0.0:
		bg.set_theme_now(theme)
	else:
		bg.change_theme(theme, time)
	var looks := {
		"dusk": [Color(1.0, 0.75, 0.8, 0.7), Vector2(-1, 0.4), 40.0, 5.0],
		"night": [Color(0.7, 0.85, 1.0, 0.5), Vector2(-1, 0.2), 20.0, 3.0],
		"dawn": [Color(1.0, 1.0, 0.8, 0.5), Vector2(-1, 0.3), 40.0, 4.0],
		"forest": [Color(0.75, 1.0, 0.4, 0.85), Vector2(0, -1), 18.0, 4.0],
		"lake": [Color(0.8, 0.95, 1.0, 0.55), Vector2(-0.15, 1), 130.0, 2.5],
		"tower": [Color(1.0, 0.7, 0.3, 0.7), Vector2(0, -1), 45.0, 3.5],
		"boss": [Color(1.0, 0.3, 0.35, 0.7), Vector2(0, -1), 55.0, 4.0],
		"void": [Color(0.7, 0.45, 1.0, 0.7), Vector2(0, -1), 35.0, 5.0],
		"gold": [Color(1.0, 0.9, 0.5, 0.75), Vector2(-1, 0), 520.0, 4.0],
	}
	var l: Array = looks[theme]
	_ambient.color = l[0]
	_ambient.direction = l[1]
	_ambient.initial_velocity_min = l[2] * 0.5
	_ambient.initial_velocity_max = l[2]
	_ambient.scale_amount_min = 1.5 * _ambient_k
	_ambient.scale_amount_max = l[3] * _ambient_k
	_gears.visible = true
	create_tween().tween_property(_gears, "modulate:a", 1.0 if theme == "tower" else 0.0, maxf(time, 0.01))


func set_water(on: bool, mirror := false) -> void:
	create_tween().tween_property(_water, "modulate:a", 1.0 if on else 0.0, 1.0)
	create_tween().tween_property(_mirror, "modulate:a", 1.0 if mirror else 0.0, 1.0)
	bg.floor_visible(not on)
	if on:
		runner.hide_decor()


# ---------------- darkness (lantern forest) ----------------

func _build_dark() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float strength = 0.0;
uniform vec3 lights[4];
void fragment() {
	vec2 p = UV * vec2(1280.0, 720.0);
	float lit = 0.0;
	for (int i = 0; i < 4; i++) {
		if (lights[i].z > 0.0) lit = max(lit, 1.0 - smoothstep(lights[i].z * 0.45, lights[i].z, distance(p, lights[i].xy)));
	}
	COLOR = vec4(0.0, 0.01, 0.03, strength * (1.0 - lit));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_dark.material = mat
	_dark.size = Vector2(1280, 720)
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_dark)
	_tint.size = Vector2(1280, 720)
	_tint.color = Color(0, 0, 0, 0)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_tint)
	var inv := Shader.new()
	inv.code = """shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_nearest;
void fragment() {
	float l = dot(texture(scr, SCREEN_UV).rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(vec3(1.0 - step(0.28, l)), 1.0);
}"""
	var imat := ShaderMaterial.new()
	imat.shader = inv
	_impact.material = imat
	_impact.size = Vector2(1280, 720)
	_impact.visible = false
	_impact.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_impact)


# Impact: a tiny freeze, a kick of shake and, for the big ones, one inverted two-tone frame
# like in anime.  power 0 = normal hit, 1 = heavy hit, 2 = boss phase / twin strike / finisher.
func impact(power := 0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_impact and power < 2:
		return
	_next_impact = now + (0.22 if power == 0 else 0.4)
	Global.hit_stop([0.035, 0.07, 0.11][power])
	if power >= 1:
		shake([0.0, 0.25, 0.45][power])
	if power >= 2:
		tint(Color(1, 1, 1, 0.5), 0.35)
		_impact.visible = true
		await get_tree().create_timer(0.07, true, false, true).timeout
		if is_instance_valid(_impact):
			_impact.visible = false


func set_darkness(v: float) -> void:
	_dark_target = v


func tint(color: Color, time: float) -> void:
	_tint.color = color
	create_tween().tween_property(_tint, "color:a", 0.0, time).set_ease(Tween.EASE_IN)


func _update_dark(delta: float) -> void:
	var mat: ShaderMaterial = _dark.material
	var now: float = mat.get_shader_parameter("strength") if mat.get_shader_parameter("strength") != null else 0.0
	mat.set_shader_parameter("strength", move_toward(now, _dark_target, 1.3 * delta))
	# the shader works in screen space, so lights must follow the camera
	var xf := get_viewport().get_canvas_transform()
	var z := xf.get_scale().x
	var c: Vector2 = xf * (player.position + light_offset)
	var lights: Array = [Vector3(c.x, c.y, light_radius * z), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var i := 1
	if spot.z > 0.0:
		var sp: Vector2 = xf * Vector2(spot.x, spot.y)
		lights[3] = Vector3(sp.x, sp.y, spot.z * z)
	if arena and arena.boss and "lamps" in arena.boss:
		for l in arena.boss.lamps:
			if l.lit > 0.0:
				var lp: Vector2 = xf * l.pos
				lights[i] = Vector3(lp.x, lp.y, 300.0 * z)
				i += 1
		var b: Vector2 = xf * arena.boss.center()
		lights[3] = Vector3(b.x, b.y, 150.0 * z)
	mat.set_shader_parameter("lights", PackedVector3Array(lights))


# ---------------- HUD ----------------

func _bar(pos: Vector2, size: Vector2, fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.position = pos
	b.custom_minimum_size = size
	b.size = size
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_art := "ui_bar_gold" if fill.g > 0.8 else "ui_bar_red"
	if fill.b > 0.9:
		fill_art = "ui_bar_gold"
	for part in [["background", "ui_bar_back"], ["fill", fill_art]]:
		var box := StyleBoxTexture.new()
		box.texture = load("res://art/%s.png" % part[1])
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_texture_margin(side, 12.0)
		if part[0] == "fill":
			box.modulate_color = Color(0.62, 0.5, 1.0) if fill.b > 0.9 else Color.WHITE
		b.add_theme_stylebox_override(part[0], box)
	_hud.add_child(b)
	return b


func _build_hud() -> void:
	_hud.layer = 3
	add_child(_hud)
	_score = Global.label("", 64, Color(1, 0.92, 0.7))
	_score.position = Vector2(30, 6)
	_hud.add_child(_score)
	_info = Global.label("", 26)
	_info.position = Vector2(900, 22)
	_info.size.x = 350
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.add_child(_info)
	for i in 5:
		var h := TextureRect.new()
		h.texture = preload("res://art/heart.png")
		h.position = Vector2(26 + i * 52, 18)
		h.visible = false
		_hud.add_child(h)
		_hearts.append(h)
	_boss_name = Global.label("", 28, Color(1, 0.6, 0.66))
	_boss_name.position = Vector2(760, 8)
	_hud.add_child(_boss_name)
	_boss_bar = _bar(Vector2(760, 50), Vector2(490, 18), Color(0.95, 0.22, 0.36))
	_meter = _bar(Vector2(32, 90), Vector2(190, 12), Color(0.62, 0.45, 1.0))
	_meter.max_value = 1.0
	_meter.step = 0.01
	_progress = _bar(Vector2(440, 30), Vector2(400, 12), Color(1, 0.85, 0.55))
	_abilities = Global.label("", 18, Color(1, 1, 1, 0.9), Global.text_font)
	_abilities.position = Vector2(28, 74)
	_hud.add_child(_abilities)
	_banner = Global.centered("", 44, 140)
	_banner.modulate.a = 0.0
	_hud.add_child(_banner)
	for n in [_boss_bar, _progress, _meter]:
		n.visible = false


func show_run_hud(goal: int) -> void:
	_score.text = str(runner.score)
	_progress.visible = goal > 0
	_progress.max_value = maxi(goal, 1)
	_progress.value = 0
	_meter.visible = true
	for h in _hearts:
		h.visible = false
	_boss_bar.visible = false
	_boss_name.text = ""
	_abilities.text = ""


func show_fight_hud(boss_title: String) -> void:
	_score.text = ""
	_progress.visible = false
	_meter.visible = false
	for h in _hearts:
		h.visible = true
	set_hearts(arena.hearts)
	_boss_name.text = boss_title
	_boss_bar.visible = true
	_boss_bar.max_value = arena.boss.max_health
	_boss_bar.value = arena.boss.health
	var keys: Array = ["J throw"]
	if player.can_dash:
		keys.append("K dash")
	if player.can_parry:
		keys.append("L parry")
	if arena.can_slow:
		keys.append("I slow time")
	_abilities.text = "    ".join(keys)


func hide_hud() -> void:
	_score.text = ""
	_info.text = ""
	_abilities.text = ""
	_boss_name.text = ""
	for n in [_boss_bar, _progress, _meter]:
		n.visible = false
	for h in _hearts:
		h.visible = false


func set_hearts(n: int) -> void:
	for i in _hearts.size():
		_hearts[i].modulate = Color.WHITE if i < n else Color(0.2, 0.15, 0.2, 0.8)


func set_info(text: String) -> void:
	_info.text = text


func banner(text: String, time := 1.4) -> void:
	_banner.text = text
	var t := _banner.create_tween()
	t.tween_property(_banner, "modulate:a", 1.0, 0.15)
	t.tween_interval(time)
	t.tween_property(_banner, "modulate:a", 0.0, 0.35)


func popup(text: String, at: Vector2, color: Color) -> void:
	var l := Global.label(text, 30, color)
	l.position = at - Vector2(30, 40)
	l.z_index = 10
	add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 55, 0.65)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.65).set_ease(Tween.EASE_IN)
	t.tween_callback(l.queue_free)


func _on_scored(total: int) -> void:
	if arena == null:
		_score.text = str(total)
		_progress.value = total


# ---------------- camera ----------------

func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func look(at: Vector2, zoom: float, time := 0.9) -> void:
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "_focus", at, time)
	t.tween_property(self, "_zoom", zoom, time)


func look_reset(time := 0.8) -> void:
	look(Vector2(640, 360), 1.0, time)


func _process(delta: float) -> void:
	_time += delta
	tick.emit(delta)
	_shake = maxf(0.0, _shake - delta)
	var z := maxf(_zoom, 1.0)
	camera.zoom = Vector2(z, z)
	var half := Vector2(640, 360) / z
	camera.position = _focus.clamp(half, Vector2(1280, 720) - half)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 18.0
	for g in _gears.get_children():
		g.rotation += g.get_meta("spin") * delta
	_update_dark(delta)
	if _meter.visible:
		_meter.value = 1.0 if runner.shadow_mode > 0.0 else runner.shadow_meter


func _physics_process(_delta: float) -> void:
	if arena and arena.boss:
		_boss_bar.value = arena.boss.health


func wait(time: float) -> void:
	var left := time
	while left > 0.0:
		left -= await tick


# ---------------- pause and death ----------------

func _unhandled_input(event: InputEvent) -> void:
	if dead:
		if event.is_action_pressed("restart"):
			Global.go("game")
	elif event.is_action_pressed("pause") and not no_pause:
		toggle_pause()


func toggle_pause() -> void:
	if get_tree().paused:
		get_tree().paused = false
		overlay.close()
	else:
		get_tree().paused = true
		_pause_menu()


func _pause_menu() -> void:
	overlay.open("PAUSED", "", [
		["RESUME", toggle_pause],
		["RESTART", Global.go.bind("game")],
		["SETTINGS", func(): overlay.open_settings(_pause_menu)],
		["MENU", Global.go.bind("menu")]])
	overlay.on_pause_key = toggle_pause


func _on_died() -> void:
	dead = true
	runner.stop()
	Global.stop_music(0.4)
	if Global.mode == "endless":
		Global.save_best(runner.score)
	Global.save()
	await get_tree().create_timer(1.4, false).timeout
	if not is_inside_tree():
		return
	var sub := "SCORE  %d      BEST  %d" % [runner.score, Global.best]
	var title := "YOU FELL"
	if Global.mode == "story":
		sub = "try this part again" if Global.checkpoint == "start" else "you will start again from the fight"
		if arena:
			title = "NOT YET..."
	overlay.open(title, sub, [["AGAIN  (R)", Global.go.bind("game")], ["MENU", Global.go.bind("menu")]])
