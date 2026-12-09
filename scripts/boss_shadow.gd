extends "res://scripts/boss_base.gd"
# Shadow (prologue) and, recoloured and quicker, the Hollow wearing your face.

const Ninja := preload("res://scripts/ninja.gd")

var sprite := AnimatedSprite2D.new()
var hollow := false
var _dir := -1.0
var _shots := 0
var _next := 0
var _deck: Array = ["dash", "volley", "slam"]


func _init() -> void:
	max_health = 64.0
	phases = 2


func _ready() -> void:
	sprite.sprite_frames = Ninja.make_frames("res://art/boss_sheet.png", Vector2(400, 390))
	sprite.centered = false
	sprite.offset = Vector2(-200, -360)
	sprite.scale = Vector2(0.62, 0.62)
	add_child(sprite)
	sprite.play("Idle")


func become_hollow() -> void:
	hollow = true
	max_health = 112.0
	health = 112.0
	phases = 3
	# the Hollow wears your face
	sprite.sprite_frames = Ninja.make_frames("res://art/ninja_sheet.png", Vector2(340, 320))
	sprite.offset = Vector2(-170, -295)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/hollow.gdshader")
	sprite.material = paint
	sprite.play("Idle")
	# it studies the move you use most
	var m: Dictionary = Global.moves
	if m.dash * 2 > m.jump:
		_deck.append_array(["dash", "dash", "pillars"])
	elif m.parry * 3 > m.jump:
		_deck.append_array(["volley", "volley", "pillars"])
	else:
		_deck.append_array(["slam", "slam", "pillars"])


func center() -> Vector2:
	return position + Vector2(0, -90)


func body() -> Rect2:
	if state == "dash":
		return Rect2(position + Vector2(-55, -115), Vector2(110, 110))
	return Rect2(position + Vector2(-48, -175), Vector2(96, 170))


func vulnerable_at(p: Vector2) -> bool:
	return state != "intro" and state != "dead" and body().has_point(p)


func touches(r: Rect2) -> bool:
	# the top is forgiving, so a ledge is safe from a standing boss
	return state != "intro" and dazed <= 0.0 and r.intersects(body().grow_individual(-10, -32, -10, 0))


func dazed_step(delta: float) -> void:
	position.y = move_toward(position.y, Global.GROUND_Y, 900.0 * delta)
	sprite.scale = Vector2(0.62, 0.62)
	sprite.play("Idle")
	go("rest", 0.5)


func face(x: float) -> void:
	_dir = 1.0 if x > position.x else -1.0
	sprite.flip_h = _dir < 0.0


func think(delta: float) -> void:
	var fast := 1.0 + 0.22 * (phase - 1)
	var ground := Global.GROUND_Y
	match state:
		"intro":
			sprite.flip_h = true
		"rest":
			position.y = move_toward(position.y, ground, 1200.0 * delta)
			face(player.position.x)
			sprite.play("Idle" if position.y >= ground else "Jump")
			if t <= 0.0 and position.y >= ground:
				attack()
		"dash_aim":
			sprite.modulate = Color(2.2, 0.6, 0.6) if int(clock * 12) % 2 == 0 else Color.WHITE
			position.x = from.x + sin(clock * 60.0) * 3.0
			warnings.append(Rect2(minf(position.x, goal.x), ground - 8, absf(goal.x - position.x), 10))
			if t <= 0.0:
				sprite.modulate = Color.WHITE
				sprite.play("Run")
				sprite.scale = Vector2(0.66, 0.46)     # crouched: jump over it or stand on a ledge
				Global.sfx("throw", 0.0, 0.5)
				go("dash")
		"dash":
			position.x += _dir * 900.0 * fast * delta
			if (_dir > 0.0 and position.x >= goal.x) or (_dir < 0.0 and position.x <= goal.x):
				position.x = goal.x
				sprite.scale = Vector2(0.62, 0.62)
				go("rest", 1.1 / fast)
		"leap":
			var k := clampf(1.0 - t / 0.6, 0.0, 1.0)
			position = from.lerp(goal, k) + Vector2(0, -sin(k * PI) * 110.0)
			if t <= 0.0:
				_shots = 2 + phase
				go("volley", 0.45)
		"volley":
			position.y = goal.y + sin(clock * 4.0) * 8.0
			face(player.position.x)
			if t <= 0.0:
				if _shots > 0:
					var at := center() + Vector2(_dir * 45, 0)
					var aim: Vector2 = (player.chest() - at).normalized()
					arena.shoot(at, aim * 420.0 * fast)
					if hollow and phase >= 2:
						arena.shoot(at, aim.rotated(0.3) * 400.0)
					_shots -= 1
					t = 0.55 / fast
				else:
					go("rest", 1.2 / fast)
		"rise":
			position = from.lerp(goal, ease(clampf(1.0 - t / 0.55, 0.0, 1.0), 0.4))
			warnings.append(Rect2(goal.x - 60, ground - 8, 120, 10))
			if t <= 0.0:
				go("hang", 0.5 / fast)
		"hang":
			warnings.append(Rect2(goal.x - 60, ground - 8, 120, 10))
			if t <= 0.0:
				go("fall")
		"fall":
			position.y += 1500.0 * delta
			warnings.append(Rect2(goal.x - 60, ground - 8, 120, 10))
			if position.y >= ground:
				position.y = ground
				Global.sfx("slam")
				arena.wave(position.x, 480.0 * fast)
				sprite.play("Idle")
				go("rest", 1.4 / fast)


func attack() -> void:
	var pick: String = _deck[_next] if _next < _deck.size() else _deck.pick_random()
	_next += 1
	Global.sfx("warn", -8.0)
	match pick:
		"dash":
			goal = Vector2(130.0 if position.x > 640 else 1150.0, Global.GROUND_Y)
			face(goal.x)
			go("dash_aim", 0.8 if phase == 1 else 0.6)
		"volley":
			goal = Vector2(820.0 if player.position.x < 640 else 460.0, 370.0)
			sprite.play("Jump")
			go("leap", 0.6)
		"slam":
			goal = Vector2(clampf(player.position.x, 120.0, 1160.0), 270.0)
			sprite.play("Jump")
			go("rise", 0.55)
		"pillars":
			var x: float = player.position.x
			for i in 5:
				var px := fposmod(x + i * 260.0 - 60.0, 1160.0) + 60.0
				arena.column(px, 90.0, 0.8 + i * 0.18, 0.35, Color(0.6, 0.25, 1.0))
			go("rest", 2.0 / (1.0 + 0.2 * (phase - 1)))
