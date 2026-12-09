extends "res://scripts/boss_base.gd"
# Mizuchi leaps out of the lake. Strike the head while it is in the air.

var head := Sprite2D.new()
var body_parts: Array = []
var _trail: Array = []
var _next := 0
var _dir := 1.0
var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _height := 400.0
var _time := 3.0
var _spat := 0.0


func _init() -> void:
	max_health = 76.0
	phases = 3
	daze_limit = 15.0


func _ready() -> void:
	for i in 11:
		var s := Sprite2D.new()
		s.texture = preload("res://art/boss_serpent_body.png")
		s.scale = Vector2.ONE * (1.0 - i * 0.045)
		s.z_index = -1
		shade(s, 3.0, Color(0.0, 0.05, 0.1))
		add_child(s)
		s.top_level = true
		s.position = Vector2(-400, 900)
		body_parts.append(s)
	head.texture = preload("res://art/boss_serpent_head.png")
	shade(head, 3.5, Color(0.0, 0.05, 0.1))
	add_child(head)
	position = Vector2(1000, 900)


func center() -> Vector2:
	return position


func vulnerable_at(p: Vector2) -> bool:
	return state != "intro" and state != "dead" and position.y < 700 and p.distance_to(position) < 88.0


func touches(r: Rect2) -> bool:
	if state == "intro" or dazed > 0.0:
		return false
	var c := r.get_center()
	if c.distance_to(position) < 90.0:
		return true
	for i in range(1, body_parts.size(), 2):
		if c.distance_to(body_parts[i].position) < 52.0:
			return true
	return false


func step(delta: float) -> void:
	super.step(delta)
	for s in body_parts:
		s.visible = state != "dead"
	_follow()


func _follow() -> void:
	_trail.push_front(position)
	while _trail.size() > 80:
		_trail.pop_back()
	var dist := 0.0
	var idx := 0
	for i in range(1, _trail.size()):
		dist += _trail[i].distance_to(_trail[i - 1])
		if dist >= 54.0 * (idx + 1) and idx < body_parts.size():
			body_parts[idx].position = _trail[i]
			idx += 1


func dazed_step(delta: float) -> void:
	position = position.move_toward(Vector2(clampf(position.x, 300.0, 980.0), 470.0), 500.0 * delta)
	go("wait", 0.6)


func think(delta: float) -> void:
	match state:
		"wait":
			position.y = move_toward(position.y, 920.0, 700.0 * delta)
			if t <= 0.0:
				attack()
		"warn":
			warnings.append(Rect2(_a.x - 70, 560, 140, 12))
			if t <= 0.0:
				Global.sfx("slam", -4.0, 1.3)
				arena.splash(_a.x)
				go("leap", _time)
				_spat = 0.0
		"leap":
			var k := clampf(1.0 - t / _time, 0.0, 1.0)
			var prev := position
			position = _a.lerp(_b, k) + Vector2(0, -sin(k * PI) * _height)
			var v := position - prev
			if v.length() > 0.1:
				head.flip_h = v.x > 0.0
				head.rotation = v.angle() - (0.0 if v.x > 0.0 else PI)
			_spat -= delta
			if k > 0.3 and k < 0.75 and _spat <= 0.0 and phase >= 2:
				_spat = 0.5 if phase >= 3 else 0.8
				arena.shoot(position, (player.chest() - position).normalized() * 360.0, {"tint": Color(0.3, 0.8, 1.0)})
			if t <= 0.0:
				arena.splash(_b.x)
				go("wait", 0.9 - phase * 0.15)
		"spit":
			position = position.move_toward(goal, 800.0 * delta)
			head.flip_h = player.position.x > position.x
			head.rotation = 0.0
			_spat -= delta
			if _spat <= 0.0 and t < 2.0 and t > 0.4:
				_spat = 0.45
				var aim: Vector2 = (player.chest() - position).normalized()
				arena.shoot(position + aim * 80.0, aim * (330.0 + phase * 40.0), {"tint": Color(0.3, 0.8, 1.0)})
			if t <= 0.0:
				go("wait", 0.6)


func attack() -> void:
	_next += 1
	Global.sfx("warn", -8.0)
	_dir = 1.0 if randf() < 0.5 else -1.0
	if _next % 3 == 0:
		goal = Vector2(180.0 if _dir > 0 else 1100.0, 420.0)
		position = Vector2(goal.x, 900.0)
		_trail.clear()
		go("spit", 2.8)
		return
	_a = Vector2(120.0 if _dir > 0 else 1160.0, 800.0)
	_b = Vector2(clampf(player.position.x + _dir * 300.0, 200.0, 1160.0) if _next % 2 == 0 else 1280.0 - _a.x, 820.0)
	_height = randf_range(430.0, 600.0)
	_time = 3.1 - phase * 0.3
	position = _a
	_trail.clear()
	go("warn", 0.85)


func on_phase() -> void:
	arena.sink_planks(phase)
