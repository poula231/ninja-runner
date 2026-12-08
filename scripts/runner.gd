extends Node2D
# Both modes start here. Endless never ends; "???" opens a portal at PORTAL_SCORE.

const Parallax := preload("res://scripts/parallax.gd")
const Ninja := preload("res://scripts/ninja.gd")
const Overlay := preload("res://scripts/overlay.gd")

enum State { RUN, CLEARING, GATE, ENTERING, OVER }

# image, scale, score needed before it appears
const OBSTACLES := [
	["cactus_small", 0.95, 0], ["stone", 0.8, 0], ["crate", 0.75, 0],
	["cactus_tall", 0.9, 10], ["skeleton", 0.85, 10],
	["cactus_wide", 0.95, 20], ["block", 0.85, 20],
]
const DECOR := ["tree", "bush1", "bush2", "grass1", "grass2", "sign"]
const THEME_ORDER := ["dusk", "night", "dawn"]
const SHURIKEN_FROM := 30         # flying star: stay on the ground to let it pass

var state := State.RUN
var score := 0
var speed := 430.0
var bg: Node2D
var player: Node2D
var overlay: CanvasLayer
var obstacles: Array = []
var crystals: Array = []

var _decor_layer := Node2D.new()
var _things := Node2D.new()
var _to_obstacle := 700.0
var _to_decor := 0.0
var _score_label: Label
var _banner: Label
var _portal: AnimatedSprite2D
var _kunai: Sprite2D
var _has_kunai := false
var _time := 0.0


func _ready() -> void:
	bg = Parallax.new()
	add_child(bg)
	add_child(_decor_layer)
	add_child(_things)
	player = Ninja.new()
	player.position = Vector2(240, Global.GROUND_Y)
	add_child(player)
	player.died.connect(_on_died)

	var hud := CanvasLayer.new()
	add_child(hud)
	_score_label = Global.label("0", 64, Color(1, 0.92, 0.7))
	_score_label.position = Vector2(30, 14)
	_score_label.add_theme_font_override("font", ThemeDB.fallback_font)   # clearer digits
	hud.add_child(_score_label)
	var best := Global.label("BEST  %d" % Global.best, 28)
	best.position = Vector2(1000, 26)
	best.size.x = 250
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	best.visible = not Global.mystery
	hud.add_child(best)
	_banner = Global.label("", 46)
	_banner.position = Vector2(0, 150)
	_banner.size.x = 1280
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_banner)
	overlay = Overlay.new()
	add_child(overlay)

	for x in [150.0, 620.0, 1080.0]:
		_spawn_decor(x)
	_flash_banner("RUN!", 1.2)
	Global.play_music("run")


func _unhandled_input(event: InputEvent) -> void:
	if state == State.OVER:
		if event.is_action_pressed("restart"):
			Global.go("game")
	elif event.is_action_pressed("pause"):
		_toggle_pause()


func _toggle_pause() -> void:
	if get_tree().paused:
		get_tree().paused = false
		overlay.close()
	else:
		get_tree().paused = true
		overlay.open("PAUSED", "", [["RESUME", _toggle_pause], ["MENU", Global.go.bind("menu")]])
		overlay.on_pause_key = _toggle_pause


func _process(delta: float) -> void:
	_time += delta
	if _kunai and not _has_kunai:
		_kunai.position.y = Global.GROUND_Y - 80 + sin(_time * 3.0) * 8.0


func _physics_process(delta: float) -> void:
	match state:
		State.RUN:
			speed = 430.0 + minf(score * 4.0, 380.0)
			_to_obstacle -= speed * delta
			if _to_obstacle <= 0.0:
				_spawn_obstacle()
		State.CLEARING:
			if obstacles.is_empty():
				speed = move_toward(speed, 0.0, 460.0 * delta)
				if speed == 0.0:
					_open_gate()
		State.GATE:
			_check_gate()
		State.OVER:
			speed = 0.0
	bg.speed = speed
	_scroll(delta)


func _scroll(delta: float) -> void:
	_to_decor -= speed * delta
	if _to_decor <= 0.0 and speed > 0.0:
		_spawn_decor(1500.0)
	for d in _decor_layer.get_children():
		d.position.x -= speed * delta
		if d.position.x < -250:
			d.queue_free()

	var body: Rect2 = player.hitbox()
	for o in obstacles.duplicate():
		var node: Sprite2D = o.node
		node.position.x -= speed * delta
		if o.spin:
			node.rotation -= 12.0 * delta
		var rect := Rect2(node.position - o.size / 2.0, o.size)
		if player.alive and body.intersects(rect):
			player.die()
		if not o.passed and rect.end.x < body.position.x and player.alive:
			o.passed = true
			_add_score(2)
		if node.position.x < -150:
			node.queue_free()
			obstacles.erase(o)

	for c in crystals.duplicate():
		c.position.x -= speed * delta
		c.scale.x = 0.75 + 0.2 * sin(_time * 5.0)
		if player.alive and body.grow(14).has_point(c.position):
			_popup("+3", c.position, Color(0.7, 0.95, 1))
			Global.sfx("crystal", -8.0)
			crystals.erase(c)
			c.queue_free()
			_add_score(3)
		elif c.position.x < -60:
			crystals.erase(c)
			c.queue_free()


func _spawn_obstacle() -> void:
	var node := Sprite2D.new()
	var size: Vector2
	var spin := false
	if score >= SHURIKEN_FROM and randf() < 0.22:
		node.texture = preload("res://art/shuriken.png")
		size = Vector2(46, 46)
		node.position = Vector2(1360, Global.GROUND_Y - 175)
		spin = true
	else:
		var pool := OBSTACLES.filter(func(o): return score >= o[2])
		var pick: Array = pool.pick_random()
		node.texture = load("res://art/%s.png" % pick[0])
		node.scale = Vector2.ONE * pick[1]
		var full: Vector2 = node.texture.get_size() * pick[1]
		size = full * Vector2(0.68, 0.82)          # a forgiving hitbox
		node.position = Vector2(1360, Global.GROUND_Y - full.y / 2.0 + 4)
	_things.add_child(node)
	obstacles.append({"node": node, "size": size, "passed": false, "spin": spin})

	# gap measured in seconds, so it stays fair when the game speeds up
	_to_obstacle = speed * randf_range(0.9, 1.55)
	if randf() < 0.4:
		var c := Sprite2D.new()
		c.texture = preload("res://art/crystal.png")
		c.position = Vector2(1360 + _to_obstacle * 0.5, Global.GROUND_Y - [55.0, 190.0].pick_random())
		_things.add_child(c)
		crystals.append(c)


func _spawn_decor(x: float) -> void:
	var s := Sprite2D.new()
	var id: String = DECOR.pick_random()
	s.texture = load("res://art/%s.png" % id)
	var z := randf_range(0.8, 1.05)
	s.scale = Vector2(z, z)
	s.position = Vector2(x, Global.GROUND_Y - s.texture.get_height() * z / 2.0 + 4)
	s.modulate = Color(0.68, 0.62, 0.74)     # darker, so it never looks like an obstacle
	_decor_layer.add_child(s)
	_to_decor = randf_range(330.0, 620.0)


func _add_score(points: int) -> void:
	score += points
	_score_label.text = str(score)
	if not Global.mystery:
		bg.change_theme(THEME_ORDER[(score / 30) % THEME_ORDER.size()])
	elif state == State.RUN:
		if score >= Global.PORTAL_SCORE:
			state = State.CLEARING
			Global.stop_music(2.0)
		elif score >= Global.PORTAL_SCORE / 2:
			bg.change_theme("night", 6.0)


func _popup(text: String, at: Vector2, color: Color) -> void:
	var l := Global.label(text, 30, color)
	l.position = at - Vector2(20, 40)
	add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 50, 0.6)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.6)
	t.tween_callback(l.queue_free)


func _flash_banner(text: String, time := 0.0) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	if time > 0.0:
		var t := _banner.create_tween()
		t.tween_interval(time)
		t.tween_property(_banner, "modulate:a", 0.0, 0.4)


# ---------------- the "???" portal ----------------

func _open_gate() -> void:
	state = State.GATE
	for c in crystals:
		c.queue_free()
	crystals.clear()
	player.running = false
	player.free_move = true
	player.min_x = 80.0
	player.max_x = 1090.0
	bg.change_theme("boss", 3.0)
	Global.sfx("portal")

	var sheet: Texture2D = preload("res://art/portal_sheet.png")
	var frames := SpriteFrames.new()
	frames.set_animation_speed("default", 14.0)
	for i in 12:
		var a := AtlasTexture.new()
		a.atlas = sheet
		a.region = Rect2(i * 220, 0, 220, 320)
		frames.add_frame("default", a)
	_portal = AnimatedSprite2D.new()
	_portal.sprite_frames = frames
	_portal.position = Vector2(1090, Global.GROUND_Y - 130)
	_portal.scale = Vector2.ZERO
	_portal.modulate = Color(0.45, 0.45, 0.55)    # sleeping until you take the kunai
	_things.add_child(_portal)
	_portal.play()
	_portal.create_tween().tween_property(_portal, "scale", Vector2(0.85, 0.85), 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_kunai = Sprite2D.new()
	_kunai.texture = preload("res://art/kunai.png")
	_kunai.position = Vector2(680, Global.GROUND_Y - 80)
	_kunai.rotation = PI                 # point down
	_kunai.scale = Vector2(0.65, 0.65)
	var glow := Sprite2D.new()
	glow.texture = preload("res://art/orb.png")
	glow.scale = Vector2(2.2, 2.8)
	glow.show_behind_parent = true
	glow.modulate = Color(1, 0.9, 0.5, 0.75)
	_kunai.add_child(glow)
	_things.add_child(_kunai)
	_flash_banner("SOMETHING OPENED...\nWALK AND TAKE THE KUNAI  (D)")


func _check_gate() -> void:
	if not _has_kunai and absf(player.position.x - _kunai.position.x) < 40 and player.position.y > Global.GROUND_Y - 120:
		_has_kunai = true
		_kunai.queue_free()
		_kunai = null
		Global.sfx("power")
		_popup("KUNAI!", player.position + Vector2(0, -130), Color(1, 0.9, 0.5))
		_portal.create_tween().tween_property(_portal, "modulate", Color.WHITE, 0.6)
		_flash_banner("KUNAI UNLOCKED\nNOW ENTER THE PORTAL")
	if _has_kunai and player.position.x > 1040:
		state = State.ENTERING
		player.controls = false
		player.set_physics_process(false)
		_banner.text = ""
		Global.sfx("portal")
		var t := player.create_tween().set_parallel()
		t.tween_property(player, "position", _portal.position + Vector2(0, 50), 0.9)
		t.tween_property(player, "scale", Vector2(0.05, 0.05), 0.9)
		t.tween_property(player, "rotation", TAU, 0.9)
		t.chain().tween_callback(Global.go.bind("boss", Color.WHITE))


func _on_died() -> void:
	state = State.OVER
	Global.stop_music(0.3)
	if not Global.mystery:
		Global.save_best(score)
	await get_tree().create_timer(1.3, false).timeout
	if not is_inside_tree():
		return
	var sub := "SCORE  %d      BEST  %d" % [score, Global.best] if not Global.mystery else "SCORE  %d / %d" % [score, Global.PORTAL_SCORE]
	overlay.open("YOU FELL", sub, [["AGAIN  (R)", Global.go.bind("game")], ["MENU", Global.go.bind("menu")]])
