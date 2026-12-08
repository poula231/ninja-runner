extends Node2D

const Parallax := preload("res://scripts/parallax.gd")
const Ninja := preload("res://scripts/ninja.gd")
const Boss := preload("res://scripts/boss.gd")
const Overlay := preload("res://scripts/overlay.gd")

const HEARTS := 5
const THROW_COOLDOWN := 0.36
const KUNAI_SPEED := 1150.0
const LEDGES := [Rect2(60, 455, 250, 20), Rect2(970, 455, 250, 20)]

var player: Node2D
var boss: Node2D
var overlay: CanvasLayer
var hearts := HEARTS
var kunai: Array = []
var orbs: Array = []
var waves: Array = []
var over := false

var _cooldown := 0.0
var _heart_icons: Array = []
var _bar := ProgressBar.new()
var _banner: Label
var _warning := Polygon2D.new()
var _things := Node2D.new()
var _camera := Camera2D.new()
var _shake := 0.0


func _ready() -> void:
	var bg := Parallax.new()
	add_child(bg)
	bg.set_theme_now("boss")
	_camera.position = Vector2(640, 360)
	add_child(_camera)

	for r in LEDGES:
		var s := Sprite2D.new()
		s.texture = preload("res://art/ledge.png")
		s.centered = false
		s.scale = Vector2(r.size.x / 440.0, 0.62)
		s.position = Vector2(r.position.x, r.position.y - 20 * 0.62)
		s.modulate = Color(0.86, 0.68, 0.8)
		add_child(s)

	_warning.color = Color(1, 0.2, 0.25, 0.75)
	add_child(_warning)
	player = Ninja.new()
	player.position = Vector2(220, Global.GROUND_Y)
	player.free_move = true
	player.running = false
	player.platforms.assign(LEDGES)
	boss = Boss.new()
	boss.target = player
	add_child(boss)
	add_child(player)
	add_child(_things)
	player.died.connect(_on_player_died)
	boss.hurt.connect(func(left): _bar.value = left)
	boss.defeated.connect(_on_boss_defeated)
	boss.shoot.connect(_spawn_orb)
	boss.shockwave.connect(_spawn_waves)
	boss.angry.connect(func():
		_shake = 0.6
		_flash_banner("SHADOW IS ANGRY!", 1.4))

	_build_hud()
	overlay = Overlay.new()
	add_child(overlay)
	_flash_banner("SHADOW\nTHROW KUNAI WITH  J  OR  CLICK", 2.2)
	Global.play_music("boss")


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	for i in HEARTS:
		var h := TextureRect.new()
		h.texture = preload("res://art/heart.png")
		h.position = Vector2(26 + i * 54, 22)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(h)
		_heart_icons.append(h)
	var title := Global.label("SHADOW", 30, Color(1, 0.55, 0.6))
	title.position = Vector2(760, 8)
	hud.add_child(title)
	_bar.position = Vector2(760, 52)
	_bar.custom_minimum_size = Vector2(490, 20)
	_bar.show_percentage = false
	_bar.max_value = Boss.MAX_HEALTH
	_bar.value = Boss.MAX_HEALTH
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [["background", Color(0.1, 0.03, 0.08, 0.85)], ["fill", Color(0.93, 0.2, 0.34)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(8)
		_bar.add_theme_stylebox_override(part[0], box)
	hud.add_child(_bar)
	_banner = Global.label("", 44)
	_banner.position = Vector2(0, 130)
	_banner.size.x = 1280
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(_banner)


func _flash_banner(text: String, time: float) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	var t := _banner.create_tween()
	t.tween_interval(time)
	t.tween_property(_banner, "modulate:a", 0.0, 0.4)


func _unhandled_input(event: InputEvent) -> void:
	if over:
		if event.is_action_pressed("restart"):
			Global.go("boss")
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
	_shake = maxf(0.0, _shake - delta)
	_camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 18.0


func _physics_process(delta: float) -> void:
	_cooldown -= delta
	if player.alive and player.controls and Input.is_action_pressed("throw") and _cooldown <= 0.0:
		_throw()

	var r: Rect2 = boss.warning_rect()
	_warning.visible = r.has_area() and int(Time.get_ticks_msec() / 90) % 2 == 0
	_warning.polygon = PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

	var screen := Rect2(-100, -100, 1480, 920)
	for k in kunai.duplicate():
		k.node.position += k.velocity * delta
		var tip: Vector2 = k.node.position + k.velocity.normalized() * 26.0
		if boss.can_be_hit() and boss.hurtbox().has_point(tip):
			boss.hit()
			_remove(kunai, k)
		elif not screen.has_point(k.node.position) or k.node.position.y > Global.GROUND_Y:
			_remove(kunai, k)

	var body: Rect2 = player.hitbox()
	for o in orbs.duplicate():
		o.node.position += o.velocity * delta
		o.node.rotation += delta * 6.0
		if body.grow(14).has_point(o.node.position):
			_damage(o.node.position.x)
			_remove(orbs, o)
		elif not screen.has_point(o.node.position) or o.node.position.y > Global.GROUND_Y:
			_remove(orbs, o)

	for w in waves.duplicate():
		w.node.position += w.velocity * delta
		if body.intersects(Rect2(w.node.position + Vector2(-20, -24), Vector2(40, 44))):
			_damage(w.node.position.x)
		if not screen.has_point(w.node.position):
			_remove(waves, w)

	# the top of the boss is forgiving, so a ledge is safe from a standing boss
	if boss.state != Boss.S.INTRO and boss.state != Boss.S.DEAD and body.intersects(boss.hurtbox().grow_individual(-10, -32, -10, 0)):
		_damage(boss.position.x)


func _remove(list: Array, item: Dictionary) -> void:
	item.node.queue_free()
	list.erase(item)


func _throw() -> void:
	_cooldown = THROW_COOLDOWN
	var from: Vector2 = player.position + Vector2(0, -68)
	var aim: Vector2 = (boss.center() - from).normalized()     # kunai aim by themselves
	player.facing = 1.0 if aim.x >= 0.0 else -1.0
	var s := Sprite2D.new()
	s.texture = preload("res://art/kunai.png")
	s.scale = Vector2(0.4, 0.4)
	s.rotation = aim.angle() + PI / 2.0
	s.position = from + aim * 30.0
	_things.add_child(s)
	kunai.append({"node": s, "velocity": aim * KUNAI_SPEED})
	Global.sfx("throw", -10.0)


func _spawn_orb(from: Vector2, velocity: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = preload("res://art/orb.png")
	s.scale = Vector2(0.72, 0.72)
	s.position = from
	var star := Sprite2D.new()
	star.texture = preload("res://art/shuriken.png")
	star.scale = Vector2(0.8, 0.8)
	s.add_child(star)
	_things.add_child(s)
	orbs.append({"node": s, "velocity": velocity})
	Global.sfx("throw", -6.0)


func _spawn_waves(x: float) -> void:
	_shake = 0.35
	for dir in [-1.0, 1.0]:
		var s := Sprite2D.new()
		s.texture = preload("res://art/orb.png")
		s.scale = Vector2(0.8, 0.9)
		s.position = Vector2(x + dir * 55.0, Global.GROUND_Y - 16)
		_things.add_child(s)
		waves.append({"node": s, "velocity": Vector2(dir * (600.0 if boss.phase == 2 else 480.0), 0)})


func _damage(from_x: float) -> void:
	if over or not player.alive or player.invulnerable > 0.0:
		return
	hearts -= 1
	_heart_icons[hearts].modulate = Color(0.2, 0.15, 0.2, 0.8)
	_shake = 0.25
	if hearts <= 0:
		player.die()
		return
	Global.sfx("hurt")
	player.invulnerable = 1.4
	player.velocity = Vector2(420.0 if player.position.x >= from_x else -420.0, -480.0)


func _on_player_died() -> void:
	over = true
	Global.stop_music(0.4)
	await get_tree().create_timer(1.4, false).timeout
	if not is_inside_tree():
		return
	overlay.open("SHADOW WINS", "no need to run again, retry the fight",
		[["RETRY  (R)", Global.go.bind("boss")], ["MENU", Global.go.bind("menu")]], Color(1, 0.5, 0.55))


func _on_boss_defeated() -> void:
	over = true
	_shake = 0.8
	player.invulnerable = 0.0
	for list in [orbs, waves]:
		for item in list.duplicate():
			_remove(list, item)
	_warning.hide()
	Global.stop_music(0.8)
	Global.sfx("slam")
	var t := boss.create_tween()
	t.tween_property(boss, "position:y", Global.GROUND_Y, 0.4)
	t.tween_interval(1.0)
	t.tween_property(boss, "modulate:a", 0.0, 1.0)
	await get_tree().create_timer(1.6, false).timeout
	if not is_inside_tree():
		return
	Global.sfx("win")
	await get_tree().create_timer(1.0, false).timeout
	if not is_inside_tree():
		return
	overlay.open("YOU WIN!", "the shadow is gone   -   hearts left: %d" % hearts,
		[["MENU", Global.go.bind("menu")], ["FIGHT AGAIN", Global.go.bind("boss")]])
