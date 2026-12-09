extends Node2D
# Your shadow. It repeats everything you did 3 seconds ago.
# "hostile": touching it hurts and its kunai fly at you.
# "ally":    its kunai hit the boss too.

signal threw(from: Vector2)

const DELAY := 3.0

var player: Node2D
var hostile := false
var sprite := Sprite2D.new()
var _glow := Sprite2D.new()
var _last := -1.0
var _start := 0.0


func _ready() -> void:
	_glow.texture = preload("res://art/glow.png")
	_glow.scale = Vector2(0.7, 0.9)
	add_child(_glow)
	sprite.centered = false
	sprite.scale = Vector2(0.5, 0.5)
	add_child(sprite)
	visible = false
	_start = player.clock
	_last = player.clock - DELAY


func set_hostile(on: bool) -> void:
	hostile = on


func hitbox() -> Rect2:
	return Rect2(position + Vector2(-18, -94), Vector2(36, 86))


func _physics_process(_delta: float) -> void:
	var want: float = player.clock - DELAY
	if want < _start or player.history.is_empty():
		visible = false
		return
	var entry: Array = []
	for e in player.history:
		if e[0] > want:
			break
		entry = e
		if e[0] > _last and e[6]:
			threw.emit(e[1] + Vector2(0, -68))
	_last = want
	if entry.is_empty():
		return
	visible = true
	position = entry[1]
	var frames: SpriteFrames = player.sprite.sprite_frames
	sprite.texture = frames.get_frame_texture(entry[2], entry[3])
	sprite.flip_h = entry[4]
	sprite.flip_v = entry[5]
	sprite.offset = Vector2(-170, -295)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	if hostile:
		sprite.modulate = Color(0.55, 0.0, 0.06, 0.62 + 0.2 * pulse)
		_glow.modulate = Color(1, 0.1, 0.2, 0.3)
	else:
		sprite.modulate = Color(0.2, 0.3, 0.85, 0.55 + 0.2 * pulse)
		_glow.modulate = Color(0.35, 0.55, 1.0, 0.3)
	_glow.position = Vector2(0, -62)
