extends Node2D
# The player. position = the point between the feet.

signal died

const GRAVITY_UP := 2600.0
const GRAVITY_DOWN := 3300.0
const JUMP := 900.0
const DOUBLE_JUMP := 760.0
const RUN_SPEED := 440.0
const COYOTE := 0.10              # you can still jump just after leaving a ledge
const BUFFER := 0.12              # a jump pressed just before landing still counts
const CEILING_Y := 150.0          # the "mirror" floor when gravity flips

var velocity := Vector2.ZERO
var platforms: Array[Rect2] = []  # one-way ledges
var free_move := false            # false in the runner, true at the portal and in fights
var running := true               # runner: legs keep running on the spot
var controls := true
var frozen := false               # true while a cutscene moves the ninja
var flying := false               # the golden finale
var alive := true
var min_x := 40.0
var max_x := 1240.0
var floor_y := 600.0              # raised above the screen over water
var gravity_dir := 1.0
var on_floor := true
var invulnerable := 0.0
var facing := 1.0
var shadow_strength := 1.0        # the shadow under your feet. The story takes it away
var can_dash := false
var can_parry := false
var dash_time := 0.0
var dash_cooldown := 0.0
var parry_time := 0.0
var parry_cooldown := 0.0
var history: Array = []           # what the shadow echo replays
var clock := 0.0
var threw := false

var sprite := AnimatedSprite2D.new()
var aura := Sprite2D.new()
var _dust := CPUParticles2D.new()
var _sparks := CPUParticles2D.new()
var _coyote := 0.0
var _buffer := 0.0
var _jumps := 0
var _ghost := 0.0


static func make_frames(path: String, cell: Vector2, names := ["Idle", "Run", "Jump", "Dead"]) -> SpriteFrames:
	var sheet: Texture2D = load(path)
	var frames := SpriteFrames.new()
	var speeds := {"Idle": [12.0, true], "Run": [18.0, true], "Jump": [18.0, false], "Dead": [14.0, false], "Throw": [30.0, false], "Attack": [24.0, false]}
	for row in names.size():
		var anim: String = names[row]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, speeds[anim][0])
		frames.set_animation_loop(anim, speeds[anim][1])
		for i in 10:
			var a := AtlasTexture.new()
			a.atlas = sheet
			a.region = Rect2(Vector2(i, row) * cell, cell)
			frames.add_frame(anim, a)
	return frames


func _ready() -> void:
	aura.texture = preload("res://art/glow.png")
	aura.position = Vector2(0, -68)
	aura.scale = Vector2(1.1, 1.3)
	aura.modulate = Color(1, 0.85, 0.2, 0.0)
	add_child(aura)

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
	_dust.color = Color(1, 0.93, 0.85, 0.5)
	Global.fx(_dust, "smoke", false, 3.2)
	add_child(_dust)

	_sparks.position = Vector2(0, -50)
	_sparks.amount = 46
	_sparks.lifetime = 0.6
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 38.0
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 25.0
	_sparks.gravity = Vector2(0, -250)
	_sparks.initial_velocity_min = 40.0
	_sparks.initial_velocity_max = 160.0
	_sparks.scale_amount_min = 2.0
	_sparks.scale_amount_max = 7.0
	_sparks.color = Color(1, 0.87, 0.25, 0.85)
	_sparks.local_coords = false
	Global.fx(_sparks, "spark", true, 2.6)
	_sparks.emitting = false
	add_child(_sparks)

	sprite.sprite_frames = make_frames("res://art/ninja_sheet.png", Vector2(340, 320))
	sprite.centered = false
	sprite.offset = Vector2(-170, -295)
	sprite.scale = Vector2(0.5, 0.5)
	add_child(sprite)
	sprite.play("Run")


func go_gold(on: bool) -> void:
	var anim := sprite.animation
	sprite.sprite_frames = make_frames("res://art/gold_sheet.png" if on else "res://art/ninja_sheet.png", Vector2(340, 320))
	sprite.play(anim)
	_sparks.emitting = on
	create_tween().tween_property(aura, "modulate:a", 0.85 if on else 0.0, 0.5)


func hitbox() -> Rect2:
	if gravity_dir < 0.0:
		return Rect2(position + Vector2(-24, 4), Vector2(48, 104))
	return Rect2(position + Vector2(-24, -108), Vector2(48, 104))


func chest() -> Vector2:
	return position + Vector2(0, -64 * gravity_dir)


func play(anim: String) -> void:
	if sprite.animation != anim or not sprite.is_playing() and anim != "Dead" and anim != "Jump":
		sprite.play(anim)


func _draw() -> void:
	# soft shadow under the feet
	if shadow_strength <= 0.0 or flying:
		return
	var ground := floor_y if gravity_dir > 0.0 else CEILING_Y
	var height := absf(ground - position.y)
	if height > 320.0:
		return
	var k := 1.0 - height / 420.0
	draw_set_transform(Vector2(0, ground - position.y + 2.0 * gravity_dir), 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, 42.0 * k, Color(0.03, 0.0, 0.08, 0.55 * shadow_strength * k))
	draw_set_transform(Vector2.ZERO)


func _physics_process(delta: float) -> void:
	queue_redraw()
	if frozen:
		return
	clock += delta
	invulnerable = maxf(0.0, invulnerable - delta)
	dash_cooldown -= delta
	parry_cooldown -= delta
	parry_time -= delta
	sprite.self_modulate.a = 0.35 if invulnerable > 0.0 and dash_time <= 0.0 and int(invulnerable * 14) % 2 == 0 else 1.0

	var dir := 0.0
	if alive and controls and (free_move or flying):
		dir = Input.get_axis("left", "right")
		if can_dash and dash_cooldown <= 0.0 and Input.is_action_just_pressed("dash"):
			dash_time = 0.2
			dash_cooldown = 0.75
			invulnerable = maxf(invulnerable, 0.28)
			Global.moves.dash += 1
			Global.sfx("throw", -3.0, 0.6)
	if alive and controls and can_parry and parry_cooldown <= 0.0 and Input.is_action_just_pressed("parry"):
		parry_time = 0.28
		parry_cooldown = 0.55
		Global.moves.parry += 1
		Global.sfx("hit", -12.0, 1.7)
		_ring(Color(0.6, 0.95, 1.0))

	if flying:
		_fly(delta, dir)
	else:
		_walk(delta, dir)

	if alive and clock >= 0.0:
		history.append([clock, position, sprite.animation, sprite.frame, sprite.flip_h, sprite.flip_v, threw])
		threw = false
		while history.size() > 260:
			history.pop_front()


func _fly(delta: float, dir: float) -> void:
	var v := Vector2(dir, Input.get_axis("up", "down") if controls and alive else 0.0)
	velocity = velocity.move_toward(v * 520.0, 2600.0 * delta)
	if dash_time > 0.0:
		dash_time -= delta
		velocity = v.normalized() * 1200.0 if v != Vector2.ZERO else Vector2(1200.0 * facing, 0)
	position += velocity * delta
	position.x = clampf(position.x, min_x, max_x)
	position.y = clampf(position.y, 130.0, 690.0)
	sprite.rotation = lerp_angle(sprite.rotation, 0.28 + velocity.y * 0.0004, 8.0 * delta)
	sprite.flip_h = false
	facing = 1.0
	_dust.emitting = false
	if alive:
		play("Jump")


func _walk(delta: float, dir: float) -> void:
	sprite.rotation = 0.0
	if alive:
		velocity.x = move_toward(velocity.x, dir * RUN_SPEED, 3400.0 * delta)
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
		if Input.is_action_just_released("jump") and velocity.y * gravity_dir < -320.0:
			velocity.y *= 0.55           # short press = small jump

	var rising := velocity.y * gravity_dir < 0.0
	velocity.y += (GRAVITY_UP if rising else GRAVITY_DOWN) * gravity_dir * delta
	velocity.y = clampf(velocity.y, -1700.0, 1700.0)
	if dash_time > 0.0:
		dash_time -= delta
		velocity = Vector2(facing * 1150.0, 0.0)
		_ghost -= delta
		if _ghost <= 0.0:
			_ghost = 0.035
			_afterimage()
	var old_y := position.y
	position += velocity * delta
	position.x = clampf(position.x, min_x, max_x)

	var was_on_floor := on_floor
	on_floor = false
	if gravity_dir > 0.0 and velocity.y >= 0.0:
		var ground := floor_y
		for p in platforms:
			if position.x > p.position.x - 14 and position.x < p.end.x + 14 and old_y <= p.position.y + 6.0:
				ground = minf(ground, p.position.y)
		if position.y >= ground:
			position.y = ground
			on_floor = true
	elif gravity_dir < 0.0 and velocity.y <= 0.0 and position.y <= CEILING_Y:
		position.y = CEILING_Y
		on_floor = true
	if on_floor:
		velocity.y = 0.0
		_jumps = 0
		if not was_on_floor:
			sprite.scale = Vector2(0.56, 0.43)
	elif was_on_floor:
		_jumps = maxi(_jumps, 1)

	sprite.scale = sprite.scale.lerp(Vector2(0.5, 0.5), minf(1.0, 14.0 * delta))
	sprite.flip_h = facing < 0.0
	sprite.flip_v = gravity_dir < 0.0
	sprite.offset.y = -295.0 if gravity_dir > 0.0 else -25.0
	_dust.emitting = alive and on_floor and (running or absf(velocity.x) > 150.0)
	_dust.position = Vector2(-18.0 * facing, -4.0 * gravity_dir)
	_dust.direction.x = -facing
	if alive:
		if not on_floor:
			play("Jump")
		elif running or absf(velocity.x) > 20.0:
			play("Run")
		else:
			play("Idle")


func _jump(power: float) -> void:
	velocity.y = -power * gravity_dir
	on_floor = false
	_coyote = 0.0
	_buffer = 0.0
	sprite.play("Jump")
	sprite.frame = 0
	sprite.scale = Vector2(0.44, 0.57)
	Global.moves.jump += 1
	Global.sfx("jump", -10.0, randf_range(0.95, 1.08))


func throw_pose() -> void:
	threw = true
	sprite.scale = Vector2(0.57, 0.46)


func _afterimage() -> void:
	var s := Sprite2D.new()
	s.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	s.centered = false
	s.offset = sprite.offset
	s.scale = sprite.scale
	s.flip_h = sprite.flip_h
	s.position = position
	s.modulate = Color(0.55, 0.45, 1.0, 0.55)
	get_parent().add_child(s)
	var t := s.create_tween()
	t.tween_property(s, "modulate:a", 0.0, 0.25)
	t.tween_callback(s.queue_free)


func _ring(color: Color) -> void:
	var s := Sprite2D.new()
	s.texture = preload("res://art/glow.png")
	s.position = Vector2(0, -60)
	s.modulate = color
	s.scale = Vector2(0.3, 0.3)
	add_child(s)
	var t := s.create_tween()
	t.tween_property(s, "scale", Vector2(1.2, 1.2), 0.28)
	t.parallel().tween_property(s, "modulate:a", 0.0, 0.28)
	t.tween_callback(s.queue_free)


func die() -> void:
	if not alive:
		return
	alive = false
	flying = false
	invulnerable = 0.0
	velocity = Vector2(-120 * facing, -420)
	on_floor = false
	sprite.rotation = 0.0
	sprite.play("Dead")
	Global.sfx("dead")
	died.emit()
