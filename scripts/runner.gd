extends Node2D
# The running part: obstacles, crystals, power-ups and each stage's "penalty".

signal scored(total: int)

const OBSTACLES := [
	["cactus_small", 0.95, 0], ["stone", 0.8, 0], ["crate", 0.75, 0],
	["cactus_tall", 0.9, 8], ["skeleton", 0.85, 8],
	["cactus_wide", 0.95, 16], ["block", 0.85, 16],
]
const DECOR := ["tree", "bush1", "bush2", "grass1", "grass2", "sign"]
const POWERS := {"shield": Color(0.4, 0.85, 1.0), "magnet": Color(1.0, 0.5, 0.8)}

var game: Node2D
var player: Node2D
var running := false          # spawns new things
var speed := 0.0
var base_speed := 440.0
var cruise := 0.0             # world speed while nothing is spawning (talks, flight)
var penalty := ""             # "", "dark", "flip", "rewind", "all"
var decor_on := true
var score := 0
var obstacles: Array = []
var items: Array = []
var shield := false
var magnet := 0.0
var shadow_meter := 0.0       # fills with close escapes
var shadow_mode := 0.0

var _decor := Node2D.new()
var _things := Node2D.new()
var _bubble := Sprite2D.new()
var _to_obstacle := 800.0
var _to_decor := 0.0
var _time := 0.0
var _flip_in := 5.0


func _ready() -> void:
	add_child(_decor)
	add_child(_things)
	_bubble.texture = preload("res://art/glow.png")
	_bubble.scale = Vector2(0.75, 0.85)
	_bubble.modulate = Color(0.4, 0.85, 1.0, 0.0)
	add_child(_bubble)
	for x in [200.0, 700.0, 1150.0]:
		_spawn_decor(x)


func start(p: String, from_speed := 440.0) -> void:
	cruise = 0.0
	penalty = p
	base_speed = from_speed
	running = true
	_to_obstacle = 700.0
	_flip_in = 6.0


func stop() -> void:
	running = false


# a short breather, used when the rules change mid run
func breathe(seconds := 1.4) -> void:
	_to_obstacle = maxf(_to_obstacle, maxf(speed, base_speed) * seconds)
	_flip_in = 6.0


func clear_items() -> void:
	for i in items:
		i.node.queue_free()
	items.clear()


func _physics_process(delta: float) -> void:
	_time += delta
	magnet -= delta
	if shadow_mode > 0.0:
		shadow_mode -= delta
		player.invulnerable = maxf(player.invulnerable, 0.1)
		if shadow_mode <= 0.0:
			player.sprite.modulate = Color.WHITE
			player.invulnerable = 0.8
	var target := cruise
	if running and player.alive:
		target = base_speed + minf(score * 3.5, 340.0) + (260.0 if shadow_mode > 0.0 else 0.0)
	elif (not obstacles.is_empty() or not items.is_empty()) and player.alive:
		target = base_speed          # let the last things scroll past
	speed = move_toward(speed, target, (900.0 if target > speed else 560.0) * delta)
	game.bg.speed = speed
	if running and player.alive:
		_to_obstacle -= speed * delta
		if _to_obstacle <= 0.0:
			_spawn_obstacle()
		if penalty == "flip" or penalty == "all":
			_flip(delta)
	_move(delta)
	_bubble.position = player.position + Vector2(0, -58 * player.gravity_dir)
	_bubble.modulate.a = move_toward(_bubble.modulate.a, 0.55 if shield else 0.0, 3.0 * delta)


func _flip(delta: float) -> void:
	_flip_in -= delta
	# stop spawning a moment before the flip so it is always fair
	if _flip_in < 1.2:
		_to_obstacle = maxf(_to_obstacle, speed * 1.4)
	if _flip_in <= 0.0:
		_flip_in = randf_range(6.0, 8.0)
		set_gravity(-player.gravity_dir)


func set_gravity(dir: float) -> void:
	if player.gravity_dir == dir:
		return
	player.gravity_dir = dir
	player.on_floor = false
	Global.sfx("portal", -12.0, 1.6)
	game.cinema.flash(Color(0.6, 0.85, 1.0, 0.35), 0.4)


func _surface(g: float) -> float:
	return Global.GROUND_Y if g > 0.0 else player.CEILING_Y


func _spawn_obstacle() -> void:
	var node := Sprite2D.new()
	var size: Vector2
	var spin := false
	var g: float = player.gravity_dir
	if score >= 18 and randf() < 0.2:
		node.texture = preload("res://art/shuriken.png")
		size = Vector2(44, 44)
		node.position = Vector2(1380, _surface(g) - 178 * g)
		spin = true
	else:
		var pool := OBSTACLES.filter(func(o): return score >= o[2])
		var pick: Array = pool.pick_random()
		node.texture = load("res://art/%s.png" % pick[0])
		node.scale = Vector2.ONE * pick[1]
		node.flip_v = g < 0.0
		var full: Vector2 = node.texture.get_size() * pick[1]
		size = full * Vector2(0.66, 0.8)
		node.position = Vector2(1380, _surface(g) - (full.y / 2.0 - 4) * g)
	_things.add_child(node)
	var rewind := (penalty == "rewind" or penalty == "all") and not spin and randf() < 0.45
	if rewind:
		node.modulate = Color(1.0, 0.85, 0.5)
	obstacles.append({"node": node, "size": size, "passed": false, "spin": spin, "rewind": 1 if rewind else 0, "back": 0.0, "close": false})

	_to_obstacle = speed * randf_range(0.88, 1.45) + (speed * 0.5 if rewind else 0.0)
	var x := 1380.0 + _to_obstacle * 0.5
	if randf() < 0.07 and score > 6:
		_spawn_item(["shield", "magnet"].pick_random(), Vector2(x, _surface(g) - 150 * g))
	elif randf() < 0.45:
		var high: float = [55.0, 185.0].pick_random()
		for i in 3:
			_spawn_item("crystal", Vector2(x - 60 + i * 60, _surface(g) - (high + (18 if i == 1 else 0)) * g))


func _spawn_item(kind: String, at: Vector2) -> void:
	var s := Sprite2D.new()
	if kind == "crystal":
		s.texture = preload("res://art/crystal.png")
		s.scale = Vector2(0.75, 0.75)
	else:
		s.texture = preload("res://art/glow.png")
		s.scale = Vector2(0.4, 0.4)
		s.modulate = POWERS[kind]
		var l := Global.label("S" if kind == "shield" else "M", 90)
		l.position = Vector2(-26, -66)
		s.add_child(l)
	s.position = at
	_things.add_child(s)
	items.append({"node": s, "kind": kind})


# things that hang from the top: chains, banners, lanterns. They sway.
func _spawn_hanging(x: float, kind: String) -> void:
	var holder := Node2D.new()
	holder.position = Vector2(x, -10.0)
	var tint := Color(0.7, 0.66, 0.8)
	var chain := Sprite2D.new()
	chain.texture = preload("res://art/prop_chain.png")
	chain.centered = false
	chain.offset = Vector2(-20, 0)
	chain.modulate = tint
	var drop := randf_range(0.45, 1.0)
	chain.scale = Vector2(1.0, drop)
	holder.add_child(chain)
	var end := Vector2(0, chain.texture.get_height() * drop - 6.0)
	if kind == "lantern":
		var glow := Sprite2D.new()
		glow.texture = preload("res://art/glow.png")
		glow.position = end + Vector2(0, 26)
		glow.scale = Vector2(0.7, 0.7)
		glow.modulate = Color(1.0, 0.72, 0.3, 0.55)
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		glow.material = mat
		holder.add_child(glow)
		var lamp := Sprite2D.new()
		lamp.texture = preload("res://art/lantern.png")
		lamp.position = end + Vector2(0, 28)
		lamp.scale = Vector2(0.5, 0.5)
		holder.add_child(lamp)
		var flicker := glow.create_tween().set_loops()
		flicker.tween_property(glow, "modulate:a", randf_range(0.35, 0.45), randf_range(0.15, 0.4))
		flicker.tween_property(glow, "modulate:a", randf_range(0.55, 0.75), randf_range(0.15, 0.4))
	else:
		var flag := Sprite2D.new()
		flag.texture = preload("res://art/prop_banner.png")
		flag.centered = false
		flag.offset = Vector2(-45, 0)
		flag.position = end
		flag.modulate = tint
		holder.add_child(flag)
	var sway := holder.create_tween().set_loops()
	var amp := randf_range(0.03, 0.07)
	var dur := randf_range(1.4, 2.4)
	holder.rotation = -amp
	sway.tween_property(holder, "rotation", amp, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sway.tween_property(holder, "rotation", -amp, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_decor.add_child(holder)


func _spawn_decor(x: float) -> void:
	var th: String = game.bg.theme
	if th == "forest" and randf() < 0.4:
		_spawn_hanging(x, "lantern")
		_to_decor = randf_range(240.0, 480.0)
		return
	if th == "tower" and randf() < 0.3:
		_spawn_hanging(x, "banner" if randf() < 0.3 else "chain")
		_to_decor = randf_range(380.0, 700.0)
		return
	var pool: Array = DECOR
	if th == "lake" or th == "night":
		pool = ["prop_reeds", "prop_reeds", "prop_lily", "prop_stone", "grass1"]
	elif th == "tower":
		pool = ["prop_stone", "prop_stone", "bush2", "grass2", "sign"]
	elif th == "boss" or th == "void":
		pool = ["prop_stone", "grass1", "grass2"]
	elif th == "forest":
		pool = ["tree", "tree", "bush1", "bush2", "grass1", "prop_reeds"]
	var s := Sprite2D.new()
	s.texture = load("res://art/%s.png" % pool.pick_random())
	var z := randf_range(0.8, 1.15)
	s.scale = Vector2(z * (1.0 if randf() < 0.5 else -1.0), z)    # mirror some, so repeats are less obvious
	s.position = Vector2(x, Global.GROUND_Y - s.texture.get_height() * z / 2.0 + 4)
	s.modulate = Color(0.66, 0.6, 0.74)
	_decor.add_child(s)
	_to_decor = randf_range(330.0, 620.0)


func hide_decor() -> void:
	decor_on = false
	for d in _decor.get_children():
		var t := d.create_tween()
		t.tween_property(d, "modulate:a", 0.0, 0.6)
		t.tween_callback(d.queue_free)


func _move(delta: float) -> void:
	_to_decor -= speed * delta
	if _to_decor <= 0.0 and speed > 0.0 and decor_on:
		_spawn_decor(1550.0)
	var tint: Color = game.bg.THEMES[game.bg.theme].ground
	for d in _decor.get_children():
		d.position.x -= speed * delta
		if d is Sprite2D:
			d.self_modulate = tint
		if d.position.x < -250:
			d.queue_free()

	var body: Rect2 = player.hitbox()
	for o in obstacles.duplicate():
		var node: Sprite2D = o.node
		var move := speed
		# time rewinds: the obstacle jumps back for a moment, then comes again
		if o.rewind == 1 and node.position.x < 640:
			o.rewind = 2
			o.back = 0.38
			Global.sfx("portal", -16.0, 2.2)
		if o.back > 0.0:
			o.back -= delta
			move = -speed * 0.7
		node.position.x -= move * delta
		if o.spin:
			node.rotation -= 12.0 * delta
		var rect := Rect2(node.position - o.size / 2.0, o.size)
		if player.alive and body.intersects(rect):
			_hit(o)
			continue
		if player.alive and body.grow(26).intersects(rect):
			o.close = true
		if not o.passed and rect.end.x < body.position.x and player.alive:
			o.passed = true
			add_score(2)
			if o.close:
				_charge(0.2)
				game.popup("CLOSE!", player.chest() + Vector2(30, -50), Color(0.8, 0.7, 1.0))
		if node.position.x < -150:
			node.queue_free()
			obstacles.erase(o)

	for i in items.duplicate():
		var node: Sprite2D = i.node
		node.position.x -= speed * delta
		if i.kind == "crystal":
			node.scale.x = 0.6 + 0.18 * sin(_time * 6.0 + node.position.x * 0.02)
			if magnet > 0.0 and node.position.distance_to(player.chest()) < 280.0:
				node.position = node.position.move_toward(player.chest(), 900.0 * delta)
		if player.alive and body.grow(18).has_point(node.position):
			_take(i.kind, node.position)
			node.queue_free()
			items.erase(i)
		elif node.position.x < -60:
			node.queue_free()
			items.erase(i)


func _hit(o: Dictionary) -> void:
	if player.invulnerable > 0.0:
		return
	if shield:
		shield = false
		player.invulnerable = 1.0
		Global.sfx("hit", -2.0, 0.7)
		game.shake(0.3)
		o.node.queue_free()
		obstacles.erase(o)
		return
	game.shake(0.45)
	player.die()


func _take(kind: String, at: Vector2) -> void:
	match kind:
		"crystal":
			Global.sfx("crystal", -11.0, randf_range(0.98, 1.1))
			add_score(1)
			_charge(0.035)
		"shield":
			shield = true
			Global.sfx("power", -6.0)
			game.popup("SHIELD", at, POWERS.shield)
		"magnet":
			magnet = 9.0
			Global.sfx("power", -6.0, 1.3)
			game.popup("MAGNET", at, POWERS.magnet)


func _charge(v: float) -> void:
	if shadow_mode > 0.0 or player.shadow_strength <= 0.0:
		return
	shadow_meter += v
	if shadow_meter >= 1.0:
		shadow_meter = 0.0
		shadow_mode = 4.0
		player.sprite.modulate = Color(0.55, 0.5, 1.4, 0.85)
		Global.sfx("portal", -8.0, 1.4)
		game.popup("SHADOW MODE!", player.chest() + Vector2(0, -90), Color(0.75, 0.65, 1.0))


func add_score(points: int) -> void:
	score += points
	scored.emit(score)
