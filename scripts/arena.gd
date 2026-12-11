extends Node2D
# Runs one boss fight: kunai, enemy shots, waves, pillars, planks and the echo.
# The game scene creates it, waits for "finished", then frees it.

signal finished(won: bool)

const Echo := preload("res://scripts/echo.gd")
const THROW_COOLDOWN := 0.34
const KUNAI_SPEED := 1150.0
const HEARTS := 5

var game: Node2D
var player: Node2D
var boss: Node2D
var echo: Node2D
var echo_mode := ""             # "", "hostile", "ally"
var echo_power := 1.0
var running := false
var water := false
var flight := false
var can_slow := false
var hearts := HEARTS
var invincible := false         # used by the automatic tests
var slow := 0.0
var slow_cooldown := 0.0
var auto_fire := false

var kunai: Array = []
var shots: Array = []
var waves: Array = []
var columns: Array = []
var planks: Array = []
var motes: Array = []

var _warn := Node2D.new()
var _cooldown := 0.0
var _last_own_hit := -9.0
var _last_echo_hit := -9.0
var _next_twin := 0.0
var _time := 0.0
var _mote := 2.0


func _ready() -> void:
	_warn.z_index = 4
	add_child(_warn)
	_warn.draw.connect(_draw_warnings)


func start() -> void:
	running = true
	if echo_mode != "":
		add_echo(echo_mode)


func add_echo(mode: String) -> void:
	echo_mode = mode
	if echo != null:
		return
	echo = Echo.new()
	echo.player = player
	echo.hostile = mode == "hostile"
	add_child(echo)
	echo.threw.connect(_echo_throw)


func add_planks(list: Array) -> void:
	for r in list:
		var s := Sprite2D.new()
		s.texture = preload("res://art/plank.png")
		s.position = r.get_center() + Vector2(0, 8)
		add_child(s)
		planks.append({"node": s, "home": r, "rect": r, "sink": 0.0, "gone": false})


func sink_planks(phase: int) -> void:
	if planks.size() > 3 and phase >= 3:
		var p: Dictionary = planks[2]
		p.gone = true
		create_tween().tween_property(p.node, "position:y", 900.0, 1.0)
		banner("THE LAKE IS RISING", 1.2)


func banner(text: String, time := 1.4) -> void:
	game.banner(text, time)


func shoot(from: Vector2, velocity: Vector2, opts := {}) -> void:
	var s := Sprite2D.new()
	if opts.get("gear", false):
		s.texture = preload("res://art/gear.png")
		s.scale = Vector2(0.8, 0.8)
	else:
		s.texture = preload("res://art/orb.png")
		s.scale = Vector2(0.72, 0.72) * (1.7 if opts.get("big", false) else 1.0)
		var tint: Color = opts.get("tint", Color(1, 0.25, 0.35))
		var halo := Sprite2D.new()
		halo.texture = preload("res://art/glow.png")
		halo.scale = Vector2(0.5, 0.5)
		halo.modulate = Color(tint, 0.85)
		s.add_child(halo)
	s.position = from
	s.visible = opts.get("delay", 0.0) <= 0.0
	add_child(s)
	shots.append({"node": s, "v": velocity, "homing": opts.get("homing", 0.0), "bounce": opts.get("bounce", 0),
		"gear": opts.get("gear", false), "delay": opts.get("delay", 0.0), "back": false, "life": 7.0, "r": 34.0 if opts.get("big", false) else 18.0})


func wave(x: float, speed: float, color := Color(1, 0.3, 0.4), one_way := false) -> void:
	game.shake(0.3)
	var dirs: Array = [-1.0, 1.0]
	if one_way:
		dirs = [1.0 if x < 640 else -1.0]
	for dir in dirs:
		var s := Sprite2D.new()
		s.texture = preload("res://art/glow.png")
		s.scale = Vector2(0.38, 0.5)
		s.modulate = color
		s.position = Vector2(x + dir * 55.0, Global.GROUND_Y - 18)
		add_child(s)
		waves.append({"node": s, "v": dir * speed})


func column(x: float, width: float, warn: float, time: float, color: Color) -> void:
	var s := Sprite2D.new()
	s.texture = preload("res://art/glow.png")
	s.position = Vector2(x, 350)
	s.scale = Vector2(width / 150.0, 3.4)
	s.modulate = Color(color, 0.0)
	add_child(s)
	columns.append({"node": s, "x": x, "w": width, "warn": warn, "time": time, "color": color})


func splash(x: float) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(x, 570)
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 40
	p.lifetime = 0.8
	p.direction = Vector2(0, -1)
	p.spread = 35.0
	p.initial_velocity_min = 200.0
	p.initial_velocity_max = 520.0
	p.gravity = Vector2(0, 900)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 9.0
	p.color = Color(0.8, 0.93, 1.0, 0.9)
	Global.fx(p, "dot", false, 2.0)
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _draw_warnings() -> void:
	if int(Time.get_ticks_msec() / 90) % 2 != 0:
		return
	if boss and running:
		for r in boss.warnings:
			_warn.draw_rect(r, Color(1, 0.2, 0.3, 0.8))
	for c in columns:
		if c.warn > 0.0:
			_warn.draw_rect(Rect2(c.x - c.w / 2.0, Global.GROUND_Y - 6, c.w, 10), Color(c.color, 0.95))
			_warn.draw_rect(Rect2(c.x - 2, 80, 4, Global.GROUND_Y - 86), Color(c.color, 0.35))


func _physics_process(delta: float) -> void:
	_warn.queue_redraw()
	if not running:
		return
	_time += delta
	slow -= delta
	slow_cooldown -= delta
	if can_slow and slow_cooldown <= 0.0 and player.alive and Input.is_action_just_pressed("slow"):
		slow = 3.0
		slow_cooldown = 10.0
		Global.sfx("portal", -6.0, 0.55)
		game.tint(Color(0.35, 0.55, 1.0, 0.2), 3.0)
	var dt := delta * (0.35 if slow > 0.0 else 1.0)       # only the enemy slows down

	_cooldown -= delta
	if player.alive and player.controls and (auto_fire or Input.is_action_pressed("throw")) and _cooldown <= 0.0:
		_throw()
	boss.step(dt)
	_planks(delta)
	_kunai(delta)
	_shots(dt)
	_hazards(dt)
	if flight:
		_flight(delta)
	if player.alive:
		var body: Rect2 = player.hitbox()
		if boss.touches(body):
			hurt_player(boss.center().x)
		if echo and echo.hostile and echo.visible and body.grow(-8).intersects(echo.hitbox()):
			hurt_player(echo.position.x)
		if water and player.position.y > 612.0:
			splash(player.position.x)
			hurt_player(player.position.x - player.facing, true)
			player.velocity.y = -1250.0


func _throw() -> void:
	_cooldown = THROW_COOLDOWN * (0.6 if flight else 1.0)
	Global.moves.throw += 1
	var from: Vector2 = player.chest()
	_make_kunai(from, (boss.aim_point() - from).normalized(), false)
	var aim: Vector2 = (boss.aim_point() - from).normalized()
	if flight:
		player.threw = true
	else:
		player.facing = 1.0 if aim.x >= 0.0 else -1.0
		player.throw_pose()
	Global.sfx("throw", -12.0, randf_range(0.94, 1.1))


func _echo_throw(from: Vector2) -> void:
	if not running or echo == null:
		return
	if echo.hostile:
		var aim: Vector2 = (player.chest() - from).normalized()
		# only every few throws, so it stays readable
		if from.distance_to(player.chest()) > 140.0 and _time - _last_echo_hit > 0.9:
			_last_echo_hit = _time
			shoot(from, aim * 430.0, {"tint": Color(0.8, 0.0, 0.1)})
	else:
		_make_kunai(from, (boss.aim_point() - from).normalized(), true)


func _make_kunai(from: Vector2, aim: Vector2, from_echo: bool) -> void:
	var s := Sprite2D.new()
	s.texture = preload("res://art/kunai.png")
	s.scale = Vector2(0.4, 0.4)
	s.rotation = aim.angle() + PI / 2.0
	s.position = from + aim * 30.0
	if from_echo:
		s.modulate = Color(0.45, 0.65, 1.8)
	elif player.aura.modulate.a > 0.1:
		s.modulate = Color(1.8, 1.5, 0.4)
	add_child(s)
	kunai.append({"node": s, "v": aim * KUNAI_SPEED, "echo": from_echo})


func _kunai(delta: float) -> void:
	var screen := Rect2(-80, -80, 1440, 880)
	for k in kunai.duplicate():
		k.node.position += k.v * delta
		var tip: Vector2 = k.node.position + k.v.normalized() * 26.0
		if boss.vulnerable_at(tip):
			_strike(k.echo, tip)
			_remove(kunai, k)
		elif boss.blocks(tip):
			spark(tip, Color(1, 0.85, 0.5))
			Global.sfx("hit", -16.0, 1.9)
			_remove(kunai, k)
		elif not screen.has_point(k.node.position):
			_remove(kunai, k)


func _strike(from_echo: bool, at: Vector2) -> void:
	var amount := echo_power if from_echo else 1.0
	# you and your shadow hitting together is a TWIN STRIKE
	var other := _last_own_hit if from_echo else _last_echo_hit
	if echo and not echo.hostile and _time - other < 0.3 and _time > _next_twin:
		_next_twin = _time + 3.0
		amount += 2.0
		game.popup("TWIN STRIKE!", at + Vector2(-60, -30), Color(0.6, 0.75, 1.0))
		game.impact(2)
		_last_own_hit = -9.0
		_last_echo_hit = -9.0
	elif from_echo:
		_last_echo_hit = _time
	else:
		_last_own_hit = _time
	spark(at, Color(0.6, 0.75, 1.0) if from_echo else Color(1, 0.95, 0.8))
	Global.sfx("hit", -9.0, randf_range(0.9, 1.15))
	game.impact(0)
	boss.damage(amount)


func spark(at: Vector2, color: Color) -> void:
	# a star flash, a ring and a few flying sparks: every hit looks a little different
	var s := Sprite2D.new()
	s.texture = preload("res://art/fx_spark.png")
	s.position = at
	s.rotation = randf() * TAU
	s.modulate = color
	s.scale = Vector2(0.4, 0.4)
	s.material = _additive()
	add_child(s)
	var t := s.create_tween().set_parallel()
	t.tween_property(s, "scale", Vector2.ONE * randf_range(1.0, 1.5), 0.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_property(s, "rotation", s.rotation + randf_range(-0.6, 0.6), 0.2)
	t.tween_property(s, "modulate:a", 0.0, 0.2)
	t.chain().tween_callback(s.queue_free)
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 9
	p.lifetime = 0.45
	p.spread = 180.0
	p.gravity = Vector2(0, 500)
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 380.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 3.5
	p.color = color
	Global.fx(p, "spark", true, 2.6)
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _additive() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m


func _shots(dt: float) -> void:
	var screen := Rect2(-120, -160, 1560, 960)
	var body: Rect2 = player.hitbox()
	for o in shots.duplicate():
		if o.delay > 0.0:
			o.delay -= dt
			o.node.visible = o.delay <= 0.0
			continue
		o.life -= dt
		if o.homing > 0.0 and not o.back:
			o.homing -= dt
			var want: Vector2 = (player.chest() - o.node.position).normalized() * o.v.length()
			o.v = o.v.move_toward(want, 520.0 * dt)
		o.node.position += o.v * dt
		o.node.rotation += dt * 6.0
		var p: Vector2 = o.node.position
		if o.bounce > 0 and p.y > Global.GROUND_Y - 24 and o.v.y > 0.0:
			o.v.y = -absf(o.v.y)
			o.bounce -= 1
		if o.back:
			o.v = (boss.center() - p).normalized() * 900.0
			if p.distance_to(boss.center()) < 70.0:
				if boss.has_method("reflected"):
					boss.reflected(4.0)
				else:
					boss.damage(4.0)
				spark(p, Color(0.6, 0.95, 1.0))
				_remove(shots, o)
			continue
		if player.alive and body.grow(o.r - 6).has_point(p):
			if player.parry_time > 0.0:
				o.back = true
				o.node.modulate = Color(0.6, 1.2, 1.8)
				player.invulnerable = maxf(player.invulnerable, 0.15)
				Global.sfx("hit", -2.0, 1.5)
				game.popup("PARRY!", p, Color(0.6, 0.95, 1.0))
				game.impact(1)
				continue
			if player.dash_time <= 0.0:
				hurt_player(p.x)
				_remove(shots, o)
				continue
		if echo and echo.visible and not echo.hostile and echo_power >= 1.0 and game.echo_blocks and echo.hitbox().grow(8).has_point(p):
			spark(p, Color(0.5, 0.65, 1.0))
			_remove(shots, o)
			continue
		var floor_hit: bool = not flight and p.y > (580.0 if water else Global.GROUND_Y) and o.bounce <= 0 and o.v.y > 0.0
		if not screen.has_point(p) or floor_hit or o.life <= 0.0:
			_remove(shots, o)


func _hazards(dt: float) -> void:
	var body: Rect2 = player.hitbox()
	for w in waves.duplicate():
		w.node.position.x += w.v * dt
		if body.intersects(Rect2(w.node.position + Vector2(-20, -24), Vector2(40, 44))):
			hurt_player(w.node.position.x)
		if w.node.position.x < -100 or w.node.position.x > 1380:
			_remove(waves, w)
	for c in columns.duplicate():
		if c.warn > 0.0:
			c.warn -= dt
			if c.warn <= 0.0:
				Global.sfx("slam", -14.0, 1.4)
				c.node.modulate = Color(c.color, 1.0)
			continue
		c.time -= dt
		c.node.modulate.a = clampf(c.time * 4.0, 0.0, 1.0)
		if c.time > 0.08 and body.intersects(Rect2(c.x - c.w * 0.36, 0, c.w * 0.72, 720)):
			hurt_player(c.x)
		if c.time <= 0.0:
			_remove(columns, c)


func _planks(delta: float) -> void:
	if planks.is_empty():
		return
	var rects: Array[Rect2] = []
	for p in planks:
		if p.gone:
			continue
		var r: Rect2 = p.rect
		var standing: bool = player.on_floor and absf(player.position.y - r.position.y) < 8.0 and player.position.x > r.position.x - 14 and player.position.x < r.end.x + 14
		# a plank slowly sinks under your weight and floats back when you leave
		p.sink = clampf(p.sink + (34.0 if standing else -70.0) * delta, 0.0, 130.0)
		var y: float = p.home.position.y + p.sink + sin(_time * 1.8 + p.home.position.x) * 4.0
		p.rect.position.y = y
		if standing:
			player.position.y = y
		p.node.position.y = y + 18
		rects.append(p.rect)
	player.platforms.assign(rects)


func _flight(delta: float) -> void:
	_mote -= delta
	if _mote <= 0.0:
		_mote = 5.5
		var s := Sprite2D.new()
		s.texture = preload("res://art/glow.png")
		s.modulate = Color(1.0, 0.9, 0.35)
		s.scale = Vector2(0.28, 0.28)
		var h := Sprite2D.new()
		h.texture = preload("res://art/heart.png")
		h.scale = Vector2(3.2, 3.2)
		s.add_child(h)
		s.position = Vector2(1330, randf_range(180.0, 640.0))
		add_child(s)
		motes.append({"node": s})
	for m in motes.duplicate():
		m.node.position.x -= 330.0 * delta
		if player.hitbox().grow(30).has_point(m.node.position):
			if hearts < HEARTS:
				hearts += 1
				game.set_hearts(hearts)
			Global.sfx("crystal", -5.0, 0.8)
			_remove(motes, m)
		elif m.node.position.x < -60:
			_remove(motes, m)


func _remove(list: Array, item: Dictionary) -> void:
	item.node.queue_free()
	list.erase(item)


func hurt_player(from_x: float, force := false) -> void:
	if not running or not player.alive:
		return
	if player.invulnerable > 0.0 and not force:
		return
	if force and player.invulnerable > 0.9:
		return
	game.impact(1)
	game.tint(Color(1.0, 0.1, 0.2, 0.22), 0.25)
	player.invulnerable = 1.4
	if not invincible:
		hearts -= 1
	game.set_hearts(hearts)
	if hearts <= 0:
		running = false
		player.die()
		finished.emit(false)
		return
	Global.sfx("hurt")
	if not flight:
		player.velocity = Vector2(420.0 if player.position.x >= from_x else -420.0, -480.0)


func clear() -> void:
	for list in [kunai, shots, waves, columns, motes]:
		for item in list.duplicate():
			_remove(list, item)


# the arena listens to the boss
func attach(b: Node2D) -> void:
	boss = b
	boss.setup(self)
	add_child(boss)
	move_child(boss, 0)
	boss.defeated.connect(func():
		running = false
		clear()
		if echo:
			echo.visible = false
			echo.set_physics_process(false)
		_warn.queue_redraw()
		finished.emit(true))
