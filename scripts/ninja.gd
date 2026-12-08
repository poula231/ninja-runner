extends Node2D
# The player. position = the point between the feet.

signal died

const GRAVITY_UP := 2600.0
const GRAVITY_DOWN := 3300.0
const JUMP := 900.0
const DOUBLE_JUMP := 760.0
const RUN_SPEED := 430.0
const COYOTE := 0.10              # you can still jump just after leaving a ledge
const BUFFER := 0.12              # a jump pressed just before landing still counts

var velocity := Vector2.ZERO
var platforms: Array[Rect2] = []  # one-way ledges
var free_move := false            # false in the runner, true at the portal and the boss
var running := true               # runner: legs keep running on the spot
var controls := true
var alive := true
var min_x := 40.0
var max_x := 1240.0
var on_floor := true
var invulnerable := 0.0
var facing := 1.0

var sprite := AnimatedSprite2D.new()
var _dust := CPUParticles2D.new()
var _coyote := 0.0
var _buffer := 0.0
var _jumps := 0


static func make_frames(path: String, cell: Vector2) -> SpriteFrames:
	var sheet: Texture2D = load(path)
	var frames := SpriteFrames.new()
	var rows := {"Idle": [0, 12.0, true], "Run": [1, 18.0, true], "Jump": [2, 18.0, false], "Dead": [3, 14.0, false]}
	for anim in rows:
		frames.add_animation(anim)
		frames.set_animation_speed(anim, rows[anim][1])
		frames.set_animation_loop(anim, rows[anim][2])
		for i in 10:
			var a := AtlasTexture.new()
			a.atlas = sheet
			a.region = Rect2(Vector2(i, rows[anim][0]) * cell, cell)
			frames.add_frame(anim, a)
	return frames


func _ready() -> void:
	_dust.position = Vector2(-18, -4)
	_dust.amount = 14
	_dust.lifetime = 0.4
	_dust.direction = Vector2(-1, -0.35)
	_dust.spread = 18.0
	_dust.gravity = Vector2.ZERO
	_dust.initial_velocity_min = 70.0
	_dust.initial_velocity_max = 150.0
	_dust.scale_amount_min = 3.0
	_dust.scale_amount_max = 7.0
	_dust.color = Color(1, 0.93, 0.85, 0.35)
	add_child(_dust)

	sprite.sprite_frames = make_frames("res://art/ninja_sheet.png", Vector2(340, 320))
	sprite.centered = false
	sprite.offset = Vector2(-170, -295)
	sprite.scale = Vector2(0.5, 0.5)
	add_child(sprite)
	sprite.play("Run")


func hitbox() -> Rect2:
	return Rect2(position + Vector2(-24, -108), Vector2(48, 104))


func _physics_process(delta: float) -> void:
	invulnerable = maxf(0.0, invulnerable - delta)
	sprite.modulate.a = 0.35 if invulnerable > 0.0 and int(invulnerable * 14) % 2 == 0 else 1.0

	var dir := 0.0
	if alive and controls and free_move:
		dir = Input.get_axis("left", "right")
	if alive:
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, 3200.0 * delta)
		if dir != 0.0:
			facing = signf(dir)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)

	_coyote = COYOTE if on_floor else _coyote - delta
	_buffer -= delta
	if alive and controls:
		if Input.is_action_just_pressed("jump"):
			_buffer = BUFFER
		if _buffer > 0.0 and _coyote > 0.0:
			_jump(JUMP)
			_jumps = 1
		elif Input.is_action_just_pressed("jump") and _jumps < 2:
			_jump(DOUBLE_JUMP)
			_jumps = 2
		if Input.is_action_just_released("jump") and velocity.y < -320.0:
			velocity.y *= 0.55           # short press = small jump

	velocity.y = minf(velocity.y + (GRAVITY_UP if velocity.y < 0.0 else GRAVITY_DOWN) * delta, 1600.0)
	var old_y := position.y
	position += velocity * delta
	position.x = clampf(position.x, min_x, max_x)

	var was_on_floor := on_floor
	on_floor = false
	if velocity.y >= 0.0:
		var floor_y := Global.GROUND_Y
		for p in platforms:
			if position.x > p.position.x - 14 and position.x < p.end.x + 14 and old_y <= p.position.y + 1.0:
				floor_y = minf(floor_y, p.position.y)
		if position.y >= floor_y:
			position.y = floor_y
			velocity.y = 0.0
			on_floor = true
			_jumps = 0
	elif was_on_floor:
		_jumps = maxi(_jumps, 1)

	sprite.flip_h = facing < 0.0
	_dust.emitting = alive and on_floor and (running or absf(velocity.x) > 150.0)
	_dust.position.x = -18.0 * facing
	_dust.direction.x = -facing
	if alive:
		if not on_floor:
			_play("Jump")
		elif running or absf(velocity.x) > 20.0:
			_play("Run")
		else:
			_play("Idle")


func _play(anim: String) -> void:
	if sprite.animation != anim:
		sprite.play(anim)


func _jump(power: float) -> void:
	velocity.y = -power
	on_floor = false
	_coyote = 0.0
	_buffer = 0.0
	sprite.play("Jump")
	sprite.frame = 0
	Global.sfx("jump", -9.0)


func die() -> void:
	if not alive:
		return
	alive = false
	invulnerable = 0.0
	velocity = Vector2(-120 * facing, -420)
	on_floor = false
	_play("Dead")
	Global.sfx("dead")
	died.emit()
