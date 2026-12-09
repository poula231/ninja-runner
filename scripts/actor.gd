extends Node2D
# A character in a cutscene. position = feet.

const Ninja := preload("res://scripts/ninja.gd")

const SHEETS := {
	"ren": ["res://art/ninja_sheet.png", Vector2(340, 320), Vector2(-170, -295), 0.5, ["Idle", "Run", "Jump", "Dead"]],
	"kira": ["res://art/kira_sheet.png", Vector2(400, 360), Vector2(-200, -335), 0.5, ["Idle", "Run", "Jump", "Dead", "Throw", "Attack"]],
	"sora": ["res://art/elder_sheet.png", Vector2(340, 320), Vector2(-170, -295), 0.5, ["Idle", "Run", "Jump", "Dead"]],
	"shadow": ["res://art/boss_sheet.png", Vector2(400, 390), Vector2(-200, -360), 0.55, ["Idle", "Run", "Jump", "Dead"]],
}

var sprite := AnimatedSprite2D.new()
var _base := Vector2.ONE
var _phase := randf() * TAU
var _age := 0.0
var shadow := 1.0:                # Master Sora has none. Watch his feet
	set(v):
		shadow = v
		queue_redraw()


func _draw() -> void:
	if shadow > 0.0:
		draw_set_transform(Vector2(0, 2), 0.0, Vector2(1.0, 0.22))
		draw_circle(Vector2.ZERO, 42.0, Color(0.03, 0.0, 0.08, 0.55 * shadow))
		draw_set_transform(Vector2.ZERO)


func _process(delta: float) -> void:
	_age += delta
	if sprite.animation == "Idle":
		# slow breathing, a little uneven, with a gentle sway
		var b := sin(_age * 2.3 + _phase) * 0.011 + sin(_age * 0.9 + _phase * 2.0) * 0.006
		sprite.scale = Vector2(_base.x * (1.0 - b * 0.45), _base.y * (1.0 + b))
		sprite.rotation = sin(_age * 1.1 + _phase) * 0.012
	else:
		sprite.scale = _base
		sprite.rotation = 0.0


static func create(who: String, at: Vector2, face := 1.0) -> Node2D:
	var a = load("res://scripts/actor.gd").new()
	var d: Array = SHEETS[who]
	a.sprite.sprite_frames = Ninja.make_frames(d[0], d[1], d[4])
	a.sprite.centered = false
	a.sprite.offset = d[2]
	a.sprite.scale = Vector2(d[3], d[3])
	a._base = a.sprite.scale
	a.sprite.flip_h = face < 0.0
	a.add_child(a.sprite)
	a.position = at
	a.sprite.play("Idle")
	return a


func play(anim: String) -> void:
	sprite.play(anim)


func face(x: float) -> void:
	sprite.flip_h = x < position.x


# run to x; returns the tween so the caller can wait for it
func walk_to(x: float, time := 1.0) -> Tween:
	face(x)
	sprite.play("Run")
	var t := create_tween()
	t.tween_property(self, "position:x", x, time)
	t.tween_callback(sprite.play.bind("Idle"))
	return t


func appear() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5)


func vanish() -> void:
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.5)
	t.tween_callback(queue_free)
