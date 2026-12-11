extends Node2D
# Shared by every boss: health, the daze meter and a tiny state machine.

signal hurt
signal defeated
signal angry(phase: int)

var arena: Node2D
var player: Node2D
var max_health := 40.0
var health := 40.0
var phases := 2
var phase := 1
var daze := 0.0            # fills as you land hits; full = dazed
var daze_limit := 14.0
var dazed := 0.0
var state := "intro"
var t := 0.0
var clock := 0.0
var flash := 0.0
var from := Vector2.ZERO
var goal := Vector2.ZERO
var warnings: Array[Rect2] = []


# outline, light from above and a thin rim: makes flat art feel solid
func shade(node: CanvasItem, size := 3.0, outline := Color(0.04, 0.02, 0.08)) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/shade.gdshader")
	m.set_shader_parameter("outline_size", size)
	m.set_shader_parameter("outline_color", outline)
	node.material = m


func setup(a: Node2D) -> void:
	arena = a
	player = a.player
	health = max_health


func go(next: String, time := 0.0) -> void:
	state = next
	t = time
	from = position


# called by the arena every physics frame (delta is already slowed if needed)
func step(delta: float) -> void:
	clock += delta
	flash -= delta
	t -= delta
	warnings.clear()
	modulate = Color(3.5, 3.5, 3.5, modulate.a) if flash > 0.0 else Color(1, 1, 1, modulate.a)
	if state == "dead":
		return
	if dazed > 0.0:
		dazed -= delta
		rotation = sin(clock * 9.0) * 0.07
		dazed_step(delta)
		if dazed <= 0.0:
			rotation = 0.0
		return
	think(delta)
	queue_redraw()


func think(_delta: float) -> void:
	pass


func dazed_step(_delta: float) -> void:
	pass


func center() -> Vector2:
	return position + Vector2(0, -100)


func aim_point() -> Vector2:
	return center()


func vulnerable_at(_p: Vector2) -> bool:
	return false


func blocks(_p: Vector2) -> bool:
	return false


func touches(_r: Rect2) -> bool:
	return false


func damage(amount: float) -> void:
	if state == "dead" or state == "intro":
		return
	health -= amount * (1.6 if dazed > 0.0 else 1.0)
	flash = 0.07
	hurt.emit()
	if health <= 0.0:
		health = 0.0
		state = "dead"
		rotation = 0.0
		warnings.clear()
		defeated.emit()
		arena.game.impact(2)
		return
	var next := 1 + int((1.0 - health / max_health) * phases)
	if next > phase:
		phase = next
		angry.emit(phase)
		arena.game.impact(2)
		on_phase()
	if dazed <= 0.0:
		daze += amount
		if daze >= daze_limit:
			daze = 0.0
			dazed = 2.6
			warnings.clear()
			arena.banner("DAZED!  STRIKE NOW", 1.2)
			arena.game.impact(1)
			Global.sfx("power", -6.0, 0.8)


func on_phase() -> void:
	pass
