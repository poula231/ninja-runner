extends "res://scripts/boss_base.gd"
# The finale: the Hollow without a borrowed face, fought while flying.

const Ninja := preload("res://scripts/ninja.gd")

var face_sprite := AnimatedSprite2D.new()
var _halo: Array = []
var _next := 0


func _init() -> void:
	max_health = 420.0
	phases = 3
	daze_limit = 55.0


func _ready() -> void:
	for i in 14:
		var g := Sprite2D.new()
		g.texture = preload("res://art/glow.png")
		g.modulate = Color(0.12, 0.0, 0.25, 0.95)
		add_child(g)
		_halo.append(g)
	face_sprite.sprite_frames = Ninja.make_frames("res://art/boss_sheet.png", Vector2(400, 390))
	face_sprite.centered = false
	face_sprite.offset = Vector2(-200, -230)
	face_sprite.scale = Vector2(1.5, 1.5)
	face_sprite.flip_h = true
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/hollow.gdshader")
	face_sprite.material = paint
	add_child(face_sprite)
	face_sprite.play("Idle")
	position = Vector2(1500, 380)


func center() -> Vector2:
	return position


func vulnerable_at(p: Vector2) -> bool:
	return state != "intro" and state != "dead" and p.distance_to(position) < 140.0


func touches(r: Rect2) -> bool:
	return state != "intro" and r.get_center().distance_to(position) < 150.0


func step(delta: float) -> void:
	super.step(delta)
	for i in _halo.size():
		var a := clock * (0.5 + (i % 3) * 0.3) * (1 if i % 2 == 0 else -1) + i
		_halo[i].position = Vector2(cos(a) * 110.0, sin(a * 1.3) * 130.0)
		_halo[i].scale = Vector2.ONE * (1.1 + 0.35 * sin(clock * 2.0 + i))


func dazed_step(delta: float) -> void:
	position = position.move_toward(Vector2(940, 400), 300.0 * delta)


func think(delta: float) -> void:
	if state == "intro":
		return
	if state == "charge_aim":
		position.y = move_toward(position.y, goal.y, 340.0 * delta)
		warnings.append(Rect2(40, goal.y - 4, 1000, 8))
		if t <= 0.0:
			Global.sfx("slam", -2.0, 0.7)
			go("charge")
		return
	if state == "charge":
		position.x -= (900.0 + phase * 80.0) * delta
		if position.x < -220.0:
			position.x = 1500.0
			go("rest", 1.6)
		return
	position = position.move_toward(Vector2(1030 + sin(clock * 0.8) * 60.0, 400 + sin(clock * 1.3) * 190.0), 300.0 * delta)
	if t <= 0.0:
		attack()


func attack() -> void:
	_next += 1
	Global.sfx("warn", -8.0)
	match _next % 4:
		1:
			var n := 7 + phase * 2
			for i in n:
				arena.shoot(position, Vector2.from_angle(PI + (i - (n - 1) / 2.0) * 0.2) * 330.0, {"tint": Color(0.7, 0.3, 1.0)})
			go("rest", 1.9 - phase * 0.2)
		2:
			for i in 4 + phase * 2:
				arena.shoot(Vector2(1330, randf_range(150.0, 670.0)), Vector2(-randf_range(380.0, 520.0), 0), {"delay": i * 0.28, "tint": Color(0.55, 0.2, 0.9), "big": true})
			go("rest", 2.4)
		3:
			for i in 2 + phase:
				arena.shoot(position, Vector2.from_angle(PI + (i - (1 + phase) / 2.0) * 0.6) * 300.0, {"homing": 1.6, "tint": Color(1.0, 0.25, 0.5)})
			go("rest", 2.0 - phase * 0.2)
		0:
			goal = Vector2(position.x, clampf(player.position.y - 60.0, 200.0, 620.0))
			go("charge_aim", 1.0)
