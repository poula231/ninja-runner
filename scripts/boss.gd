extends Node2D
# The boss: "Shadow", a giant mirror of your ninja.
# A small state machine: every state has a timer, and attacks are always
# announced first so the player can react.

signal hurt(health_left: int)
signal defeated
signal shoot(from: Vector2, velocity: Vector2)
signal shockwave(from_x: float)
signal angry

const Ninja := preload("res://scripts/ninja.gd")
const MAX_HEALTH := 48

enum S { INTRO, REST, DASH_AIM, DASH, LEAP, VOLLEY, SLAM_RISE, SLAM_HANG, SLAM_FALL, DEAD }

var health := MAX_HEALTH
var state := S.INTRO
var phase := 1
var target: Node2D

var sprite := AnimatedSprite2D.new()
var _t := 0.0
var _goal := Vector2.ZERO
var _from := Vector2.ZERO
var _dir := -1.0
var _shots := 0
var _flash := 0.0
var _next := 0
var _clock := 0.0


func _ready() -> void:
	sprite.sprite_frames = Ninja.make_frames("res://art/boss_sheet.png", Vector2(400, 390))
	sprite.centered = false
	sprite.offset = Vector2(-200, -360)
	sprite.scale = Vector2(0.62, 0.62)
	add_child(sprite)
	sprite.play("Jump")
	position = Vector2(1000, -100)


func center() -> Vector2:
	return position + Vector2(0, -90)


func hurtbox() -> Rect2:
	if state == S.DASH:
		return Rect2(position + Vector2(-55, -115), Vector2(110, 110))
	return Rect2(position + Vector2(-46, -175), Vector2(92, 170))


func can_be_hit() -> bool:
	return state != S.INTRO and state != S.DEAD


func hit() -> void:
	if not can_be_hit():
		return
	health -= 1
	_flash = 0.1
	Global.sfx("hit", -8.0)
	hurt.emit(health)
	if health <= 0:
		state = S.DEAD
		sprite.scale = Vector2(0.62, 0.62)
		sprite.play("Dead")
		defeated.emit()
	elif phase == 1 and health <= MAX_HEALTH / 2:
		phase = 2
		angry.emit()


func _go(next_state: S, time := 0.0) -> void:
	state = next_state
	_t = time
	_from = position


func _face(x: float) -> void:
	_dir = 1.0 if x > position.x else -1.0
	sprite.flip_h = _dir < 0.0


func _physics_process(delta: float) -> void:
	_clock += delta
	_flash -= delta
	_t -= delta
	var base := Color(1.25, 0.8, 0.8) if phase == 2 else Color.WHITE
	sprite.modulate = Color(4, 4, 4) if _flash > 0.0 else base
	var fast := 1.3 if phase == 2 else 1.0
	var floor_y := Global.GROUND_Y

	match state:
		S.INTRO:
			position.y = minf(position.y + 520.0 * delta, floor_y)
			sprite.flip_h = true
			if position.y >= floor_y:
				Global.sfx("slam")
				sprite.play("Idle")
				_go(S.REST, 1.4)
		S.REST:
			position.y = move_toward(position.y, floor_y, 1200.0 * delta)
			_face(target.position.x)
			sprite.play("Idle" if position.y >= floor_y else "Jump")
			if _t <= 0.0 and position.y >= floor_y:
				_attack()
		S.DASH_AIM:
			sprite.modulate = Color(2.2, 0.6, 0.6) if int(_clock * 12) % 2 == 0 else base
			position.x = _from.x + sin(_clock * 60.0) * 3.0
			if _t <= 0.0:
				sprite.play("Run")
				sprite.scale = Vector2(0.66, 0.46)     # crouched: jump over it or stand on a ledge
				_go(S.DASH)
		S.DASH:
			position.x += _dir * 880.0 * fast * delta
			if (_dir > 0.0 and position.x >= _goal.x) or (_dir < 0.0 and position.x <= _goal.x):
				position.x = _goal.x
				sprite.scale = Vector2(0.62, 0.62)
				_go(S.REST, 1.1 / fast)
		S.LEAP:
			var k := clampf(1.0 - _t / 0.6, 0.0, 1.0)
			position = _from.lerp(_goal, k) + Vector2(0, -sin(k * PI) * 110.0)
			if _t <= 0.0:
				_shots = 5 if phase == 2 else 3
				_go(S.VOLLEY, 0.45)
		S.VOLLEY:
			position.y = _goal.y + sin(_clock * 4.0) * 8.0
			_face(target.position.x)
			if _t <= 0.0:
				if _shots > 0:
					var from := center() + Vector2(_dir * 45, 0)
					var aim := (target.position + Vector2(0, -55) - from).normalized()
					shoot.emit(from, aim * 430.0 * fast)
					_shots -= 1
					_t = 0.55 / fast
				else:
					_go(S.REST, 1.2 / fast)
		S.SLAM_RISE:
			var k := clampf(1.0 - _t / 0.55, 0.0, 1.0)
			position = _from.lerp(_goal, ease(k, 0.4))
			if _t <= 0.0:
				_go(S.SLAM_HANG, 0.55 / fast)
		S.SLAM_HANG:
			if _t <= 0.0:
				_go(S.SLAM_FALL)
		S.SLAM_FALL:
			position.y += 1500.0 * delta
			if position.y >= floor_y:
				position.y = floor_y
				Global.sfx("slam")
				shockwave.emit(position.x)
				sprite.play("Idle")
				_go(S.REST, 1.4 / fast)


func _attack() -> void:
	var pick: int = [0, 1, 2][_next % 3] if _next < 3 else randi() % 3
	_next += 1
	Global.sfx("warn", -8.0)
	match pick:
		0:  # dash to the other side
			_goal = Vector2(130.0 if position.x > 640 else 1150.0, Global.GROUND_Y)
			_face(_goal.x)
			_go(S.DASH_AIM, 0.8 if phase == 1 else 0.6)
		1:  # hover and throw
			_goal = Vector2(820.0 if target.position.x < 640 else 460.0, 370.0)
			sprite.play("Jump")
			_go(S.LEAP, 0.6)
		2:  # slam on the player's head
			_goal = Vector2(clampf(target.position.x, 120.0, 1160.0), 270.0)
			sprite.play("Jump")
			_go(S.SLAM_RISE, 0.55)


# where the next attack will land, used to draw the warning on the ground
func warning_rect() -> Rect2:
	if state == S.DASH_AIM:
		var a := minf(position.x, _goal.x)
		return Rect2(a, Global.GROUND_Y - 8, absf(_goal.x - position.x), 10)
	if state in [S.SLAM_RISE, S.SLAM_HANG, S.SLAM_FALL]:
		return Rect2(_goal.x - 60, Global.GROUND_Y - 8, 120, 10)
	return Rect2()
