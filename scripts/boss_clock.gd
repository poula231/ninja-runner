extends "res://scripts/boss_base.gd"
# The Clockmaker hides behind a ring of gears. Parry (L) his gears back at him
# to break it, then pour kunai into him.

var sprite := Sprite2D.new()
var shield := 3
var open_time := 0.0
var _ring: Array = []
var _next := 0
var _hand := 0.0
var _hand_dir := 1.0
var _beam := Polygon2D.new()


func _init() -> void:
	max_health = 62.0
	phases = 3
	daze_limit = 999.0


func _ready() -> void:
	_beam.color = Color(1.0, 0.85, 0.4, 0.8)
	arena.add_child(_beam)
	_beam.visible = false
	sprite.texture = preload("res://art/boss_clock.png")
	shade(sprite, 3.5, Color(0.1, 0.05, 0.02))
	add_child(sprite)
	for i in 6:
		var g := Sprite2D.new()
		g.texture = preload("res://art/gear.png")
		add_child(g)
		_ring.append(g)
	position = Vector2(960, 300)


func center() -> Vector2:
	return position


func vulnerable_at(p: Vector2) -> bool:
	return state != "intro" and state != "dead" and shield <= 0 and Rect2(position + Vector2(-80, -180), Vector2(160, 340)).has_point(p)


func blocks(p: Vector2) -> bool:
	if shield > 0 and state != "dead" and p.distance_to(position) < 170.0:
		return true
	return false


# a parried gear reached him
func reflected(amount: float) -> void:
	if shield > 0:
		shield -= 1
		flash = 0.12
		Global.sfx("hit", 0.0, 0.7)
		arena.game.shake(0.3)
		if shield == 0:
			open_time = 7.0
			arena.banner("SHIELD BROKEN!", 1.1)
			Global.sfx("slam")
	else:
		damage(amount)


func touches(r: Rect2) -> bool:
	return state != "intro" and r.intersects(Rect2(position + Vector2(-60, -120), Vector2(120, 240)))


func step(delta: float) -> void:
	super.step(delta)
	if state == "dead":
		_beam.visible = false
	for i in _ring.size():
		var a := clock * 1.6 + TAU * i / _ring.size()
		_ring[i].position = Vector2(cos(a) * 150.0, sin(a) * 165.0)
		_ring[i].rotation = -clock * 3.0
		_ring[i].visible = i < shield * 2 and state != "dead"


func think(delta: float) -> void:
	if state == "intro":
		return
	if shield <= 0:
		open_time -= delta
		if open_time <= 0.0:
			shield = 3
			arena.banner("THE GEARS RETURN", 1.0)
	if state != "hand":
		_beam.visible = false
		var hover := Vector2(640 + (340.0 if player.position.x < 640 else -340.0), 320.0 + sin(clock * 1.7) * 40.0)
		position = position.move_toward(hover, (110.0 if shield <= 0 else 220.0) * delta)
		if t <= 0.0:
			attack()
		return
	# a giant clock hand sweeps along the floor
	var cx := 640.0 + 700.0 * _hand_dir - _hand_dir * _hand
	if t > 0.0:
		warnings.append(Rect2(minf(cx, 640.0), 592, 200, 10))
	else:
		_hand += (620.0 + phase * 70.0) * delta
		_beam.visible = true
		_beam.polygon = PackedVector2Array([Vector2(cx - 12, 600), Vector2(cx - 5, 505), Vector2(cx, 488), Vector2(cx + 5, 505), Vector2(cx + 12, 600)])
		if player.hitbox().intersects(Rect2(cx - 10, 495, 20, 105)):
			arena.hurt_player(cx)
		if _hand > 1400.0:
			go("rest", 0.9)


func attack() -> void:
	_next += 1
	Global.sfx("warn", -8.0)
	var kind := _next % 3
	if kind == 0:
		_hand = 0.0
		_hand_dir = 1.0 if player.position.x < 640 else -1.0
		go("hand", 0.8)
	else:
		var n := 2 + phase if kind == 1 else 2
		for i in n:
			var aim: Vector2 = (player.chest() - position).normalized().rotated((i - (n - 1) / 2.0) * 0.32)
			arena.shoot(position, aim * (290.0 + 30.0 * phase), {"gear": true, "bounce": 1 if kind == 2 else 0, "delay": i * 0.22})
		go("rest", 2.5 - phase * 0.3)
