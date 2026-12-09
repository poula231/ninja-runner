extends "res://scripts/boss_base.gd"
# The Lantern Keeper cannot be hurt directly. Light a lantern, and he casts a
# shadow on the ground: that is where he can be hit.

const LAMPS := [Vector2(330, 300), Vector2(950, 300)]

var sprite := Sprite2D.new()
var lamps: Array = []          # {node, glow, lit}
var _shadow := Polygon2D.new()
var _next := 0
var _side := 1.0


func _init() -> void:
	max_health = 58.0
	phases = 3
	daze_limit = 12.0


func _ready() -> void:
	sprite.texture = preload("res://art/boss_keeper.png")
	sprite.position = Vector2(0, -190)
	shade(sprite, 3.5)
	add_child(sprite)
	for p in LAMPS:
		var holder := Node2D.new()
		holder.position = p
		var glow := Sprite2D.new()
		glow.texture = preload("res://art/glow.png")
		glow.scale = Vector2(1.6, 1.6)
		glow.modulate = Color(1.0, 0.7, 0.25, 0.0)
		var s := Sprite2D.new()
		s.texture = preload("res://art/lantern.png")
		s.modulate = Color(0.35, 0.35, 0.45)
		holder.add_child(glow)
		holder.add_child(s)
		arena.add_child(holder)
		lamps.append({"node": s, "glow": glow, "lit": 0.0, "pos": p})
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(Vector2(cos(a) * 105.0, sin(a) * 20.0))
	_shadow.polygon = pts
	_shadow.color = Color(0.02, 0.0, 0.05, 0.9)
	arena.add_child(_shadow)
	_shadow.visible = false


func center() -> Vector2:
	return position + Vector2(0, -190)


func lit_count() -> int:
	return lamps.filter(func(l): return l.lit > 0.0).size()


func shadow_pos() -> Vector2:
	var sum := 0.0
	var n := 0
	for l in lamps:
		if l.lit > 0.0:
			sum += clampf(position.x + (position.x - l.pos.x) * 0.45, 110.0, 1170.0)
			n += 1
	return Vector2(sum / maxi(n, 1), Global.GROUND_Y - 6)


func aim_point() -> Vector2:
	if dazed > 0.0:
		return center()
	if lit_count() > 0:
		return shadow_pos()
	var from_p: Vector2 = player.chest()
	return lamps[0].pos if from_p.distance_to(lamps[0].pos) < from_p.distance_to(lamps[1].pos) else lamps[1].pos


# the arena asks this for every kunai; lighting a lantern happens here
func blocks(p: Vector2) -> bool:
	for l in lamps:
		if l.lit <= 0.0 and p.distance_to(l.pos) < 44.0:
			light(l)
			return true
	return false


func light(l: Dictionary) -> void:
	l.lit = 8.0 - phase
	Global.sfx("power", -8.0, 1.2)


func vulnerable_at(p: Vector2) -> bool:
	if state == "intro" or state == "dead":
		return false
	if dazed > 0.0 and Rect2(position + Vector2(-70, -300), Vector2(140, 280)).has_point(p):
		return true
	if lit_count() == 0:
		return false
	var d := p - shadow_pos()
	return absf(d.x) < 105.0 and absf(d.y) < 32.0


func damage(amount: float) -> void:
	super.damage(amount * (1.4 if lit_count() == 2 else 1.0))


func touches(r: Rect2) -> bool:
	return state != "intro" and dazed <= 0.0 and r.intersects(Rect2(position + Vector2(-55, -280), Vector2(110, 250)))


func step(delta: float) -> void:
	for l in lamps:
		l.lit -= delta
		var on: bool = l.lit > 0.0 and (l.lit > 1.5 or int(l.lit * 10) % 2 == 0)
		l.node.modulate = Color.WHITE if on else Color(0.35, 0.35, 0.45)
		l.glow.modulate.a = move_toward(l.glow.modulate.a, 0.8 if on else 0.0, 4.0 * delta)
	super.step(delta)
	_shadow.visible = lit_count() > 0 and state != "dead" and state != "intro"
	_shadow.position = shadow_pos()
	_shadow.modulate.a = 0.75 + 0.25 * sin(clock * 8.0)
	_shadow.scale = Vector2.ONE * (1.25 if lit_count() == 2 else 1.0)


func dazed_step(delta: float) -> void:
	position.y = move_toward(position.y, Global.GROUND_Y - 10, 500.0 * delta)


func think(delta: float) -> void:
	if state == "intro":
		return
	var hover := Vector2(640 + _side * 150.0 + sin(clock * 0.9) * 60.0, 430.0 + sin(clock * 2.0) * 14.0)
	position = position.move_toward(hover, 260.0 * delta)
	if t <= 0.0:
		attack()


func attack() -> void:
	var list := ["wisps", "rain", "sweep"]
	var pick: String = list[_next % 3] if _next < 3 else list.pick_random()
	_next += 1
	_side = -1.0 if player.position.x > 640 else 1.0
	Global.sfx("warn", -8.0)
	match pick:
		"wisps":
			for i in 2 + phase:
				var a := -PI / 2 + (i - (1 + phase) / 2.0) * 0.55
				arena.shoot(center(), Vector2.from_angle(a) * 260.0, {"homing": 2.0, "tint": Color(1.0, 0.7, 0.2)})
			go("rest", 3.2 - phase * 0.4)
		"rain":
			for i in 3 + phase:
				var x: float = player.position.x if i == 0 else randf_range(90.0, 1190.0)
				arena.column(x, 84.0, 0.9 + i * 0.22, 0.35, Color(1.0, 0.5, 0.12))
			go("rest", 3.3 - phase * 0.4)
		"sweep":
			arena.wave(40.0 if player.position.x > 640 else 1240.0, 500.0 + phase * 60.0, Color(1.0, 0.6, 0.15), true)
			if phase >= 3:
				for l in lamps:
					l.lit = minf(l.lit, 0.4)
				arena.banner("HE BLEW THEM OUT!", 1.0)
			go("rest", 2.6 - phase * 0.3)


func on_phase() -> void:
	if phase == 3:
		arena.game.set_darkness(0.9)
