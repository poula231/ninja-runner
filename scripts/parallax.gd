extends Node2D
# Parallax background.
# The idea: far things move slowly and near things move fast. Each layer is one
# image that repeats, and only the part we read from it (region_rect) slides, so
# there is never a gap or a seam. To tune the effect, change the "factor" values
# in _ready(): 0 = does not move, 1 = moves with the ground.

const THEMES := {
	"dusk": {"top": Color("2b2a7a"), "bottom": Color("ff9a6e"), "cloud": Color("ffd9c4"), "mountains": Color("9a6ab4"),
		"hills": Color("66428c"), "bamboo": Color("43286a"), "ground": Color("fff0ec"), "grass": Color("261640"), "stars": 0.3, "moon": 0.75},
	"night": {"top": Color("040a2c"), "bottom": Color("2f66b0"), "cloud": Color("5f86c8"), "mountains": Color("33529a"),
		"hills": Color("1f356e"), "bamboo": Color("15234a"), "ground": Color("a2baf0"), "grass": Color("081028"), "stars": 1.0, "moon": 1.0},
	"dawn": {"top": Color("4a92e0"), "bottom": Color("ffe6a8"), "cloud": Color("ffffff"), "mountains": Color("86b4d8"),
		"hills": Color("46988a"), "bamboo": Color("2a7050"), "ground": Color("ffffff"), "grass": Color("1c5034"), "stars": 0.0, "moon": 0.15},
	"forest": {"top": Color("03161c"), "bottom": Color("1f7a66"), "cloud": Color("2e8a74"), "mountains": Color("1d6358"),
		"hills": Color("10463e"), "bamboo": Color("0b2f26"), "ground": Color("9fd0b4"), "grass": Color("04150f"), "stars": 0.6, "moon": 0.55},
	"lake": {"top": Color("0b1240"), "bottom": Color("77b8e8"), "cloud": Color("b4d4ff"), "mountains": Color("5878c0"),
		"hills": Color("33549a"), "bamboo": Color("223c74"), "ground": Color("b8d8ff"), "grass": Color("0e2048"), "stars": 0.9, "moon": 1.0},
	"tower": {"top": Color("1a0c08"), "bottom": Color("d08a3c"), "cloud": Color("c88a50"), "mountains": Color("8a5230"),
		"hills": Color("5a3020"), "bamboo": Color("341a12"), "ground": Color("e8c090"), "grass": Color("1c0c06"), "stars": 0.35, "moon": 0.4},
	"boss": {"top": Color("0d0310"), "bottom": Color("a0213f"), "cloud": Color("7a2148"), "mountains": Color("52163a"),
		"hills": Color("340e2a"), "bamboo": Color("1e081a"), "ground": Color("b47c96"), "grass": Color("0e040c"), "stars": 0.7, "moon": 0.9},
	"void": {"top": Color("000004"), "bottom": Color("3a1a6e"), "cloud": Color("3c2070"), "mountains": Color("22104a"),
		"hills": Color("160a30"), "bamboo": Color("0a0418"), "ground": Color("6c5494"), "grass": Color("040208"), "stars": 1.0, "moon": 0.0},
	"gold": {"top": Color("12062e"), "bottom": Color("ff8c3a"), "cloud": Color("ffb46a"), "mountains": Color("7a3268"),
		"hills": Color("4a1c50"), "bamboo": Color("2a0e34"), "ground": Color("ffd0a0"), "grass": Color("1a0820"), "stars": 1.0, "moon": 0.5},
}

var speed := 0.0                  # world speed in pixels per second
var _layers := {}
var _sky := Gradient.new()
var _moon := Sprite2D.new()
var _theme := "dusk"
var theme: String:
	get:
		return _theme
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
	# a sea of clouds under the ninja while he flies
	_layer("below", "bg_clouds", 560.0, 0.9, 1.0, 40.0)
	_layers["below"].node.modulate.a = 0.0
	_layers["below"].node.z_index = 1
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


func clouds_below(on: bool, time := 1.2) -> void:
	create_tween().tween_property(_layers["below"].node, "modulate:a", 0.85 if on else 0.0, maxf(time, 0.01))


# hide the floor layers (over water and in the sky)
func floor_visible(on: bool, time := 0.8) -> void:
	for id in ["ground", "grass"]:
		create_tween().tween_property(_layers[id].node, "modulate:a", 1.0 if on else 0.0, time)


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
		if id == "cloud":
			_layers["below"].node.self_modulate = c
		var node: Sprite2D = _layers[id].node
		node.self_modulate = c
	_layers["stars"].node.self_modulate.a = lerpf(a.stars, b.stars, t)
	_moon.self_modulate.a = lerpf(a.moon, b.moon, t)
