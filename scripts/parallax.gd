extends Node2D
# Parallax background.
# The idea: far things move slowly and near things move fast. Each layer is one
# image that repeats, and only the part we read from it (region_rect) slides, so
# there is never a gap or a seam. To tune the effect, change the "factor" values
# in _ready(): 0 = does not move, 1 = moves with the ground.

const THEMES := {
	"dusk": {"top": Color("2b2a63"), "bottom": Color("f39a7b"), "cloud": Color("ffd3c4"), "mountains": Color("8a6a9e"),
		"hills": Color("5d4377"), "bamboo": Color("3f2d5a"), "ground": Color("f0d9d6"), "grass": Color("241a38"), "stars": 0.25, "moon": 0.7},
	"night": {"top": Color("050a24"), "bottom": Color("2c4f86"), "cloud": Color("5a79ad"), "mountains": Color("31497a"),
		"hills": Color("1f3159"), "bamboo": Color("16223f"), "ground": Color("93a8d6"), "grass": Color("0a1024"), "stars": 1.0, "moon": 1.0},
	"dawn": {"top": Color("5d8fc4"), "bottom": Color("ffe2b0"), "cloud": Color("ffffff"), "mountains": Color("93adc4"),
		"hills": Color("5f8a86"), "bamboo": Color("3d6657"), "ground": Color("ffffff"), "grass": Color("27483a"), "stars": 0.0, "moon": 0.15},
	"boss": {"top": Color("0d0310"), "bottom": Color("8c1f3c"), "cloud": Color("6e2142"), "mountains": Color("4a1634"),
		"hills": Color("2f0e26"), "bamboo": Color("1c0818"), "ground": Color("a77c92"), "grass": Color("0e040c"), "stars": 0.7, "moon": 0.9},
}

var speed := 0.0                  # world speed in pixels per second
var _layers := {}
var _sky := Gradient.new()
var _moon := Sprite2D.new()
var _theme := "dusk"
var _tween: Tween


func _ready() -> void:
	var tex := GradientTexture2D.new()
	_sky.offsets = PackedFloat32Array([0.0, 0.82])
	_sky.colors = PackedColorArray([Color.BLACK, Color.WHITE])
	tex.gradient = _sky
	tex.fill_to = Vector2(0, 1)
	var sky := TextureRect.new()
	sky.texture = tex
	sky.size = Vector2(1280, 720)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)

	_layer("stars", "bg_stars", 0.0, 0.0, 1.0, 1.0)
	_moon.texture = preload("res://art/moon.png")
	_moon.position = Vector2(1020, 150)
	add_child(_moon)
	#      name        image          y      factor  scale  drift
	_layer("cloud", "bg_clouds", 40.0, 0.04, 0.62, 12.0)
	_layer("mountains", "bg_mountains", 190.0, 0.08, 1.0)
	_layer("hills", "bg_hills", 262.0, 0.18, 1.0)
	_layer("bamboo", "bg_bamboo", 228.0, 0.42, 1.0)
	_layer("ground", "ground", Global.GROUND_Y - 12.0, 1.0, 0.6)
	_layer("grass", "bg_grass", 642.0, 1.45, 1.0)
	_layers["grass"].node.z_index = 20      # in front of the player
	_layers["bamboo"].node.modulate.a = 0.62
	set_theme_now("dusk")


func _layer(id: String, image: String, y: float, factor: float, zoom: float, drift := 0.0) -> void:
	var s := Sprite2D.new()
	s.texture = load("res://art/%s.png" % image)
	s.centered = false
	s.position = Vector2(0, y)
	s.scale = Vector2(zoom, zoom)
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_rect = Rect2(0, 0, ceilf(1280.0 / zoom), s.texture.get_height())
	add_child(s)
	_layers[id] = {"node": s, "factor": factor, "drift": drift, "offset": 0.0}


func _process(delta: float) -> void:
	for l in _layers.values():
		var s: Sprite2D = l.node
		l.offset = fposmod(l.offset + (speed * l.factor + l.drift) * delta / s.scale.x, float(s.texture.get_width()))
		s.region_rect.position.x = l.offset


func set_theme_now(id: String) -> void:
	_theme = id
	_blend(1.0, THEMES[id], THEMES[id])


func change_theme(id: String, time := 3.0) -> void:
	if id == _theme:
		return
	var from: Dictionary = THEMES[_theme]
	_theme = id
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_blend.bind(from, THEMES[id]), 0.0, 1.0, time)


func _blend(t: float, a: Dictionary, b: Dictionary) -> void:
	_sky.set_color(0, a.top.lerp(b.top, t))
	_sky.set_color(1, a.bottom.lerp(b.bottom, t))
	for id in ["cloud", "mountains", "hills", "bamboo", "ground", "grass"]:
		var c: Color = a[id].lerp(b[id], t)
		var node: Sprite2D = _layers[id].node
		node.self_modulate = c
	_layers["stars"].node.self_modulate.a = lerpf(a.stars, b.stars, t)
	_moon.self_modulate.a = lerpf(a.moon, b.moon, t)
